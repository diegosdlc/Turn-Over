import { GameState } from '../src/core/GameState.js';
import { AIController, simulateTurn } from '../src/ai/AIController.js';
import { deployEnemyWave } from '../src/ai/DeploymentAI.js';
import { getLevel, playerPresetBandForLevel } from '../src/content/levels/index.js';
import { applyCombatAction, completeTurnLifecycle, resolveTurnLifecycle } from '../src/core/TurnEngine.js';
import { canCloseCell } from '../src/core/encroachment.js';
import { legalActionsFor } from '../src/core/rules.js';
import { replayState, stateHash } from '../src/core/Replay.js';
import { createSeededRandom, deriveSeed, validSeed } from '../src/core/SeededRandom.js';
import { restoreSessionState } from '../src/systems/GameSessionStore.js';
import { assertStateInvariants, assertLegalActions, assertTransition, assertClosureConnectivity, requireInvariant } from './Invariants.js';

export const MISSIONS=['elimination','escort-king','capture-king','survive'];
export const FACTIONS=['green','red','yellow'];
const types=['pawn','rook','bishop','knight','queen'];
const profiles={king:'king',queen:'queen',pawn:'pawn',rook:'orthogonal',bishop:'diagonal',knight:'knight'};
const pick=(rng,items)=>items[Math.floor(rng()*items.length)];
const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);

