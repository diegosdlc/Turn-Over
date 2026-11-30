import { legalActionsFor, optionsFor } from '../core/rules.js?v=20260821-evolution-3';
import { applyRookShieldRejection, applyRoyalSwap, completeUnitMove } from '../core/GameState.js?v=20261111-ai-profiles-1';
import { objectiveScoreFor, victoryResultFor } from '../core/victory.js?v=20260822-victory-1';
import { applyEncroachment } from '../core/encroachment.js?v=20261125-ai-search-3';

export const DEFAULT_AI_SEARCH_BUDGET_MS = 4000;
const SEARCH_TIMEOUT = Symbol('AI search deadline');
const monotonicNow = () => globalThis.performance?.now() ?? Date.now();

function checkDeadline(search) {
  if (search.now() >= search.deadline) throw SEARCH_TIMEOUT;
}

export class AIController {
  constructor(config = {}) {
    this.team = config.team ?? 'enemy';
    this.depth = Number.isFinite(config.depth) ? Math.max(1, Math.floor(config.depth)) : 2;
    this.searchBudgetMs = Number.isFinite(config.searchBudgetMs) && config.searchBudgetMs > 0
      ? config.searchBudgetMs : DEFAULT_AI_SEARCH_BUDGET_MS;
    this.randomness = config.randomness ?? 0.08;
    // A tunable assault profile is active only in survival. Other objectives
    // retain their existing material-conscious minimax evaluation.
    this.aggression = Number.isFinite(config.aggression) ? Math.max(0, config.aggression) : 1;
    this.profileId = config.profileId ?? null;
    this.tactics = { ...(config.tactics ?? {}) };
    this.thinkDelayMs = config.thinkDelayMs ?? 450;
    this.values = {
      pawn: 100,
      knight: 320,
      bishop: 320,
      rook: 500,
      queen: 900,
      king: 1000,
      ...(config.pieceValues ?? {})
    };
    this.weights = {
      material: 1,
      captured: 0.65,
      mobility: 2,
      space: 4,
      objective: 1,
      prisonerSafety: 0.8,
      rescuePotential: 0.55,
      ...(config.weights ?? {})
    };
  }

  isTurn(state) {
    return !state.finished && state.currentTurn === this.team;
  }

  chooseAction(state, level, { now = monotonicNow, onProgress = null, pruneRoot = true, random = Math.random } = {}) {
    const started = now();
    const search = { now, deadline: started + this.searchBudgetMs, nodes: 0 };
    const actions = legalActions(state, level);
    this.lastSearch = { completedDepth: 0, timedOut: false, elapsedMs: 0 };
    if (!actions.length) return null;

    // Iterative deepening retains the best fully evaluated iteration. A partial
    // first iteration is still preferable to returning no move at all.
    let ordered = orderedActions(state, actions, this, true).map(action => ({ action, next: null }));
    let completed = [];
    let partial = [];
    let completedDepth = 0;
    let timedOut = false;
    try {
      for (let depth = 1; depth <= this.depth; depth++) {
        partial = [];
        let best = -Infinity;
        for (const item of ordered) {
          checkDeadline(search);
          // A root move below the randomness window cannot be selected.
          // Fail-low values are upper bounds, not exact scores.
          const alpha = pruneRoot && depth > 1 && Number.isFinite(best) &&
            this.randomness >= 0 && this.randomness <= 1
            ? best - Math.abs(best * this.randomness + 8) - 1e-7 : -Infinity;
          item.next ??= simulate(state, level, item.action, true);
          const score = minimax(item.next, level, depth - 1, alpha, Infinity, this.team, this, search);
          const exact = score > alpha || alpha === -Infinity;
          partial.push({ ...item, score, exact });
          if (exact && score > best) {
            best = score;
            if (!completedDepth) onProgress?.({ action: item.action, completedDepth: 0 });
          }
        }
        ordered = partial.sort((a, b) => b.score - a.score);
        completed = ordered.filter(item => item.exact);
        completedDepth = depth;
        onProgress?.({ action: completed[0].action, completedDepth });
      }
    } catch (error) {
      if (error !== SEARCH_TIMEOUT) throw error;
      timedOut = true;
    }

    const scored = completed.length ? completed : partial.filter(item => item.exact).sort((a, b) => b.score - a.score);
    this.lastSearch = { completedDepth, timedOut, elapsedMs: Math.max(0, now() - started),
      nodes: search.nodes, bestScore: scored[0]?.score ?? null };
    if (!scored.length) return orderedActions(state, actions, this, true)[0];
    // Never randomize away an immediate forced win or into a forced loss.
    const candidates = scored.filter(item => item.score >= scored[0].score - Math.abs(scored[0].score * this.randomness + 8) &&
      (scored[0].score !== 100000 || item.score === 100000) &&
      (scored[0].score === -100000 || item.score !== -100000));
    const preferred = preferPositionalCandidates(state, level, candidates, this);
    return preferred[Math.floor(random() * preferred.length)]?.action ?? scored[0].action;
  }
}

