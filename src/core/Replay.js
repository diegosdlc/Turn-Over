import { GameState } from './GameState.js?v=20261130-qa007-rescue-1';
import { applyCombatAction, completeTurnLifecycle, resolveTurnLifecycle } from './TurnEngine.js?v=20261130-qa004-1';
import { BALANCE } from '../content/balance.js?v=20261130-ai-position-1';
import { RANDOM_VERSION } from './SeededRandom.js';

// Bump when rules or the replay contract change incompatibly.
export const REPLAY_VERSION = 1;
export const REPLAY_ENGINE = '20261130-qa007-rescue-1';
const jsonCopy = value => JSON.parse(JSON.stringify(value));
const STATE_KEYS = [
  'units','boardElements','combatActionsCompleted','pendingClosure','encroachmentSeed','matchSeed',
  'currentTurn','roundsElapsed','finished','turnResult','phase','deploymentMode','deploymentRound',
  'deploymentTurn','deploymentCommittedIds','initialEnemyDeploymentIds','teamEvolution'
];

// JSON normalization first: undefined properties and array entries follow the
// same semantics as browser exports. Object key order is immaterial; array
// order is significant, especially unit order for generated legal actions.
function canonical(value) {
  if (value === null || typeof value !== 'object') return JSON.stringify(value);
  if (Array.isArray(value)) return '[' + value.map(canonical).join(',') + ']';
  return '{' + Object.keys(value).sort().map(key=>JSON.stringify(key)+':'+canonical(value[key])).join(',') + '}';
}
export function replayHash(value) {
  const text = canonical(jsonCopy(value));
  let hash = 0xcbf29ce484222325n;
  // FNV-1a 64-bit over UTF-16 code units, not a cryptographic signature.
  for(let i=0;i<text.length;i++) hash=BigInt.asUintN(64,(hash^BigInt(text.charCodeAt(i)))*0x100000001b3n);
  return hash.toString(16).padStart(16,'0');
}
export function replayState(state) {
  return jsonCopy(Object.fromEntries(STATE_KEYS.map(key=>[key,state[key]])));
}
export function stateHash(state) { return replayHash(replayState(state)); }

export function createReplayHeader(level, state, reason = 'new') {
  if (level.behavior && Object.values(level.behavior).some(v=>typeof v==='function')) {
    return {version:REPLAY_VERSION, engine:REPLAY_ENGINE, unsupported:'level-behavior-hooks'};
  }
  const config=jsonCopy({
    level:{id:level.id,board:level.board,rules:level.rules,units:level.units,boardElements:level.boardElements,
      deployment:level.deployment,teams:level.teams,ai:level.ai},
    pieceCosts:BALANCE.pieceCosts
  });
  const initial=replayState(state);
  return {version:REPLAY_VERSION,engine:REPLAY_ENGINE,randomVersion:RANDOM_VERSION,reason,
    config,configHash:replayHash(config),initial,initialHash:replayHash(initial),
    stepCount:0,lastHash:replayHash(initial)};
}

export function makeReplayStep(header, command, state) {
  const step={index:header.stepCount+1,command:jsonCopy(command),beforeHash:header.lastHash,afterHash:stateHash(state)};
  header.stepCount=step.index;
  header.lastHash=step.afterHash;
  return step;
}

// No AI search, UI, localStorage or campaign progression. Every recorded
// command is re-applied using authoritative operations, not saved snapshots.
function applyCommand(state, command) {
  const level=state.level;
  const unit=()=>state.units.find(u=>u.id===command.unitId);
  switch(command.kind){
    case 'deployment.place':
      return state.placeDeploymentUnit(unit(),command.x,command.y);
    case 'deployment.reserve':
      return state.reserveDeploymentUnit(unit());
    case 'deployment.confirm':
      return state.canFinishDeploymentRound() && state.advanceDeploymentRound();
    case 'deployment.enemy-wave':
      if (!state.isAlternatingDeployment() || state.deploymentTurn!=='enemy' || !Array.isArray(command.placements)) return false;
      for(const placement of command.placements){
        const piece=state.units.find(u=>u.id===placement.unitId);
        if (!piece || piece.team!=='enemy' || !state.placeDeploymentUnit(piece,placement.x,placement.y)) return false;
      }
      return state.finishEnemyDeploymentRound();
    case 'combat.started':
      return state.beginPlay();
    case 'combat.action':
      return Boolean(applyCombatAction(state,level,command.action));
    case 'combat.lifecycle':
      return completeTurnLifecycle(state,level).status!=='inactive';
    case 'turn.resolve':
      return resolveTurnLifecycle(state,level).status!=='inactive';
    default:
      return false;
  }
}
function fail(status,reason,extra={}){return {status,reason,...extra};}

