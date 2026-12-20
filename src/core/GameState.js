import {
  applyEvolutionEvent,
  createTeamEvolutionState,
  evolutionCapabilitiesFor,
  initialEvolutionState,
  normalizeEvolutionStage
} from './evolution.js?v=20260821-evolution-3';
import { pointCostForUnit } from '../content/balance.js?v=20261130-ai-position-1';
import { facingForDisplacement } from './facing.js';
import { hashSeed, validSeed, seedStreams } from './SeededRandom.js';

const NEXT_TEAM = Object.freeze({ player: 'enemy', enemy: 'player' });
const OPPOSITE_FACING = Object.freeze({ north: 'south', south: 'north' });
const MOVE_ORIGINS = new WeakMap(); // Transient; no changes to saved-game schema.

function clone(value) {
  return typeof structuredClone === 'function'
    ? structuredClone(value)
    : JSON.parse(JSON.stringify(value));
}

function physicallyActive(unit) {
  return Boolean(unit && !unit.captured && !unit.destroyed && !unit.inReserve);
}

export function completeUnitMove(state, level, unit, action) {
  if (!unit || !Number.isInteger(action?.x) || !Number.isInteger(action?.y)) return false;
  const previous = MOVE_ORIGINS.get(unit);
  MOVE_ORIGINS.delete(unit);
  const fromX = Number.isInteger(action.fromX) ? action.fromX : (previous?.x ?? unit.x);
  const fromY = Number.isInteger(action.fromY) ? action.fromY : (previous?.y ?? unit.y);
  unit.x = action.x;
  unit.y = action.y;
  const evolved = applyEvolutionEvent({
    state,
    level,
    unit,
    event: {
      type: 'move-completed',
      kind: action.kind ?? 'move',
      x: action.x,
      y: action.y,
      targetId: action.targetId ?? null
    }
  });

  // Use the board's isometric projection: even board-axis east/west moves
  // change the vertical position on screen. Purely lateral moves keep facing.
  unit.facing = facingForDisplacement(level, fromX, fromY, action.x, action.y, unit.facing);
  return evolved;
}

// Captures can stack multiple friendly prisoners on a tile. Vacating it
// makes room for exactly one active unit, not the entire stack. Preserve the
// remaining prisoners and release them in stable roster order on later exits.
function releaseFriendlyPrisoners(state, x, y, team) {
  if (x == null || y == null) return;
  const prisoner = state.units.find(piece => piece.captured && !piece.destroyed &&
    piece.x === x && piece.y === y && piece.team === team);
  if (!prisoner) return;
  prisoner.captured = false;
  prisoner.capturedBy = null;
}

export function applyRookShieldRejection(state, level, attacker, target) {
  if (!physicallyActive(attacker) || !physicallyActive(target)) return false;
  if (!evolutionCapabilitiesFor(target).rejectsFirstAttack) return false;
  if ((target.evolutionState?.shieldCharges ?? 0) < 1) return false;

  target.evolutionState.shieldCharges -= 1;
  const dx = Math.sign(target.x - attacker.x);
  const dy = Math.sign(target.y - attacker.y);
  const x = target.x + dx;
  const y = target.y + dy;
  const size = level.board.size ?? 8;
  const blocked = x < 0 || x >= size || y < 0 || y >= size ||
    (state.boardElements ?? level.boardElements)?.some(element => element.blocking && element.x === x && element.y === y) ||
    state.units.some(unit => physicallyActive(unit) && unit.x === x && unit.y === y) ||
    state.units.some(unit => unit.captured && !unit.destroyed && unit.x === x && unit.y === y);

  if (!blocked) {
    const originX = attacker.x;
    const originY = attacker.y;
    attacker.x = null;
    attacker.y = null;
    releaseFriendlyPrisoners(state, originX, originY, attacker.team);
    completeUnitMove(state, level, attacker, { kind: 'rejected', x, y, fromX: originX, fromY: originY });
  }
  return true;
}

