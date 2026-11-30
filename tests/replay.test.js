import test from 'node:test';
import assert from 'node:assert/strict';
import { GameState } from '../src/core/GameState.js';
import { GameApp } from '../src/main.js';
import { MatchLog } from '../src/systems/MatchLog.js';
import { replayHash, stateHash, replayMatch, replayExport } from '../src/core/Replay.js';
import { legalActionsFor } from '../src/core/rules.js';
import { getLevel } from '../src/content/levels/index.js';
import { applyCombatAction, completeTurnLifecycle, resolveTurnLifecycle } from '../src/core/TurnEngine.js';

const storage=()=>{const data=new Map();return {getItem:k=>data.get(k)??null,setItem:(k,v)=>data.set(k,v)};};
const king=(id,team,x,y)=>({id,team,x,y,pieceType:'king',moveProfile:'king',evolutionProfile:'royal',facing:team==='player'?'north':'south'});
function fixture({rules={},units=[king('p','player',1,1),king('e','enemy',6,6)],walls=[],reason='new',actions=0,rounds=0,team='player'}={}){
  const level={id:'qa006',board:{size:8},rules:{victory:'elimination',...rules},units,boardElements:walls,ai:{}};
  const state=new GameState(level,{seed:123});
  Object.assign(state,{combatActionsCompleted:actions,roundsElapsed:rounds,currentTurn:team});
  const matchLog=new MatchLog(storage());
  matchLog.begin(level,state,{reason});
  const app=Object.assign(Object.create(GameApp.prototype),{state,level,matchLog,
    renderer:{queueMovement(){},queueImpact(){},queueDeployment(){}},tutorial:{notify(){}},
    cancelAiTurn(){},render(){},renderTurnIndicator(){},scheduleAiTurn(){},saveSession(){},showTurnPassed(){},
    finish(winner,reason){this.logEvent('match.ended',{winner,reason});},
    finishDraw(){this.logEvent('match.ended',{winner:null,reason:'no-legal-actions'});},
    finishEncroachmentLoss(){this.logEvent('match.ended',{winner:'enemy',reason:'encroachment'});}
  });
  return {state,level,matchLog,app,export:()=>JSON.parse(matchLog.exportJson()).matches[0]};
}
function move(f,action){assert.ok(action);assert.equal(f.app.applyAndPresentCombatAction(action),true);}
test('canonical hashing ignores object insertion order but preserves array order and changed state',()=>{
  assert.equal(replayHash({b:2,a:1}),replayHash({a:1,b:2}));
  assert.notEqual(replayHash([1,2]),replayHash([2,1]));
  const f=fixture(), before=stateHash(f.state);
  f.state.selectedId='p';f.state.pendingCapture={unitId:'p'};
  assert.equal(stateHash(f.state),before);
  f.state.units[0].x++;
  assert.notEqual(stateHash(f.state),before);
});
test('real GameApp combat and exact seeded closures export a reproducible history',()=>{
  const f=fixture({actions:8,rules:{encroachmentStartAction:10}});
  f.app.resolveTurn();
  for(let n=0;n<4&&!f.state.finished;n++) move(f,legalActionsFor(f.state,f.level)[0]);
  assert.ok(f.state.boardElements.some(o=>o.type==='encroachment'));
  const match=f.export(), result=replayMatch(match);
  assert.equal(result.status,'verified',JSON.stringify(result));
  assert.equal(result.verifiedSteps,9);
  assert.equal(result.lastHash,stateHash(f.state));
  assert.equal(replayExport(f.matchLog.exportJson())[0].status,'verified');
});
test('actual capture choice and terminal outcome are replayed without choosing an AI move',()=>{
  const f=fixture({units:[king('p','player',1,1),king('e','enemy',2,1)]});
  f.app.perform(f.state.units[0],{kind:'capture',x:2,y:1});
  f.app.resolveCapture('capture');
  const match=f.export(), result=replayMatch(match);
  assert.equal(result.status,'verified',JSON.stringify(result));
  assert.equal(result.finished,true);
  assert.deepEqual(result.result,{winner:'player',reason:'elimination'});
  assert.equal(match.events.find(e=>e.type==='replay.step').details.command.action.kind,'capture');
});
test('initial skipped survival turn and draw are reproducible',()=>{
  const ring=(x,y)=>[-1,0,1].flatMap(dx=>[-1,0,1].filter(dy=>dx||dy).map(dy=>({x:x+dx,y:y+dy,blocking:true})));
  const f=fixture({team:'enemy',rounds:19,rules:{victory:'survive',surviveRounds:20},walls:ring(6,6)});
  f.app.resolveTurn();
  const r=replayMatch(f.export());
  assert.equal(r.status,'verified',JSON.stringify(r));
  assert.deepEqual(r.result,{winner:'player',reason:'survived'});
  const both=fixture({walls:[...ring(1,1),...ring(6,6)]});
  both.app.resolveTurn();
  assert.deepEqual(replayMatch(both.export()).result,{winner:null,reason:'no-legal-actions'});
});
test('three real deployment waves, placements, reserve and combat start replay exactly',()=>{
  const level=getLevel('tutorial-01');
  const state=new GameState(level,{seed:9});
  const matchLog=new MatchLog(storage());
  matchLog.begin(level,state);
  const app=Object.assign(Object.create(GameApp.prototype),{state,level,matchLog,
    renderer:{queueDeployment(){},queueMovement(){},queueImpact(){}},tutorial:{notify(){}},
    render(){},cancelAiTurn(){},scheduleAiTurn(){},saveSession(){},showTurnPassed(){}});
  app.deployEnemy();
  for(let round=1;round<=3;round++){
    const unit=state.deploymentRoster('player').find(u=>u.inReserve&&state.canAffordDeploymentUnit(u));
    assert.ok(unit);
    const cells=[];
    for(let y=0;y<8;y++)for(let x=0;x<8;x++)if(state.canDeployAt(unit,x,y))cells.push({x,y});
    assert.ok(cells.length);
    state.setSelected(unit.id);
    app.deploymentCellClick(null,cells[0].x,cells[0].y);
    if(round===1){
      assert.ok(state.reserveDeploymentUnit(unit));
      app.recordReplay({kind:'deployment.reserve',unitId:unit.id});
      state.setSelected(unit.id);
      app.deploymentCellClick(null,cells[0].x,cells[0].y);
    }
    app.startDeployedGame();
  }
  assert.equal(state.phase,'play');
  const match=JSON.parse(matchLog.exportJson()).matches[0],result=replayMatch(match);
  assert.equal(result.status,'verified',JSON.stringify(result));
  assert.equal(result.lastHash,stateHash(state));
  assert.equal(match.events.filter(e=>e.details?.command?.kind==='deployment.enemy-wave').length,3);
});
test('tampering reports exact first divergent action or state',()=>{
  const f=fixture();
  f.app.resolveTurn();
  move(f,legalActionsFor(f.state,f.level)[0]);
  const match=f.export(), step=match.events.find(e=>e.details?.command?.kind==='combat.action');
  step.details.afterHash='0000000000000000';
  const r=replayMatch(match);
  assert.equal(r.status,'diverged');
  assert.equal(r.reason,'after-hash');
  assert.equal(r.step,2);
  assert.equal(r.seq,step.seq);
  const illegal=f.export();
  illegal.events.find(e=>e.details?.command?.kind==='combat.action').details.command.action.x=99;
  assert.equal(replayMatch(illegal).reason,'illegal-command');
  const initial=f.export();initial.replay.initial.units[0].x++;
  assert.equal(replayMatch(initial).reason,'initial-hash');
  const config=f.export();config.replay.config.level.rules.victory='survive';
  assert.equal(replayMatch(config).reason,'config-hash');
});
test('old, truncated, resumed, missing and incompatible traces never claim complete verification',()=>{
  assert.equal(replayMatch({events:[]}).reason,'legacy-log-without-replay');
  const f=fixture({reason:'resumed'});
  f.app.resolveTurn();
  assert.equal(replayMatch(f.export()).reason,'resumed-segment');
  const trunc=f.export();trunc.droppedEvents=1;
  assert.equal(replayMatch(trunc).reason,'truncated-log');
  const missing=f.export();missing.events.pop();
  assert.equal(replayMatch(missing).reason,'missing-replay-steps');
  const incompatible=f.export();incompatible.replay.engine='older';
  assert.equal(replayMatch(incompatible).status,'unsupported');
});
test('headless recording uses the same API and unfinished lifecycle is partial',()=>{
  const f=fixture(), action=legalActionsFor(f.state,f.level)[0];
  assert.ok(applyCombatAction(f.state,f.level,action));
  f.matchLog.recordReplay({kind:'combat.action',action},f.state);
  assert.equal(replayMatch(f.export()).reason,'unfinished-action');
  completeTurnLifecycle(f.state,f.level);
  f.matchLog.recordReplay({kind:'combat.lifecycle'},f.state);
  assert.equal(replayMatch(f.export()).status,'verified');
});
