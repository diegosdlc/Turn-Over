import { legalActionsFor } from './rules.js?v=20261130-qa002-1';
import { victoryResultFor } from './victory.js';
import { countSkippedSurvivalTurn } from './survival.js';
import { applyEncroachment } from './encroachment.js?v=20261130-qa002-1';

// The only combat-action transition. Mutates the supplied encounter, never UI,
// storage or turn scheduling. Search uses an isolated clone. The action and
// lifecycle are separate stages of the same engine, so UI events can be emitted
// between them without duplicating any rules.
// trusted is exclusively for actions just generated/validated against this
// exact state; public callers default to validating every action field.
export function applyCombatAction(state, level, action, { trusted = false } = {}) {
  if (!state || state.finished || state.isDeploying() || !action) return null;
  if (!trusted) {
    action = legalActionsFor(state, level).find(move =>
      move.unitId === action.unitId && move.kind === action.kind &&
      move.x === action.x && move.y === action.y && move.targetId === action.targetId);
    if (!action) return null;
  }
  const unit = state.units.find(piece => piece.id === action.unitId);
  if (!unit || !state.active(unit) || unit.team !== state.currentTurn) return null;
  const from = { x: unit.x, y: unit.y };
  const attack = action.kind === 'capture' || action.kind === 'destroy';
  const swap = action.kind === 'royal-swap';
  if (!attack && !swap && action.kind !== 'move') return null;
  const target = attack || swap ? state.units.find(piece => piece.id === action.targetId) : null;
  if ((attack || swap) && (!target || !state.active(target))) return null;

  let rejected = false;
  if (swap) {
    if (!state.swapRoyalPair(unit, target)) return null;
  } else if (attack && state.rejectAttack(unit, target)) {
    rejected = true;
  } else {
    state.leaveOrigin(unit);
    if (attack) {
      target.captured = action.kind === 'capture';
      target.destroyed = !target.captured;
      target.capturedBy = target.captured ? unit.team : null;
      target.x = target.captured ? action.x : null;
      target.y = target.captured ? action.y : null;
    }
    state.completeMove(unit, action);
  }

  state.combatActionsCompleted = (state.combatActionsCompleted ?? 0) + 1;
  return { action, from, to: { x: unit.x, y: unit.y }, rejected };
}

// Terminal outcomes belong to the engine. UI/campaign handling is a caller
// responsibility. turnResult is transient (finished encounters are not saved).
function terminal(state, result, skippedTeam = null) {
  state.turnResult = result;
  state.finished = true;
  return { status:'finished', result, skippedTeam };
}

// Resolve the beginning of a turn, including at most one skip. A skip is not a
// combat action and never consumes the arena seed or creates a wall.
export function resolveTurnLifecycle(state, level, onEvent = null) {
  if (state.finished || state.isDeploying()) return { status:'inactive' };
  const existing = victoryResultFor(state, level);
  if (existing) return terminal(state, existing);
  const legalCount = legalActionsFor(state, level).length;
  onEvent?.('turn.started', {legalCount});
  if (legalCount) return { status:'ready', skippedTeam:null, legalCount };

  const skippedTeam = state.currentTurn;
  state.clearSelection();
  countSkippedSurvivalTurn(state, level, skippedTeam);
  state.changeTurn();
  onEvent?.('turn.skipped', {team:skippedTeam,reason:'no-legal-actions'});
  const afterSkip = victoryResultFor(state, level);
  if (afterSkip) return terminal(state, afterSkip, skippedTeam);
  const nextLegalCount = legalActionsFor(state, level).length;
  onEvent?.('turn.started', {legalCount:nextLegalCount});
  if (nextLegalCount) return {status:'ready', skippedTeam, legalCount:nextLegalCount};
  return terminal(state, {winner:null,reason:'no-legal-actions'}, skippedTeam);
}

// Called exactly once after a successful applyCombatAction. Keep the order:
// mission outcome -> seeded closure -> mission outcome -> arena loss -> turn
// change -> skip/draw. Both the real game and every search ply call this.
export function completeTurnLifecycle(state, level, onEvent = null) {
  if (state.finished || state.isDeploying()) return { status:'inactive' };
  state.clearSelection();
  const beforeClosure = victoryResultFor(state, level);
  if (beforeClosure) return terminal(state, beforeClosure);
  const closure = applyEncroachment(state, level);
  if (closure.status !== 'inactive') onEvent?.('arena.closure', closure);
  const afterClosure = victoryResultFor(state, level);
  if (afterClosure) return terminal(state, afterClosure);
  if (closure.status === 'trapped' || closure.noNextCandidate) {
    return terminal(state, {winner:'enemy',reason:'encroachment'});
  }
  state.changeTurn();
  return resolveTurnLifecycle(state, level, onEvent);
}
