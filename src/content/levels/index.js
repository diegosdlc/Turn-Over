import { t } from '../../i18n/index.js';
import { BALANCE } from '../balance.js?v=20261130-ai-position-1';
import { createTutorialEncounter } from './tutorial-01.js?v=20261130-ai-position-1';
import { defaultEvolvedBand } from './tutorial-02.js?v=20261130-ai-position-1';
import { listMechanicLabs } from './labs/index.js?v=20261130-ai-position-1';
import { createTutorial01, tutorial01 } from './tutorial-01.js?v=20261130-ai-position-1';
import { createTutorial02, tutorial02 } from './tutorial-02.js?v=20261130-ai-position-1';
import { createTutorial03, tutorial03 } from './tutorial-03.js?v=20261130-ai-position-1';
import { createTutorial04, tutorial04 } from './tutorial-04.js?v=20261130-ai-position-1';
import {
  createCaptureKingScenario,
  createEscortKingScenario,
  createSurvivalScenario,
  scenarioCaptureKing,
  scenarioEscortKing,
  scenarioSurvive
} from './scenarios.js?v=20260822-victory-1';

const SCENARIOS = Object.freeze([
  scenarioCaptureKing,
  scenarioEscortKing,
  scenarioSurvive
]);

const LEVEL_FACTORIES = new Map([
  [tutorial01.id, createTutorial01],
  [tutorial02.id, createTutorial02],
  [tutorial03.id, createTutorial03],
  [tutorial04.id, createTutorial04],
  [scenarioCaptureKing.id, createCaptureKingScenario],
  [scenarioEscortKing.id, createEscortKingScenario],
  [scenarioSurvive.id, createSurvivalScenario]
]);

export function getLevel(levelId, options = {}) {
  const createLevel = LEVEL_FACTORIES.get(levelId);
  if (createLevel) return createLevel(options);
  if (!BALANCE.campaignIds.includes(levelId)) return null;
  const { playerFactionId = 'green', playerBand = null } = options;
  return createTutorialEncounter({
    id: levelId,
    playerFactionId,
    playerBand: playerBand?.length ? playerBand :
      (levelId === BALANCE.campaignIds[0] ? null : defaultEvolvedBand(playerFactionId))
  });
}

export function listLevels() {
  return [
    ...BALANCE.campaignIds,
    ...SCENARIOS.map(level => level.id)
  ].map(levelId => getLevel(levelId));
}

export { listMechanicLabs };

export function listScenarioLevels() {
  return SCENARIOS.map(level => ({ id: level.id, name: level.nameKey ? t(level.nameKey) : level.name }));
}

export function getNextLevel(level, options = {}) {
  return level?.nextLevelId ? getLevel(level.nextLevelId, {
    playerFactionId: level.teams.player,
    ...options
  }) : null;
}

export { playerPresetBandForLevel } from '../balance.js?v=20261130-ai-position-1';