export function applyRoyalSwap(state, first, second) {
  if (!physicallyActive(first) || !physicallyActive(second) || first.team !== second.team) return false;
  if ((state.teamEvolution?.[first.team]?.royalSwapCharges ?? 0) < 1) return false;
  if (!evolutionCapabilitiesFor(first).royalSwap || !evolutionCapabilitiesFor(second).royalSwap) return false;
  if (!['king', 'queen'].includes(first.pieceType) || !['king', 'queen'].includes(second.pieceType) || first.pieceType === second.pieceType) return false;

  const firstPosition = { x: first.x, y: first.y };
  const secondPosition = { x: second.x, y: second.y };
  first.x = null;
  first.y = null;
  second.x = null;
  second.y = null;
  first.x = secondPosition.x;
  first.y = secondPosition.y;
  second.x = firstPosition.x;
  second.y = firstPosition.y;
  first.facing = facingForDisplacement(state.level, firstPosition.x, firstPosition.y, first.x, first.y, first.facing);
  second.facing = facingForDisplacement(state.level, secondPosition.x, secondPosition.y, second.x, second.y, second.facing);
  state.teamEvolution[first.team].royalSwapCharges -= 1;
  return true;
}

// Plan three enemy waves by points instead of counting pieces. The enemy
// budget is derived from its reserve (the initial garrison is already placed).
// Find the smallest per-round cap that can fit every reserve piece.
export function planDeploymentWaves(units, costOf) {
  const pieces = units.map(unit => ({ id: unit.id, cost: costOf(unit) }))
    .sort((a, b) => b.cost - a.cost || a.id.localeCompare(b.id));
  if (!pieces.length) return { quota: 0, waves: [[], [], []] };
  const total = pieces.reduce((sum, piece) => sum + piece.cost, 0);
  const minimum = Math.max(Math.ceil(total / 3), ...pieces.map(piece => piece.cost));
  for (let quota = minimum; quota <= total; quota++) {
    const waves = [[], [], []];
    const spent = [0, 0, 0];
    const search = index => {
      if (index === pieces.length) return pieces.length < 3 || waves.every(wave => wave.length);
      if (waves.filter(wave => !wave.length).length > pieces.length - index) return false;
      const piece = pieces[index];
      const tried = new Set();
      for (let round = 0; round < 3; round++) {
        if (spent[round] + piece.cost > quota || tried.has(spent[round])) continue;
        tried.add(spent[round]);
        waves[round].push(piece.id);
        spent[round] += piece.cost;
        if (search(index + 1)) return true;
        spent[round] -= piece.cost;
        waves[round].pop();
      }
      return false;
    };
    if (search(0)) return { quota, waves };
  }
  throw new Error('No se pueden distribuir las piezas rivales en tres rondas.');
}

export class GameState {
  constructor(level, { seed = hashSeed(level.id ?? '') } = {}) {
    if (!validSeed(seed)) throw new RangeError('Seed must be an unsigned 32-bit integer');
    this.level = level;
    this.matchSeed = seed;
    this.reset();
  }

  reset() {
    this.boardElements = clone(this.level.boardElements ?? []);
    this.combatActionsCompleted = 0;
    this.pendingClosure = null;
    this.encroachmentSeed = seedStreams(this.matchSeed).arena;
    this.turnResult = null;
    this.units = clone(this.level.units).map(unit => ({
      ...unit,
      evolutionStage: normalizeEvolutionStage(unit),
      evolutionState: initialEvolutionState(unit),
      inReserve: false,
      captured: false,
      destroyed: false,
      capturedBy: null,
      recruitedBy: null
    }));
    this.selectedId = null;
    this.currentTurn = 'player';
    this.roundsElapsed = 0;
    this.finished = false;
    this.pendingCapture = null;
    this.phase = this.level.deployment ? 'deployment' : 'play';
    this.deploymentMode = this.level.deployment?.mode ?? 'classic';
    this.deploymentRound = 1;
    this.deploymentTurn = this.isAlternatingDeployment() ? (this.level.deployment.firstTeam ?? 'player') : 'player';
    this.deploymentCommittedIds = [];
    this.initialEnemyDeploymentIds = [];

    if (this.isDeploying()) {
      const team = this.deploymentTeam();
      const usesBudget = this.deploymentPointLimit() != null || this.isAlternatingDeployment();
      this.units
        .filter(unit => unit.team === team && !unit.missionKing)
        .forEach(unit => {
          unit.x = null;
          unit.y = null;
          unit.inReserve = usesBudget;
        });
      const missionKings = this.units.filter(unit => unit.team === team && unit.missionKing);
      for (const king of missionKings) {
        this.deploymentCommittedIds.push(king.id);
      }
      if (this.isAlternatingDeployment()) {
        const enemies = this.units.filter(unit => unit.team === 'enemy');
        const types = this.level.deployment.initialEnemyPieceTypes ?? ['king'];
        const fixed = enemies.filter(unit => types.includes(unit.pieceType));
        const initial = fixed.length ? fixed : enemies.slice(0, 1);
        const fixedIds = new Set(initial.map(unit => unit.id));
        this.initialEnemyDeploymentIds = [...fixedIds];
        for (const enemy of enemies) {
          if (fixedIds.has(enemy.id)) {
            this.deploymentCommittedIds.push(enemy.id);
          } else {
            enemy.inReserve = true;
            enemy.x = null;
            enemy.y = null;
          }
        }
      }
    }

    this.teamEvolution = createTeamEvolutionState(this.units.filter(unit => !unit.inReserve));
  }

