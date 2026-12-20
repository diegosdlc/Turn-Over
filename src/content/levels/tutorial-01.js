import { createInitialBand, FACINGS, PIECES } from '../bands.js?v=20260821-evolution-3';
import { levelPointLimit, levelBalance, aiProfileForLevel, enemyBandForLevel, obstaclesForLevel } from '../balance.js?v=20261130-ai-position-1';
import { STANDARD_BOARD } from './shared.js';

const PLAYER_POSITIONS = Object.freeze({
  king: { x: 2, y: 7 },
  queen: { x: 3, y: 7 },
  pawn: { x: 3, y: 6 },
  bishop: { x: 0, y: 7 },
  knight: { x: 0, y: 7 },
  rook: { x: 0, y: 7 }
});

function cleanCarriedBand(playerBand, playerFactionId) {
  if (!Array.isArray(playerBand) || !playerBand.length) {
    return createInitialBand({
      team: 'player',
      factionId: playerFactionId,
      positions: PLAYER_POSITIONS,
      facing: FACINGS.NORTH
    });
  }

  return playerBand.map((unit, index) => {
    const piece = PIECES[unit.pieceType];
    return {
      id: unit.id ?? `player-carried-${unit.pieceType}-${index + 1}`,
      team: 'player',
      faction: unit.faction ?? playerFactionId,
      facing: unit.facing ?? FACINGS.NORTH,
      name: unit.name ?? piece.name,
      pieceType: unit.pieceType,
      fallbackGlyph: unit.fallbackGlyph ?? piece.fallbackGlyph,
      moveProfile: piece.moveProfile,
      evolutionProfile: piece.evolutionProfile ?? null,
      evolutionStage: unit.evolutionStage ?? 'base',
      x: unit.x ?? 0,
      y: unit.y ?? 7
    };
  });
}

// The first closing-cell warning is a timed lesson across all campaign levels.
const TRAP_TUTORIAL_TIP = Object.freeze({
  id: 'arena-traps',
  textKey: 'tutorial.arena_traps',
  anchor: { type: 'board' },
  phase: 'play',
  trigger: 'trap-warning'
});

export function createTutorialEncounter({
  id,
  playerFactionId = 'green',
  playerBand = null,
  tutorialSteps = [],
  tutorialTips = []
}) {
  const balance = levelBalance(id);
  const aiProfile = aiProfileForLevel(id);
  if (balance.kind !== 'campaign') throw new Error('Nivel de campaña inválido: ' + id);
  const playerUnits = cleanCarriedBand(playerBand, playerFactionId);
  const enemyUnits = enemyBandForLevel(id, playerFactionId);
  const missionKing = balance.missionKingPosition ? {
    id: id + '-mission-king',
    team: 'player',
    faction: playerFactionId,
    facing: FACINGS.NORTH,
    name: PIECES.king.name,
    pieceType: 'king',
    fallbackGlyph: PIECES.king.fallbackGlyph,
    moveProfile: PIECES.king.moveProfile,
    evolutionProfile: null,
    evolutionStage: null,
    missionKing: true,
    ...balance.missionKingPosition
  } : null;

  return Object.freeze({
    id,
    name: balance.name,
    nameKey: balance.nameKey,
    nextLevelId: balance.nextLevelId,
    board: STANDARD_BOARD,
    teams: {
      player: playerFactionId,
      enemy: enemyUnits[0].faction
    },
    deployment: {
      team: 'player',
      mode: 'alternating',
      firstTeam: 'player',
      rounds: 3,
      initialEnemyPieceTypes: ['king'],
      rows: [6, 7],
      enemyRows: [0, 1],
      pointLimit: levelPointLimit(id, enemyUnits)
    },
    music: {
      track: './assets/music/magiksolo-pirate-tavern-full-version-167990.mp3',
      volume: 0.45,
      loop: true
    },
    ai: {
      team: 'enemy',
      depth: balance.aiDepth,
      randomness: balance.aiRandomness,
      aggression: balance.aiAggression,
      profileId: aiProfile.id,
      weights: { ...aiProfile.weights },
      tactics: { ...aiProfile.tactics },
      thinkDelayMs: balance.aiThinkDelayMs
    },
    rules: {
      victory: balance.victory,
      captureChoice: true,
      encroachmentStartAction: balance.encroachmentStartAction,
      ...(balance.targetRow === null ? {} : { targetRow: balance.targetRow }),
      ...(balance.surviveRounds === null ? {} : { surviveRounds: balance.surviveRounds })
    },
    units: [...playerUnits, ...(missionKing ? [missionKing] : []), ...enemyUnits],
    boardElements: obstaclesForLevel(id),
    specialTiles: [],
    tutorial: {
      enabledByDefault: false,
      steps: tutorialSteps,
      tips: [
        ...tutorialTips,
        ...(Number.isInteger(balance.encroachmentStartAction) ? [TRAP_TUTORIAL_TIP] : [])
      ]
    }
  });
}

const TUTORIAL_STEPS = Object.freeze([
  {
    id: 'deployment-select',
    textKey: 'tutorial.deployment_select',
    anchor: { type: 'notebook' },
    phase: 'deployment',
    advanceOn: 'deployment-unit-selected'
  },
  {
    id: 'deployment-place',
    textKey: 'tutorial.deployment_place',
    anchor: { type: 'deployment-board' },
    phase: 'deployment',
    advanceOn: 'deployment-unit-placed'
  },
  {
    id: 'deployment-rounds',
    textKey: 'tutorial.deployment_rounds',
    anchor: { type: 'notebook' },
    phase: 'deployment',
    advanceOn: 'deployment-round-confirmed',
    alsoAdvanceOn: ['deployment-unit-selected'],
    keepNotebookClear: true
  },
  {
    id: 'select-piece',
    text: 'Toca una de tus piezas para ver sus movimientos posibles.', textKey: 'tutorial.select_piece',
    anchor: { type: 'board' },
    phase: 'play',
    advanceOn: 'unit-selected'
  },
  {
    id: 'move-piece',
    text: 'Las casillas verdes son movimientos disponibles. Toca una para mover.', textKey: 'tutorial.move_piece',
    // Avoid anchoring the card directly on a highlighted move square.
    anchor: { type: 'board' },
    phase: 'play',
    advanceOn: 'move-completed'
  },
  {
    id: 'pawn-promotion',
    textKey: 'tutorial.pawn_promotion',
    anchor: { type: 'board' },
    phase: 'play',
    advanceOn: 'acknowledged'
  },
  {
    id: 'capture-choice',
    text: 'Al atacar una pieza puedes capturarla o destruirla desde los botones que emergen de ella.', textKey: 'tutorial.capture_choice',
    anchor: { type: 'board' },
    phase: 'play',
    advanceOn: 'capture-resolved'
  }
]);

export function createTutorial01({ playerFactionId = 'green', playerBand = null } = {}) {
  return createTutorialEncounter({
    id: 'tutorial-01',
    playerFactionId,
    playerBand,
    tutorialSteps: TUTORIAL_STEPS
  });
}

export const tutorial01 = createTutorial01();