export function legalActions(state, level) {
  return legalActionsFor(state, level);
}

// Order tactical moves first for alpha-beta cutoffs. All legal moves remain
// eligible; order does not change the evaluation or the configured depth.
function orderedActions(state, actions, ai, root = false) {
  const attacks = [];
  const quiet = [];
  for (const action of actions) {
    if (action.kind === 'capture' || action.kind === 'destroy') {
      const target = state.units.find(unit => unit.id === action.targetId);
      const attacker = state.units.find(unit => unit.id === action.unitId);
      const priority = (target?.missionKing ? 10000 : ai.values[target?.pieceType] ?? 250) * 10 -
        (ai.values[attacker?.pieceType] ?? 250) + (action.kind === 'destroy' ? 1 : 0);
      attacks.push({ action, priority });
    } else quiet.push(action);
  }
  attacks.sort((a, b) => b.priority - a.priority);
  // A deadline before the first completed evaluation must not systematically
  // select the first king in the roster. Captures retain absolute priority.
  if (root && ai.tactics.quietKing > 0) {
    const byId = new Map(state.units.map(unit => [unit.id, unit]));
    quiet.sort((a,b) => Number(byId.get(a.unitId)?.pieceType === 'king' && a.kind === 'move') -
      Number(byId.get(b.unitId)?.pieceType === 'king' && b.kind === 'move'));
  }
  return [...attacks.map(item => item.action), ...quiet];
}

export function emergencyAiAction(state, level, ai) {
  const actions = legalActions(state, level);
  // This is only for a failed worker before any result. Avoid a warned cell
  // when possible and prefer tactical actions over arbitrary piece order.
  const warning = state.pendingClosure;
  const safe = actions.filter(action => !warning || action.x !== warning.x || action.y !== warning.y);
  return orderedActions(state, safe.length ? safe : actions, ai, true)[0] ?? null;
}

function minimax(state, level, depth, alpha, beta, aiTeam, ai, search) {
  checkDeadline(search);
  search.nodes++;
  const result = state.forcedClosureLoss ? { winner: 'enemy', reason: 'encroachment' } : victoryResultFor(state, level);
  if (result || depth <= 0) return evaluate(state, level, aiTeam, ai, result);

  const actions = orderedActions(state, legalActions(state, level), ai);
  if (!actions.length) return evaluate(state, level, aiTeam, ai, result);
  const maximizing = state.currentTurn === aiTeam;

  if (maximizing) {
    let best = -Infinity;
    for (const action of actions) {
      best = Math.max(best, minimax(simulate(state, level, action), level, depth - 1, alpha, beta, aiTeam, ai, search));
      alpha = Math.max(alpha, best);
      if (beta <= alpha) break;
    }
    return best;
  }

  let best = Infinity;
  for (const action of actions) {
    best = Math.min(best, minimax(simulate(state, level, action), level, depth - 1, alpha, beta, aiTeam, ai, search));
    beta = Math.min(beta, best);
    if (beta <= alpha) break;
  }
  return best;
}