  active(unit) {
    if (!physicallyActive(unit)) return false;
    if (this.isDeploying() || this.finished) return true;

    const victory = this.level?.rules?.victory ?? 'elimination';
    if (victory === 'escort-king') {
      const missionKing = this.units.find(piece => piece.team === 'player' && piece.missionKing);
      const playerKing = missionKing
        ? (physicallyActive(missionKing) ? missionKing : null)
        : this.units.find(piece => physicallyActive(piece) && piece.team === 'player' && piece.pieceType === 'king');
      if (!playerKing && unit.team === 'player') return false;
      const targetRow = Number.isInteger(this.level?.rules?.targetRow) ? this.level.rules.targetRow : 0;
      if (playerKing?.y === targetRow && unit.team === 'enemy') return false;
    }

    if (victory === 'survive') {
      const rounds = Math.max(1, Number(this.level?.rules?.surviveRounds) || 1);
      if (this.roundsElapsed >= rounds && unit.team === 'enemy') return false;
    }

    return true;
  }

  activeAt(x, y) {
    return this.units.find(unit => this.active(unit) && unit.x === x && unit.y === y) ?? null;
  }

  prisonersAt(x, y) {
    return this.units.filter(unit => unit.captured && !unit.destroyed && unit.x === x && unit.y === y);
  }

  selected() {
    return this.units.find(unit => unit.id === this.selectedId) ?? null;
  }

  unresolvedPrisoners() {
    return this.units.filter(unit => unit.captured && !unit.destroyed);
  }

  setSelected(unitId) {
    this.selectedId = unitId;
  }

  clearSelection() {
    this.selectedId = null;
  }

  setFacing(unit, facing) {
    if (!unit || !OPPOSITE_FACING[facing]) return false;
    unit.facing = facing;
    return true;
  }

  turnAround(unit) {
    if (!unit || !OPPOSITE_FACING[unit.facing]) return false;
    unit.facing = OPPOSITE_FACING[unit.facing];
    return true;
  }

  isDeploying() {
    return this.phase === 'deployment';
  }

  deploymentTeam() {
    return this.level.deployment?.team ?? 'player';
  }

  isAlternatingDeployment() {
    return this.isDeploying() && this.deploymentMode === 'alternating';
  }

  isDeploymentCommitted(unit) {
    return this.deploymentCommittedIds.includes(unit?.id);
  }

  enemyDeploymentPlan() {
    const reserve = this.deploymentRoster('enemy')
      .filter(unit => !this.initialEnemyDeploymentIds.includes(unit.id));
    return planDeploymentWaves(reserve, unit => this.deploymentUnitCost(unit));
  }

  deploymentRoundQuota(team) {
    if (!this.isAlternatingDeployment()) return Infinity;
    if (team === 'enemy') return this.enemyDeploymentPlan().quota;
    const budget = this.deploymentPointLimit();
    return budget == null ? Infinity : budget / 3;
  }

  deploymentRoundPlaced(team) {
    return this.deploymentUnits(team)
      .filter(unit => !this.isDeploymentCommitted(unit))
      .reduce((points, unit) => points + this.deploymentUnitCost(unit), 0);
  }