export function replayMatch(match) {
  const header=match?.replay;
  if (!header) return fail('partial','legacy-log-without-replay');
  if (header.unsupported) return fail('unsupported',header.unsupported);
  if (header.version!==REPLAY_VERSION || header.engine!==REPLAY_ENGINE || header.randomVersion!==RANDOM_VERSION)
    return fail('unsupported','version-mismatch');
  if (header.error) return fail('partial','recording-error');
  if (match.droppedEvents>0) return fail('partial','truncated-log',{droppedEvents:match.droppedEvents});
  if (!Array.isArray(match.events)) return fail('invalid','missing-events');
  try{
    if(replayHash(header.config)!==header.configHash) return fail('diverged','config-hash',{step:0});
    if(replayHash(header.initial)!==header.initialHash) return fail('diverged','initial-hash',{step:0});
    if(replayHash(header.config.pieceCosts)!==replayHash(BALANCE.pieceCosts))
      return fail('unsupported','piece-cost-table-mismatch');
    const level=jsonCopy(header.config.level);
    // Hydrate the exact recorded state instead of constructing a new campaign
    // or invoking migration logic. Only explicitly allowed state fields copied.
    const state=Object.assign(Object.create(GameState.prototype),{level,selectedId:null,pendingCapture:null});
    // Historical replay headers predate the player-first campaign order.
    state.legacyEnemyFirst = level.deployment?.mode === 'alternating' && !level.deployment.firstTeam;
    for(const key of STATE_KEYS) if(Object.hasOwn(header.initial,key)) state[key]=jsonCopy(header.initial[key]);
    let index=0, awaitingLifecycle=false, lastSeq=0;
    for(const event of match.events){
      if(event.seq!==lastSeq+1) return fail('partial','event-sequence-gap',{seq:event.seq,verifiedSteps:index});
      lastSeq=event.seq;
      if(event.type==='match.ended'){
        if(!state.finished || state.turnResult?.winner!==event.details?.winner || state.turnResult?.reason!==event.details?.reason)
          return fail('diverged','terminal-result',{seq:event.seq,step:index,actual:state.turnResult,expected:event.details});
      }
      if(event.type!=='replay.step') continue;
      const step=event.details;
      const locate={step:index+1,seq:event.seq,command:step?.command};
      if(step?.index!==index+1) return fail('partial','step-sequence-gap',locate);
      const before=stateHash(state);
      if(before!==step.beforeHash) return fail('diverged','before-hash',{...locate,expected:step.beforeHash,actual:before});
      const kind=step.command?.kind;
      if(awaitingLifecycle !== (kind==='combat.lifecycle'))
        return fail('diverged','action-lifecycle-order',locate);
      let accepted;
      try{accepted=applyCommand(state,step.command);}
      catch(error){return fail('diverged','command-error',{...locate,message:String(error)});}
      if(!accepted) return fail('diverged','illegal-command',locate);
      awaitingLifecycle=kind==='combat.action';
      const after=stateHash(state);
      if(after!==step.afterHash) return fail('diverged','after-hash',{...locate,expected:step.afterHash,actual:after});
      index++;
    }
    if(index!==header.stepCount) return fail('partial','missing-replay-steps',{verifiedSteps:index,expectedSteps:header.stepCount});
    if(stateHash(state)!==header.lastHash) return fail('diverged','tail-hash',{step:index,expected:header.lastHash,actual:stateHash(state)});
    if(awaitingLifecycle) return fail('partial','unfinished-action',{verifiedSteps:index});
    return {status:header.reason==='resumed'?'partial':'verified',
      ...(header.reason==='resumed'?{reason:'resumed-segment'}:{}),verifiedSteps:index,
      finished:state.finished,result:state.turnResult??null,lastHash:header.lastHash};
  }catch(error){return fail('invalid','malformed-replay',{message:String(error)});}
}

export function replayExport(input) {
  const data=typeof input==='string'?JSON.parse(input):input;
  if(data?.schema!==1 || !Array.isArray(data.matches)) throw new Error('Unsupported match log export');
  return data.matches.map(match=>({id:match?.id,levelId:match?.levelId,...replayMatch(match)}));
}