function advanceTurn(state) {
  const completedRound = state.currentTurn === 'enemy';
  state.currentTurn = state.currentTurn === 'player' ? 'enemy' : 'player';
  if (completedRound) state.roundsElapsed = (state.roundsElapsed ?? 0) + 1;
}

function simulate(state, level, action, simulateImmediateClosure = false) {
  // Exact closure is evaluated for each root choice; projecting every random
  // closure at deeper minimax plies would multiply the search tree dramatically.
  function finishSimulatedAction() {
    next.combatActionsCompleted = (next.combatActionsCompleted ?? 0) + 1;
    advanceTurn(next); // roundsElapsed must be current before a survival victory check.
    if (simulateImmediateClosure && !victoryResultFor(next, level)) {
      const closure = applyEncroachment(next, level);
      if (closure.status === 'trapped' || closure.noNextCandidate) next.forcedClosureLoss = true;
    }
    return next;
  }
  const next = cloneState(state);
  const unit = next.units.find(piece => piece.id === action.unitId);
  if (!unit) return next;

  if (action.kind === 'royal-swap') {
    const partner = next.units.find(piece => piece.id === action.targetId);
    if (partner) applyRoyalSwap(next, unit, partner);
    return finishSimulatedAction();
  }

  if (action.kind === 'capture' || action.kind === 'destroy') {
    const target = next.units.find(piece => piece.id === action.targetId);
    if (target && applyRookShieldRejection(next, level, unit, target)) {
      return finishSimulatedAction();
    }
  }

  const originX = unit.x;
  const originY = unit.y;
  unit.x = null;
  unit.y = null;
  releaseFriendlyPrisoners(next, originX, originY, unit.team);

  if (action.kind === 'capture' || action.kind === 'destroy') {
    const target = next.units.find(piece => piece.id === action.targetId);
    if (target) {
      if (action.kind === 'capture') {
        target.captured = true;
        target.destroyed = false;
        target.capturedBy = unit.team;
        target.x = action.x;
        target.y = action.y;
      } else {
        target.destroyed = true;
        target.captured = false;
        target.capturedBy = null;
        target.x = null;
        target.y = null;
      }
    }
  }

  completeUnitMove(next, level, unit, { ...action, fromX: originX, fromY: originY });
  return finishSimulatedAction();
}

function defaultActive(unit) {
  return Boolean(unit && !unit.captured && !unit.destroyed && !unit.inReserve);
}

function cloneState(state) {
  // Only these flat objects and evolution counters are mutated by the
  // simulation. Board elements are immutable records; only the list changes.
  const units = state.units.map(unit => ({
    ...unit, evolutionState: unit.evolutionState ? { ...unit.evolutionState } : unit.evolutionState
  }));
  const teamEvolution = Object.fromEntries(Object.entries(state.teamEvolution ?? {})
    .map(([team, counters]) => [team, { ...counters }]));
  const boardElements = [...(state.boardElements ?? levelBoardElements(state))];
  return {
    ...state,
    units,
    teamEvolution,
    boardElements,
    combatActionsCompleted: state.combatActionsCompleted ?? 0,
    encroachmentSeed: state.encroachmentSeed ?? 0,
    pendingClosure: state.pendingClosure ? {...state.pendingClosure} : null,
    roundsElapsed: state.roundsElapsed ?? 0,
    isDeploying() { return this.phase === 'deployment'; },
    // Reuse the authoritative method directly instead of wrapping it at every
    // depth; check coordinates before the more expensive objective-aware test.
    active: typeof state.active === 'function' ? state.active : defaultActive,
    activeAt(x, y) { return this.units.find(unit => unit.x === x && unit.y === y && this.active(unit)) ?? null; },
    prisonersAt(x, y) { return this.units.filter(unit => unit.captured && !unit.destroyed && unit.x === x && unit.y === y); }
  };
}

function levelBoardElements(state) { return state.level?.boardElements ?? []; }

function releaseFriendlyPrisoners(state, x, y, team) {
  state.prisonersAt(x, y)
    .filter(piece => piece.team === team)
    .forEach(piece => {
      piece.captured = false;
      piece.capturedBy = null;
    });
}