  advanceDeploymentRound() {
    if (!this.canFinishDeploymentRound() || (this.legacyEnemyFirst && this.deploymentRound === 3)) return false;
    this.deploymentCommittedIds.push(...this.deploymentUnits('player')
      .filter(unit => !this.isDeploymentCommitted(unit)).map(unit => unit.id));
    if (this.legacyEnemyFirst) this.deploymentRound += 1;
    this.deploymentTurn = 'enemy';
    this.clearSelection();
    return true;
  }

  canFinishDeploymentRound() {
    if (!this.isAlternatingDeployment() || this.deploymentTurn !== 'player') return false;
    if (this.selected()?.inReserve) return false;
    if (this.deploymentRound < 3) return true;
    return this.legacyEnemyFirst ? this.deploymentComplete() : this.playerLineupReady();
  }

  finishEnemyDeploymentRound() {
    if (!this.isAlternatingDeployment() || this.deploymentTurn !== 'enemy') return false;
    if (this.enemyDeploymentPlan().waves[this.deploymentRound - 1].some(id => this.units.find(u => u.id === id)?.inReserve)) return false;
    const final = !this.legacyEnemyFirst && this.deploymentRound === 3;
    if (final && !this.deploymentComplete()) return false;
    this.deploymentCommittedIds.push(...this.deploymentUnits('enemy')
      .filter(unit => !this.isDeploymentCommitted(unit)).map(unit => unit.id));
    if (final) return this.beginPlay();
    if (!this.legacyEnemyFirst) this.deploymentRound++;
    this.deploymentTurn = 'player';
    return true;
  }

  deploymentPointLimit() {
    const limit = this.level.deployment?.pointLimit;
    return Number.isFinite(limit) && limit > 0 ? limit : null;
  }

  deploymentRoster(team = this.deploymentTeam()) {
    return this.units.filter(unit => unit.team === team && !unit.captured && !unit.destroyed);
  }

  deploymentUnitCost(unit) {
    return unit?.missionKing ? 0 : pointCostForUnit(unit);
  }

  deploymentPointsSpent() {
    return this.deploymentUnits().reduce((total, unit) => total + this.deploymentUnitCost(unit), 0);
  }

  deploymentPointsRemaining() {
    const limit = this.deploymentPointLimit();
    return limit == null ? Infinity : Math.max(0, limit - this.deploymentPointsSpent());
  }

  canAffordDeploymentUnit(unit) {
    if (!unit || (unit.team !== this.deploymentTeam() && !this.isAlternatingDeployment())) return false;
    if (!unit.inReserve) return true;
    const cost = this.deploymentUnitCost(unit);
    if (unit.team === this.deploymentTeam()) {
      const limit = this.deploymentPointLimit();
      if (limit != null && this.deploymentPointsSpent() + cost > limit) return false;
    }
    return !this.isAlternatingDeployment() ||
      this.deploymentRoundPlaced(unit.team) + cost <= this.deploymentRoundQuota(unit.team);
  }

  deploymentRows(unit = null) {
    const size = this.level.board.size ?? 8;
    const playerRows = Array.isArray(this.level.deployment?.rows) ? this.level.deployment.rows : [];
    const rows = unit?.team === 'enemy' && this.isAlternatingDeployment()
      ? (this.level.deployment.enemyRows ?? playerRows.map(y => size - 1 - y)).slice()
      : [...playerRows];
    const depth = evolutionCapabilitiesFor(unit).deploymentDepth;
    if (!Number.isInteger(depth) || depth < 1) return rows;
    const advancedRows = unit.team === 'enemy'
      ? Array.from({ length: depth }, (_, index) => index)
      : Array.from({ length: depth }, (_, index) => size - 1 - index);
    return [...new Set([...rows, ...advancedRows])];
  }

  deploymentUnits(team = this.deploymentTeam()) {
    return this.units.filter(unit => this.active(unit) && unit.team === team);
  }

  isDeploymentCell(x, y, unit = null) {
    const size = this.level.board.size ?? 8;
    return Number.isInteger(x) && Number.isInteger(y) &&
      x >= 0 && x < size && y >= 0 && y < size &&
      this.deploymentRows(unit).includes(y);
  }

  deploymentCellBlocked(x, y, ignoredUnitId = null) {
    const occupied = this.activeAt(x, y);
    if (occupied && occupied.id !== ignoredUnitId) return true;
    return (this.boardElements ?? []).some(element => element.blocking && element.x === x && element.y === y);
  }

