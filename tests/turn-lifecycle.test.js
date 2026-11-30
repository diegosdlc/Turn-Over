import test from 'node:test';
import assert from 'node:assert/strict';
import { GameState } from '../src/core/GameState.js';
import { GameApp } from '../src/main.js';
import { applyCombatAction, completeTurnLifecycle, resolveTurnLifecycle } from '../src/core/TurnEngine.js';
import { simulateTurn, AIController } from '../src/ai/AIController.js';
import { legalActionsFor } from '../src/core/rules.js';

const piece = (id, team, x, y, extra = {}) => ({id,team,x,y,pieceType:'king',
  moveProfile:'king',evolutionProfile:'royal',facing:team==='player'?'north':'south',...extra});
const ring=(x,y)=>[-1,0,1].flatMap(dx=>[-1,0,1].filter(dy=>dx||dy).map(dy=>[x+dx,y+dy]));
function make({units=[piece('p','player',1,1),piece('e','enemy',6,6)],team='player',
  walls=[],rules={},actions=0,rounds=0,warning=null,seed=123}={}) {
  const level={id:'qa004',board:{size:8},rules:{victory:'elimination',...rules},units,
    boardElements:walls.map(([x,y])=>({x,y,blocking:true})),ai:{}};
  const state=new GameState(level);
  Object.assign(state,{currentTurn:team,combatActionsCompleted:actions,roundsElapsed:rounds,
    pendingClosure:warning,encroachmentSeed:seed});
  return state;
}
const find=(s,id,x,y,kind='move')=>legalActionsFor(s,s.level)
  .find(a=>a.unitId===id&&a.x===x&&a.y===y&&a.kind===kind);