export function choicesFor(seed,length){
  const rng=createSeededRandom(deriveSeed(seed,'choices'));
  return Array.from({length},()=>Math.floor(rng()*0x100000000));
}
export function generatedLevel(seed,mission){
  const rng=createSeededRandom(deriveSeed(seed,'position'));
  const size=5+Math.floor(rng()*2), cells=[];
  for(let y=0;y<size;y++)for(let x=0;x<size;x++) cells.push({x,y});
  for(let i=cells.length-1;i>0;i--){const j=Math.floor(rng()*(i+1));[cells[i],cells[j]]=[cells[j],cells[i]];}
  const units=[];
  for(const team of ['player','enemy']){
    const count=2+Math.floor(rng()*3);
    for(let i=0;i<count;i++){
      const pieceType=i===0?'king':pick(rng,types);
      const missionKing=mission==='escort-king'&&team==='player'&&i===0;
      const pos=cells.pop();
      units.push({id:team+'-'+i,team,pieceType,moveProfile:profiles[pieceType],
        evolutionProfile:missionKing?null:['king','queen'].includes(pieceType)?'royal':pieceType,
        evolutionStage:rng()<0.5?'evolved':'base',missionKing,
        facing:team==='player'?'north':'south',...pos});
    }
  }
  const boardElements=Array.from({length:Math.floor(rng()*5)},(_,i)=>({id:'wall-'+i,blocking:true,...cells.pop()}));
  return {id:'generated-'+mission,board:{size},rules:{victory:mission,targetRow:0,surviveRounds:8,
    ...(seed%3===0?{}:{encroachmentStartAction:4+seed%5})},units,boardElements,ai:{}};
}
function deploymentChecks(state){
  assertStateInvariants(state);
  for(const u of state.units.filter(u=>state.isDeploymentCommitted(u))){
    const hash=stateHash(state);
    requireInvariant(!state.placeDeploymentUnit(u,u.x,u.y),'INV-08','committed unit repositioned');
    requireInvariant(!state.reserveDeploymentUnit(u),'INV-08','committed unit removed');
    requireInvariant(stateHash(state)===hash,'INV-08','rejected commitment changed state');
  }
}
function deploy(state,seed,trace){
  const rng=createSeededRandom(deriveSeed(seed,'deployment-choices'));
  deploymentChecks(state);
  for(let round=1;round<=3;round++){
    while(true){
      const eligible=[];
      for(const u of state.deploymentRoster('player').filter(u=>u.inReserve)){
        for(let y=0;y<8;y++)for(let x=0;x<8;x++)if(state.canDeployAt(u,x,y))eligible.push({u,x,y});
      }
      if(!eligible.length)break;
      const {u,x,y}=pick(rng,eligible);
      trace.push({kind:'deployment.place',unitId:u.id,x,y,round});
      requireInvariant(state.placeDeploymentUnit(u,x,y),'INV-08','generated placement refused');
      deploymentChecks(state);
    }
    trace.push({kind:'deployment.confirm',round});
    requireInvariant(state.canFinishDeploymentRound()&&state.advanceDeploymentRound(),'INV-08','player round refused');
    deploymentChecks(state);
    const placements=deployEnemyWave(state,state.level,{randomizeTies:true});
    trace.push({kind:'deployment.enemy-wave',placements,round});
    deploymentChecks(state);
    requireInvariant(state.finishEnemyDeploymentRound(),'INV-08','enemy round refused');
    deploymentChecks(state);
  }
  trace.push({kind:'combat.started'});
  requireInvariant(state.phase==='play'&&state.currentTurn==='player','INV-08','full deployment cannot start');
}
function checkRestore(state){
  const restored=new GameState(state.level);
  restoreSessionState(restored,replayState(state));
  requireInvariant(stateHash(restored)===stateHash(state),'INV-12','save/restore logical state differs');
  const config={...state.level.ai,team:state.currentTurn,depth:2,searchBudgetNodes:10};
  const a=new AIController(config),b=new AIController(config);
  requireInvariant(same(a.chooseAction(state,state.level,{now:()=>0}),b.chooseAction(restored,state.level,{now:()=>1000000})),'INV-12','next decision differs after restore');
}
function checkSearch(state,actions,choice){
  const hash=stateHash(state),config={...state.level.ai,team:state.currentTurn,depth:2,searchBudgetNodes:12};
  const a=new AIController(config),b=new AIController(config);
  let tick=0;
  const first=a.chooseAction(state,state.level,{now:()=>0});
  requireInvariant(actions.some(move=>same(move,first)),'INV-06','AI chose illegal action');
  requireInvariant(stateHash(state)===hash,'INV-10','search mutated input');
  const second=b.chooseAction(state,state.level,{now:()=>tick+=1000000});
  const logical=({elapsedMs,...stats})=>stats;
  requireInvariant(same(first,second)&&same(logical(a.lastSearch),logical(b.lastSearch)),'INV-13','clock changed node-limited search');
  requireInvariant(a.lastSearch.nodes<=12,'INV-13','node cap exceeded');
  if(choice%2===0){
    const timeout=new AIController({...config,searchBudgetNodes:null,searchBudgetMs:1});
    let time=0;timeout.chooseAction(state,state.level,{now:()=>time++});
    requireInvariant(stateHash(state)===hash,'INV-10','timeout mutated input');
    let calls=0;
    try{timeout.chooseAction(state,state.level,{now:()=>{if(++calls===3)throw new Error('injected-clock-error');return 0;}});}
    catch(e){if(e.message!=='injected-clock-error')throw e;}
    requireInvariant(stateHash(state)===hash,'INV-10','exception mutated input');
  }
  return first;
}