  canDeployAt(unit, x, y) {
    if (!this.isDeploying() || !unit || unit.missionKing) return false;
    if (this.isAlternatingDeployment()) {
      if (unit.team !== this.deploymentTurn || this.isDeploymentCommitted(unit)) return false;

    } else if (unit.team !== this.deploymentTeam()) return false;
    if (unit.inReserve && !this.canAffordDeploymentUnit(unit)) return false;
    if (!this.isDeploymentCell(x, y, unit)) return false;
    return !this.deploymentCellBlocked(x, y, unit.id);
  }

  placeDeploymentUnit(unit, x, y) {
    if (!this.canDeployAt(unit, x, y)) return false;
    unit.inReserve = false;
    unit.x = x;
    unit.y = y;
    return true;
  }

  reserveDeploymentUnit(unit) {
    if (!this.isDeploying() || !unit || unit.missionKing || unit.team !== this.deploymentTeam()) return false;
    if (this.isAlternatingDeployment() && (this.deploymentTurn !== 'player' || this.isDeploymentCommitted(unit))) return false;
    unit.inReserve = true;
    unit.x = null;
    unit.y = null;
    if (this.selectedId === unit.id) this.clearSelection();
    return true;
  }

  playerLineupReady() {
    const units = this.deploymentUnits();
    if (!units.some(unit => !unit.missionKing)) return false;
    const limit = this.deploymentPointLimit();
    if (limit != null && this.deploymentPointsSpent() > limit) return false;
    if (!units.every(unit => this.isDeploymentCell(unit.x, unit.y, unit) && !this.deploymentCellBlocked(unit.x, unit.y, unit.id))) return false;
    const occupiedCells = new Set(units.map(unit => `${unit.x},${unit.y}`));
    return occupiedCells.size === units.length;
  }

  deploymentComplete() {
    if (!this.playerLineupReady()) return false;
    if (this.isAlternatingDeployment()) {
      if (this.deploymentRound !== 3 || this.deploymentTurn !== (this.legacyEnemyFirst ? 'player' : 'enemy')) return false;
      if (this.deploymentRoster('enemy').some(unit => unit.inReserve)) return false;
      const enemies = this.deploymentUnits('enemy');
      if (!enemies.every(unit => this.isDeploymentCell(unit.x, unit.y, unit) && !this.deploymentCellBlocked(unit.x, unit.y, unit.id))) return false;
    }
    return true;
  }

  beginPlay() {
    if (!this.isDeploying() || this.selected()?.inReserve || !this.deploymentComplete()) return false;
    this.phase = 'play';
    this.deploymentTurn = 'player';
    this.currentTurn = 'player';
    this.roundsElapsed = 0;
    this.teamEvolution = createTeamEvolutionState(this.units.filter(unit => this.active(unit)));
    this.clearSelection();
    return true;
  }

  releaseFriendlyPrisonerFrom(x, y, team) {
    releaseFriendlyPrisoners(this, x, y, team);
  }

  leaveOrigin(unit) {
    const originX = unit.x;
    const originY = unit.y;
    this.level.behavior?.beforeLeaveOrigin?.({ state: this, unit, x: originX, y: originY });
    MOVE_ORIGINS.set(unit, { x: originX, y: originY });
    unit.x = null;
    unit.y = null;
    this.releaseFriendlyPrisonerFrom(originX, originY, unit.team);
  }

  completeMove(unit, action) {
    const changed = completeUnitMove(this, this.level, unit, action);
    if (unit?.team === 'enemy') this.roundsElapsed += 1;
    return changed;
  }

  rejectAttack(attacker, target) {
    const rejected = applyRookShieldRejection(this, this.level, attacker, target);
    if (rejected && attacker?.team === 'enemy') this.roundsElapsed += 1;
    return rejected;
  }

  swapRoyalPair(first, second) {
    const swapped = applyRoyalSwap(this, first, second);
    if (swapped && first?.team === 'enemy') this.roundsElapsed += 1;
    return swapped;
  }

  changeTurn() {
    if (this.level.behavior?.beforeChangeTurn?.({ state: this }) === false) return;
    this.currentTurn = NEXT_TEAM[this.currentTurn];
  }
}