function snap(s) {
  return structuredClone({units:s.units,teamEvolution:s.teamEvolution,boardElements:s.boardElements,
    combatActionsCompleted:s.combatActionsCompleted,roundsElapsed:s.roundsElapsed,currentTurn:s.currentTurn,
    pendingClosure:s.pendingClosure,encroachmentSeed:s.encroachmentSeed,finished:s.finished,turnResult:s.turnResult});
}
function parity(state, action) {
  assert.ok(action);
  const before=snap(state);
  const sim=simulateTurn(state,state.level,action);
  assert.ok(sim);
  assert.deepEqual(snap(state),before);
  const events=[];
  const ui=Object.assign(Object.create(GameApp.prototype),{
    state,level:state.level,renderer:{queueMovement(){},queueImpact(){}},tutorial:{notify(){}},
    cancelAiTurn(){},render(){},scheduleAiTurn(){events.push('schedule');},
    saveSession(){events.push({saved:snap(state)});},showTurnPassed(team){events.push({skip:team});},
    finish(winner,reason,resolved){assert.equal(resolved,true);events.push({ended:{winner,reason}});},
    finishDraw(resolved){assert.equal(resolved,true);events.push({ended:{winner:null,reason:'no-legal-actions'}});},
    finishEncroachmentLoss(resolved){assert.equal(resolved,true);events.push({ended:{winner:'enemy',reason:'encroachment'}});},
    logEvent(type,details){events.push({type,details});}
  });
  assert.equal(ui.applyAndPresentCombatAction(action),true);
  assert.deepEqual(snap(state),snap(sim),'live and search must resolve identical logical state');
  assert.equal(state.combatActionsCompleted,before.combatActionsCompleted+1);
  if(state.finished){
    assert.deepEqual(events.find(e=>e.ended)?.ended,state.turnResult);
    assert.equal(events.includes('schedule'),false);
    assert.equal(applyCombatAction(state,state.level,action),null);
  }
  return events;
}
test('ordinary mission victory precedes a due closure even when the winner enters the warning',()=>{
  const s=make({units:[piece('p','player',1,1),piece('e','enemy',2,1)],actions:9,
    rules:{encroachmentStartAction:10},warning:{x:2,y:1,forAction:10}});
  parity(s,find(s,'p',2,1,'destroy'));
  assert.deepEqual(s.turnResult,{winner:'player',reason:'elimination'});
  assert.equal(s.boardElements.length,0);
  assert.equal(s.currentTurn,'player');
  assert.equal(s.encroachmentSeed,123);
});
test('warned tile destroys the mission king and terminal result precedes a turn change',()=>{
  const s=make({units:[piece('p','player',1,1,{missionKing:true}),piece('e','enemy',6,6)],
    actions:9,rules:{victory:'escort-king',targetRow:0,encroachmentStartAction:10},
    warning:{x:2,y:1,forAction:10}});
  const events=parity(s,find(s,'p',2,1));
  assert.deepEqual(s.turnResult,{winner:'enemy',reason:'king-captured'});
  assert.equal(s.currentTurn,'player');
  assert.equal(s.units.find(u=>u.id==='p').destroyed,true);
  assert.equal(events.filter(e=>e.type==='arena.closure').length,1);
});
test('escort goal and capture objective use their actual asymmetric terminal rules',()=>{
  const escort=make({units:[piece('p','player',1,1,{missionKing:true}),piece('e','enemy',6,6)],
    rules:{victory:'escort-king',targetRow:0}});
  parity(escort,find(escort,'p',1,0));
  assert.deepEqual(escort.turnResult,{winner:'player',reason:'king-escaped'});
  const capture=make({units:[piece('p','player',1,1),piece('e','enemy',2,1)],
    rules:{victory:'capture-king'}});
  parity(capture,find(capture,'p',2,1,'capture'));
  assert.deepEqual(capture.turnResult,{winner:'player',reason:'king-captured'});
  const attacker=make({team:'enemy',units:[piece('p','player',1,1),piece('e','enemy',2,1),
    piece('other','player',6,6)],rules:{victory:'capture-king'}});
  parity(attacker,find(attacker,'e',1,1,'destroy'));
  assert.equal(attacker.finished,false);
});
test('survival deadline on an enemy action precedes closure; eliminating the last player still wins',()=>{
  for (const destroy of [false,true]) {
    const s=make({team:'enemy',units:[piece('p','player',1,1),piece('e','enemy',2,1)],
      actions:9,rounds:19,rules:{victory:'survive',surviveRounds:20,encroachmentStartAction:10},
      warning:{x:2,y:2,forAction:10}});
    parity(s,find(s,'e',destroy?1:2,destroy?1:2,destroy?'destroy':'move'));
    assert.equal(s.roundsElapsed,20);
    assert.deepEqual(s.turnResult,destroy?{winner:'enemy',reason:'elimination'}:{winner:'player',reason:'survived'});
    assert.equal(s.boardElements.length,0);
  }
});
test('a skipped enemy survival turn reaches the deadline without another action or closure',()=>{
  const s=make({walls:ring(6,6),actions:8,rounds:19,
    rules:{victory:'survive',surviveRounds:20,encroachmentStartAction:10}});
  parity(s,find(s,'p',2,1));
  assert.deepEqual(s.turnResult,{winner:'player',reason:'survived'});
  assert.equal(s.roundsElapsed,20);
  assert.equal(s.combatActionsCompleted,9);
  assert.equal(s.encroachmentSeed,123);
});
test('player and enemy skips return control to the mobile band without advancing extra actions',()=>{
  for(const team of ['player','enemy']){
    const s=make({team,walls:team==='player'?ring(6,6):ring(1,1)});
    const events=parity(s,team==='player'?find(s,'p',2,1):find(s,'e',5,6));
    assert.equal(s.currentTurn,team);
    assert.equal(s.finished,false);
    const skipped=team==='player'?'enemy':'player';
    assert.deepEqual(events.find(e=>e.skip),{skip:skipped});
    assert.equal(events.find(e=>e.saved).saved.currentTurn,team);
  }
});
test('initial immobility and double immobility use the shared resolver',()=>{
  const s=make({team:'enemy',walls:ring(6,6),rounds:5,rules:{victory:'survive',surviveRounds:20}});
  const outcome=resolveTurnLifecycle(s,s.level);
  assert.equal(outcome.skippedTeam,'enemy');
  assert.equal(s.roundsElapsed,6);
  assert.equal(s.currentTurn,'player');
  const both=make({walls:[...ring(1,1),...ring(6,6)]});
  assert.deepEqual(resolveTurnLifecycle(both,both.level).result,{winner:null,reason:'no-legal-actions'});
  assert.equal(both.finished,true);
  assert.equal(both.combatActionsCompleted,0);
  assert.equal(resolveTurnLifecycle(both,both.level).status,'inactive');
});
test('a move can immobilize both bands and minimax scores the resulting draw as zero',()=>{
  // The only move for the player pawn is forward. From its new cell it is
  // blocked by the enemy pawn directly ahead, which is also blocked.
  const s=make({units:[piece('p','player',0,3,{pieceType:'pawn',moveProfile:'pawn',evolutionProfile:'pawn'}),
    piece('e','enemy',0,1,{pieceType:'pawn',moveProfile:'pawn',evolutionProfile:'pawn'})]});
  const action=find(s,'p',0,2);
  assert.equal(legalActionsFor(s,s.level).length,1);
  const ai=new AIController({team:'player',depth:3,searchBudgetMs:100000,randomness:0});
  assert.deepEqual(ai.chooseAction(s,s.level,{now:()=>0,random:()=>0}),action);
  assert.equal(ai.lastSearch.bestScore,0);
  parity(s,action);
  assert.deepEqual(s.turnResult,{winner:null,reason:'no-legal-actions'});
});
test('multiple consecutive search plies project exactly the same warnings, walls and seeds as live turns',()=>{
  const s=make({actions:8,rules:{encroachmentStartAction:10}});
  let simulated=s;
  // Independently apply the engine in live state and follow the AI branch.
  for(let n=0;n<4;n++){
    const action=legalActionsFor(s,s.level)[0];
    assert.ok(action);
    simulated=simulateTurn(simulated,s.level,action);
    assert.ok(applyCombatAction(s,s.level,action));
    completeTurnLifecycle(s,s.level);
    assert.deepEqual(snap(s),snap(simulated));
    assert.equal(s.finished,false);
    if(n===0) assert.equal(s.pendingClosure.forAction,10);
    else assert.equal(s.boardElements.length,n);
  }
  assert.notEqual(s.encroachmentSeed,123);
});
test('arena with no valid closure candidate awards enemy victory, not a draw',()=>{
  // Two adjacent occupied cells remain connected; capture options make
  // both bands mobile, but there is no initially empty cell to announce.
  const walls=[];
  for(let x=0;x<8;x++)for(let y=0;y<8;y++)if(!((x===1&&y===1)||(x===2&&y===1)))walls.push([x,y]);
  const s=make({units:[piece('p','player',1,1),piece('e','enemy',2,1)],walls,actions:9,
    rules:{encroachmentStartAction:10}});
  const events=[];
  const out=completeTurnLifecycle(s,s.level,(type,details)=>events.push({type,details}));
  assert.deepEqual(out.result,{winner:'enemy',reason:'encroachment'});
  assert.equal(events[0].details.status,'trapped');
  assert.equal(s.finished,true);
});