function evaluate(state, level, aiTeam, ai, result) {
  if (result) return result.winner === aiTeam ? 100000 : -100000;
  if (level?.rules?.victory === 'survive' && aiTeam === 'enemy' && ai.aggression > 0) {
    return survivalAssaultScore(state, level, ai);
  }
  const opponent = aiTeam === 'player' ? 'enemy' : 'player';

  let score = 0;
  for (const unit of state.units) {
    const sign = unit.team === aiTeam ? 1 : -1;
    const value = ai.values[unit.pieceType] ?? 250;
    if (state.active(unit)) score += sign * value * ai.weights.material;
    else if (unit.captured && !unit.destroyed) score -= sign * value * ai.weights.captured;
  }

  // All these heuristics inspect the same unchanged position. Generate each
  // unit's options at most once, with its team active, and share the result.
  const cache = new Map();
  const movesFor = (position, board, unit) => {
    if (!cache.has(unit)) cache.set(unit, optionsFor(position, board, unit));
    return cache.get(unit);
  };
  score += prisonerPositionScore(state, level, aiTeam, ai, movesFor);
  score += (mobilityFor(state, level, aiTeam, movesFor) - mobilityFor(state, level, opponent, movesFor)) * ai.weights.mobility;
  score += objectiveScoreFor(state, level, aiTeam) * ai.weights.objective;
  score += profileTacticalScore(state, level, aiTeam, ai, movesFor);
  score += positionalScore(state, level, aiTeam, ai, movesFor);
  if (Number.isInteger(level.rules?.encroachmentStartAction)) {
    // Adjacent free cells give a team local options when the arena contracts.
    const approaching = Math.min(1, (state.combatActionsCompleted ?? 0) /
      Math.max(1, level.rules.encroachmentStartAction));
    score += (localSpace(state, level, aiTeam) - localSpace(state, level, opponent)) *
      ai.weights.space * approaching;
  }
  return score;
}

function prisonerPositionScore(state, level, aiTeam, ai, movesFor) {
  let score = 0;

  for (const prisoner of state.units) {
    if (!prisoner.captured || prisoner.destroyed || prisoner.x == null || prisoner.y == null) continue;

    const prisonerValue = ai.values[prisoner.pieceType] ?? 250;
    const captor = state.activeAt(prisoner.x, prisoner.y);
    const owner = prisoner.team;
    const capturingTeam = prisoner.capturedBy;

    // A prisoner that can already be reached by its own side is much closer to returning
    // than the flat captured-material score suggests.
    if (canTeamReachSquare(state, level, owner, prisoner.x, prisoner.y, ['move-frozen'], movesFor)) {
      const recovery = prisonerValue * ai.weights.rescuePotential;
      score += owner === aiTeam ? recovery : -recovery;
    }

    if (!captor || !capturingTeam || captor.team !== capturingTeam) continue;

    // The key exchange pattern: if the opposing side can immediately capture the piece
    // standing on its prisoner, the capture is insecure. Discount the prisoner and charge
    // part of the exposed captor's value, because the following exchange tends to restore
    // the frozen material instead of creating a durable material lead.
    if (canTeamReachSquare(state, level, owner, captor.x, captor.y, ['capture'], movesFor)) {
      const captorValue = ai.values[captor.pieceType] ?? 250;
      const risk = (prisonerValue + captorValue * 0.5) * ai.weights.prisonerSafety;
      score += capturingTeam === aiTeam ? -risk : risk;
    }
  }

  return score;
}

function canTeamReachSquare(state, level, team, x, y, kinds, movesFor = optionsFor) {
  const previousTurn = state.currentTurn;
  state.currentTurn = team;
  try {
    return state.units.some(unit =>
      state.active(unit) && unit.team === team &&
      movesFor(state, level, unit).some(option => option.x === x && option.y === y && kinds.includes(option.kind))
    );
  } finally {
    state.currentTurn = previousTurn;
  }
}

