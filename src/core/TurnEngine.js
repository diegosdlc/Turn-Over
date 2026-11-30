import { legalActionsFor } from './rules.js?v=20261130-qa002-1';

// The only combat-action transition. Mutates the supplied encounter, never UI,
// storage or turn scheduling. Search uses an isolated clone. Victory, turn
// passing and arena closure are intentionally separate (QA-004).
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