// Choice words are independent of the current list length, so removing one
// still produces legal actions on the reduced trace. No fabricated actions.
export function runGeneratedCase(spec){
  const {seed,mission='elimination',levelId,faction='green',choices}=spec;
  if(!validSeed(seed)||!Array.isArray(choices)||choices.some(x=>!validSeed(x)))throw new TypeError('Invalid generated case');
  const level=levelId?getLevel(levelId,{playerFactionId:faction,playerBand:playerPresetBandForLevel(levelId,faction)}):generatedLevel(seed,mission);
  const state=new GameState(level,{seed});
  const initial=replayState(state),trace=[];
  try{
    if(state.isDeploying())deploy(state,seed,trace);
    // Keep an extra, physically absent reserve unit in synthetic cases.
    if(!levelId){
      const extra={...state.units[0],id:'reserve',missionKing:false,inReserve:true,x:null,y:null};
      state.units.push(extra);
      if(seed%2)state.currentTurn='enemy';
    }
    assertStateInvariants(state);
    const beforeStart=state.combatActionsCompleted,seedStart=state.encroachmentSeed;
    resolveTurnLifecycle(state,level);
    requireInvariant(state.combatActionsCompleted===beforeStart&&state.encroachmentSeed===seedStart,'INV-09','initial skip consumed action or seed');
    assertStateInvariants(state);
    for(let i=0;i<choices.length&&!state.finished;i++){
      const choice=choices[i],before=replayState(state),hash=stateHash(state);
      const actions=assertLegalActions(state);
      requireInvariant(actions.length>0,'INV-09','no legal action at ready turn');
      const attacks=actions.filter(a=>a.kind==='capture'||a.kind==='destroy');
      const pool=(choice%4===0&&attacks.length)?attacks:actions;
      let action=pool[choice%pool.length];
      trace.push({kind:'choice',index:i,word:choice,action,team:state.currentTurn});
      if(i%6===0){
        const aiAction=checkSearch(state,actions,choice);
        if(choice%3===0)action=aiAction;
        trace.at(-1).action=action;
        if(!levelId)checkRestore(state);
      }
      const invalid={...action,x:-1};
      requireInvariant(applyCombatAction(state,level,invalid)===null&&stateHash(state)===hash,'INV-06','illegal action mutated state');
      if(state.pendingClosure){
        const {x,y}=state.pendingClosure;
        canCloseCell(state,level,x,y);
        requireInvariant(stateHash(state)===hash,'INV-16','closure probe mutated state');
      }
      const simulated=simulateTurn(state,level,action);
      requireInvariant(simulated&&stateHash(state)===hash,'INV-10','simulation mutated state');
      const result=applyCombatAction(state,level,action);
      requireInvariant(Boolean(result),'INV-06','legal action rejected');
      const skips=[],closures=[];
      completeTurnLifecycle(state,level,(type,detail)=>{
        if(type==='turn.skipped')skips.push(detail.team);
        if(type==='arena.closure')closures.push(detail);
      });
      assertStateInvariants(state);
      assertTransition(before,state,skips);
      requireInvariant(stateHash(simulated)===stateHash(state),'INV-14','live/search state mismatch');
      if(closures.some(c=>c.status==='blocked'))assertClosureConnectivity(state);
      if(state.finished){
        const terminalHash=stateHash(state);
        requireInvariant(applyCombatAction(state,level,action)===null,'INV-11','terminal action accepted');
        requireInvariant(resolveTurnLifecycle(state,level).status==='inactive'&&completeTurnLifecycle(state,level).status==='inactive'&&stateHash(state)===terminalHash,'INV-11','terminal state mutated');
      }
      trace.at(-1).afterHash=stateHash(state);
    }
    return {ok:true,actions:state.combatActionsCompleted,finished:state.finished,trace,lastHash:stateHash(state)};
  }catch(error){
    return {ok:false,code:error.code??'EXCEPTION',message:String(error.message),initial,trace,state:replayState(state)};
  }
}

// Bounded delta debugging: remove chunks, then simplify individual choice
// words, keeping only candidates that reproduce the same invariant code.
export function shrinkChoices(choices, fails, maxAttempts=80){
  let current=choices.slice(), attempts=0, granularity=2;
  const check=candidate=>{if(attempts>=maxAttempts)return false;attempts++;return fails(candidate);};
  while(current.length&&attempts<maxAttempts){
    const size=Math.ceil(current.length/granularity);
    let reduced=false;
    for(let from=0;from<current.length&&attempts<maxAttempts;from+=size){
      const candidate=current.slice(0,from).concat(current.slice(from+size));
      if(check(candidate)){current=candidate;granularity=Math.max(2,granularity-1);reduced=true;break;}
    }
    if(!reduced){if(granularity>=current.length)break;granularity=Math.min(current.length,granularity*2);}
  }
  for(let i=0;i<current.length&&attempts<maxAttempts;i++){
    for(const word of [0,1,Math.floor(current[i]/2)]){
      if(word>=current[i])continue;
      const candidate=current.slice();candidate[i]=word;
      if(check(candidate)){current=candidate;break;}
    }
  }
  return {choices:current,attempts};
}