function mobilityFor(state, level, team, movesFor = optionsFor) {
  const previousTurn = state.currentTurn;
  state.currentTurn = team;
  let moves = 0;
  for (const unit of state.units) {
    if (state.active(unit) && unit.team === team) moves += movesFor(state, level, unit).length;
  }
  state.currentTurn = previousTurn;
  return moves;
}

function localSpace(state, level, team) {
  const size = level.board.size ?? 8;
  const blocked = new Set((state.boardElements ?? level.boardElements ?? [])
    .filter(item=>item.blocking).map(item=>item.x+','+item.y));
  let space=0;
  for (const unit of state.units) {
    if (!state.active(unit) || unit.team!==team) continue;
    for(let dy=-1;dy<=1;dy++) for(let dx=-1;dx<=1;dx++) {
      if (!dx && !dy) continue;
      const x=unit.x+dx, y=unit.y+dy;
      if(x>=0 && y>=0 && x<size && y<size && !blocked.has(x+','+y)) space++;
    }
  }
  return space;
}

// In survival the enemy must eliminate every participating player piece before
// the deadline. Conventional material trading is a losing strategy: an enemy
// rook sacrificed to permanently remove one pawn is usually a good exchange.
// Terminal losses (including elimination of every enemy) are still handled by
// victoryResultFor() with a much larger +/-100000 score.
export function survivalAssaultScore(state, level, ai) {
  const aggression = ai.aggression ?? 1;
  const totalRounds = Math.max(1, Number(level?.rules?.surviveRounds) || 1);
  const elapsed = Math.min(totalRounds, Math.max(0, state.roundsElapsed ?? 0));
  const urgency = aggression * (1 + 0.65 * elapsed / totalRounds);
  const tactics = ai.tactics ?? {};
  const players = state.units.filter(unit => unit.team === 'player' && !unit.inReserve);
  const enemies = state.units.filter(unit => unit.team === 'enemy' && !unit.inReserve);
  const livingEnemies = enemies.filter(unit => state.active(unit));
  let score = 0;

  // A single player piece surviving the deadline defeats the AI. Removing
  // a piece matters drastically more than the value of any sacrificed attacker.
  for (const player of players) {
    if (state.active(player)) {
      score -= (tactics.survivalTarget ?? 1350) * urgency;
      if (livingEnemies.length) {
        // Pursue whichever player can be reached most quickly, rather than
        // maneuvering to preserve a large defensive formation.
        const distance = Math.min(...livingEnemies.map(enemy =>
          Math.max(Math.abs(enemy.x - player.x), Math.abs(enemy.y - player.y))
        ));
        score -= (tactics.pursuit ?? 32) * urgency * distance;
      }
    } else if (player.destroyed) {
      score += (tactics.destroyBonus ?? 140) * urgency; // permanent removal beats a rescue
    } else if (player.captured) {
      score += 25 * urgency;
    }
  }

  // Preserve a minimum attacking force so careless sacrifices do not wipe out
  // the enemy (which would grant the player an immediate victory).
  for (const enemy of livingEnemies) {
    score += (tactics.ownForce ?? 95) + (ai.values[enemy.pieceType] ?? 250) * 0.12;
  }

  // Reward immediate threats that can force engagements on the following turn.
  // This is computed using the real movement rules (including dynamic walls).
  score += threatenedUnits(state, level, 'enemy').size *
    (tactics.threat ?? 185) * urgency;
  return score;
}


export function profileTacticalScore(state, level, aiTeam, ai, movesFor = optionsFor) {
  const tactics = ai.tactics ?? {};
  const opponent = aiTeam === 'player' ? 'enemy' : 'player';
  let score = 0;
  if (tactics.pursuit) {
    score += proximityScore(state, aiTeam) * tactics.pursuit;
  }
  if (tactics.threat) {
    score += (threatenedUnits(state, level, aiTeam, movesFor).size -
      threatenedUnits(state, level, opponent, movesFor).size) * tactics.threat;
  }
  if (tactics.kingSafety) {
    const king = state.units.find(unit =>
      unit.team === aiTeam && unit.pieceType === 'king' && state.active(unit));
    if (king && canTeamReachSquare(state, level, opponent, king.x, king.y, ['capture'], movesFor)) {
      score -= tactics.kingSafety;
    }
  }
  return score;
}

// Reward occupying and reaching the central four squares, and development
// of non-royal pieces toward the middle. Count each controlled square once.
export function positionalScore(state, level, aiTeam, ai, movesFor = optionsFor) {
  const {centerControl = 0, development = 0} = ai.tactics ?? {};
  if (!centerControl && !development) return 0;
  const size = level.board.size ?? 8;
  const middle = (size - 1) / 2;
  const isCenter = (x,y) => Math.abs(x-middle) <= 0.5 && Math.abs(y-middle) <= 0.5;
  const previous = state.currentTurn;
  const scoreTeam = team => {
    state.currentTurn = team;
    const controlled = new Set();
    let occupied = 0, advanced = 0;
    for (const unit of state.units) {
      if (!state.active(unit) || unit.team !== team || unit.pieceType === 'king') continue;
      if (isCenter(unit.x,unit.y)) occupied++;
      const progress = team === 'enemy' ? unit.y : size - 1 - unit.y;
      // Beyond the center, material/tactics decide; no incentive to rush to
      // the far edge. Every piece develops independently.
      advanced += Math.min(Math.max(0, progress-1), Math.max(0,middle-1));
      if (centerControl) for (const move of movesFor(state,level,unit)) {
        if (move.kind !== 'royal-swap' && isCenter(move.x,move.y)) controlled.add(move.x+','+move.y);
      }
    }
    return centerControl * (controlled.size + 2 * occupied) + development * advanced;
  };
  try {
    return scoreTeam(aiTeam) - scoreTeam(aiTeam === 'enemy' ? 'player' : 'enemy');
  } finally { state.currentTurn = previous; }
}

// Only discriminate among already competitive root choices. A necessary
// king move (including an escape from attack) or terminal win is never excluded.
export function preferPositionalCandidates(state, level, candidates, ai) {
  const tolerance = ai.tactics?.quietKing ?? 0;
  if (!tolerance || candidates.length < 2 || Math.abs(candidates[0].score) >= 100000) return candidates;
  const team = state.currentTurn;
  const opponent = team === 'enemy' ? 'player' : 'enemy';
  const kings = state.units.filter(u => state.active(u) && u.team === team && u.pieceType === 'king');
  // Do not discourage saving a king threatened by capture or an announced trap.
  const expendableKingMove = item => {
    if (item.action.kind !== 'move') return false;
    const king = kings.find(u => u.id === item.action.unitId);
    if (!king) return false;
    if (state.pendingClosure?.x === king.x && state.pendingClosure?.y === king.y) return false;
    return !canTeamReachSquare(state,level,opponent,king.x,king.y,['capture']);
  };
  const threshold = candidates[0].score - tolerance;
  const alternatives = candidates.filter(item => item.score >= threshold && !expendableKingMove(item));
  return alternatives.length ? alternatives : candidates;
}

function proximityScore(state, team) {
  const own = state.units.filter(unit => state.active(unit) && unit.team === team);
  const opponents = state.units.filter(unit => state.active(unit) && unit.team !== team);
  if (!own.length || !opponents.length) return 0;
  let distance = 0;
  for (const target of opponents) {
    distance += Math.min(...own.map(unit =>
      Math.max(Math.abs(unit.x - target.x), Math.abs(unit.y - target.y))));
  }
  return -distance;
}

function threatenedUnits(state, level, team, movesFor = optionsFor) {
  const targets = new Set();
  const previousTurn = state.currentTurn;
  state.currentTurn = team;
  try {
    for (const unit of state.units) {
      if (!state.active(unit) || unit.team !== team) continue;
      for (const move of movesFor(state, level, unit)) {
        if (move.kind !== 'capture') continue;
        const occupant = state.activeAt(move.x, move.y);
        if (occupant && occupant.team !== team) targets.add(occupant.id);
      }
    }
  } finally {
    state.currentTurn = previousTurn;
  }
  return targets;
}
