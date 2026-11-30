import test from 'node:test';
import assert from 'node:assert/strict';
import { GameApp } from '../src/main.js';
import { GameState } from '../src/core/GameState.js';
import { AIController } from '../src/ai/AIController.js';
import { legalActionsFor } from '../src/core/rules.js';

const king = (id, team, x, y, extra = {}) => ({ id, team, x, y, pieceType:'king',
  moveProfile:'king', facing:team === 'enemy' ? 'south' : 'north', evolutionProfile:'royal', ...extra });
function fixture(t, { walls = [], units = [king('e','enemy',2,2), king('p','player',6,6)],
  victory = 'elimination' } = {}) {
  const timers = new Map();
  let nextTimer = 0;
  const workers = [];
  class FakeWorker {
    constructor() { workers.push(this); }
    postMessage(request) { this.request = request; }
    terminate() { this.terminated = true; }
  }
  const fakeWindow = {
    setTimeout(fn) { timers.set(++nextTimer,fn); return nextTimer; },
    clearTimeout(id) { timers.delete(id); }
  };
  for (const [name,value] of Object.entries({window:fakeWindow,Worker:FakeWorker})) {
    const previous = Object.getOwnPropertyDescriptor(globalThis,name);
    Object.defineProperty(globalThis,name,{configurable:true,writable:true,value});
    t.after(() => previous ? Object.defineProperty(globalThis,name,previous) : delete globalThis[name]);
  }
  const level = { id:'qa002', board:{size:8}, rules:{victory,surviveRounds:20},
    units, boardElements:walls.map(([x,y])=>({x,y,blocking:true})), ai:{} };
  const state = new GameState(level);
  state.currentTurn = 'enemy';
  const events = [];
  let schedules = 0;
  const app = Object.assign(Object.create(GameApp.prototype), {
    state, level, ai:new AIController({depth:1}), gameShell:{hidden:false},
    aiWorker:null, aiRequest:null, aiTimer:null,
    renderer:{queueMovement(){},queueImpact(){}}, tutorial:{notify(){}},
    render(){}, renderTurnIndicator(){}, saveSession(){},
    scheduleAiTurn(){ if (this.ai.isTurn(state)) schedules++; },
    showTurnPassed(team){ events.push({type:'test.skipped',details:{team}}); },
    finishDraw(){ state.finished=true; events.push({type:'test.draw'}); },
    finish(winner,reason){ state.finished=true; events.push({type:'test.end',details:{winner,reason}}); },
    logEvent(type,details){ events.push({type,details}); }
  });
  return {app,state,level,timers,workers,events,schedules:()=>schedules,
    legal:()=>legalActionsFor(state,level), count:type=>events.filter(e=>e.type===type).length};
}
function assertRecovered(f, legal, source) {
  assert.equal(f.state.combatActionsCompleted,1);
  assert.equal(f.state.currentTurn,'player');
  assert.equal(f.state.roundsElapsed,1);
  assert.equal(f.count('ai.fallback'),1);
  const event = f.events.find(e=>e.type==='ai.fallback');
  assert.ok(legal.some(a=>JSON.stringify(a)===JSON.stringify(event.details.action)));
  if (source) assert.equal(event.details.source,source);
  assert.equal(f.schedules(),0);
  assert.equal(f.timers.size,0);
}

for (const [label,action] of [
  ['null',null], ['undefined',undefined], ['unknown unit',{unitId:'missing',kind:'move',x:3,y:2}],
  ['wrong team',{unitId:'p',kind:'move',x:5,y:5}],
  ['out of board',{unitId:'e',kind:'move',x:100,y:100}],
  ['blocked cell',{unitId:'e',kind:'move',x:3,y:2}],
  ['wrong movement',{unitId:'e',kind:'move',x:5,y:5}],
  ['wrong kind',{unitId:'e',kind:'unknown',x:3,y:3,targetId:'p'}],
  ['wrong target',{unitId:'e',kind:'destroy',x:6,y:6,targetId:'p'}],
  ['invalid swap',{unitId:'e',kind:'royal-swap',x:6,y:6,targetId:'p'}],
  ['missing fields',{}], ['array',[]]
]) {
  test('invalid AI result recovers without mutating an illegal action: '+label,t=>{
    const f=fixture(t,{walls:[[3,2]]});
    const legal=f.legal();
    f.app.playAiTurn(action);
    assertRecovered(f,legal,'emergency');
    assert.equal(f.state.units.find(u=>u.id==='p').destroyed,false);
    assert.equal(f.state.units.find(u=>u.id==='p').captured,false);
    assert.equal(f.count(action==null?'ai.no-action':'ai.invalid-action'),1);
  });
}

test('invalid final result uses legal progress and ignores extra worker fields',t=>{
  const f=fixture(t);
  const legal=f.legal(), progress=legal[0];
  f.app.requestAiAction(0);
  const worker=f.workers[0];
  worker.onmessage({data:{progress:{action:{...progress,fromX:99,fromY:99},completedDepth:1}}});
  worker.onmessage({data:{action:null}});
  assertRecovered(f,legal,'progress');
  const moved=f.state.units.find(u=>u.id===progress.unitId);
  assert.deepEqual([moved.x,moved.y],[progress.x,progress.y]);
  assert.deepEqual(f.events.find(e=>e.type==='ai.fallback').details.action,progress);
});

for (const [label,deliver] of [
  ['worker error',worker=>worker.onmessage({data:{error:'search failed'}})],
  ['malformed message',worker=>worker.onmessage({data:null})],
  ['transport error',worker=>worker.onmessageerror({message:'bad clone'})],
  ['watchdog',(worker,f)=>f.timers.get(f.app.aiRequest.watchdog)()]
]) {
  test(label+' with invalid progress uses one legal fallback',t=>{
    const f=fixture(t);
    const legal=f.legal();
    f.app.requestAiAction(0);
    const worker=f.workers[0];
    worker.onmessage({data:{progress:{action:{unitId:'e',kind:'move',x:99,y:99},completedDepth:1}}});
    deliver(worker,f);
    assertRecovered(f,legal,'emergency');
    assert.equal(f.count('ai.failure'),1);
    assert.equal(worker.terminated,true);
    assert.equal(f.app.aiRequest,null);
    assert.equal(f.workers.length,1);
  });
}

test('worker failure preserves valid progress',t=>{
  const f=fixture(t), legal=f.legal();
  f.app.requestAiAction(0);
  const worker=f.workers[0];
  worker.onmessage({data:{progress:{action:legal[0],completedDepth:1}}});
  worker.onerror({message:'failed'});
  assertRecovered(f,legal,'progress');
});

test('if emergency ranking fails, first legal action is still applied',t=>{
  const f=fixture(t), legal=f.legal();
  // Force the emergency ranking to throw, not the shared legal generator.
  f.app.ai.tactics=null;
  f.app.playAiTurn(null);
  assertRecovered(f,legal,'first-legal');
  assert.equal(f.count('diagnostic.warning'),1);
});

test('final result is revalidated after the animation delay',t=>{
  const f=fixture(t);
  const action=f.legal()[0];
  f.app.requestAiAction(100000);
  f.workers[0].onmessage({data:{action}});
  assert.equal(f.state.combatActionsCompleted,0);
  f.state.boardElements.push({x:action.x,y:action.y,blocking:true});
  const legal=f.legal();
  assert.ok(!legal.some(a=>a.x===action.x&&a.y===action.y));
  const [id,apply]=[...f.timers][0];
  f.timers.delete(id);
  apply();
  assertRecovered(f,legal,'emergency');
});

test('cancelled delayed result cannot clear the next request timer or execute a move',t=>{
  const f=fixture(t);
  f.app.requestAiAction(100000);
  const staleWorker=f.workers[0], staleHandler=staleWorker.onmessage;
  staleHandler({data:{action:f.legal()[0]}});
  const staleApply=[...f.timers.values()][0];
  f.app.cancelAiTurn();
  f.app.requestAiAction(100000);
  f.workers[1].onmessage({data:{action:f.legal()[0]}});
  const nextTimer=f.app.aiTimer;
  staleApply();
  staleHandler({data:{action:f.legal()[0]}});
  assert.equal(f.app.aiTimer,nextTimer);
  assert.equal(f.state.combatActionsCompleted,0);
  assert.equal(staleWorker.terminated,true);
  f.app.cancelAiTurn();
});

test('completed worker is not reused for the next turn',t=>{
  const f=fixture(t);
  f.app.requestAiAction(0);
  const first=f.workers[0], stale=first.onmessage;
  first.onmessage({data:{action:f.legal()[0]}});
  f.state.currentTurn='enemy';
  f.app.requestAiAction(0);
  assert.equal(first.terminated,true);
  assert.notEqual(f.workers[1],first);
  stale({data:{action:f.legal()[0]}});
  assert.equal(f.state.combatActionsCompleted,1);
  f.workers[1].onmessage({data:{action:f.legal()[0]}});
  assert.equal(f.state.combatActionsCompleted,2);
});

function ring(x,y) {
  return [-1,0,1].flatMap(dx=>[-1,0,1].filter(dy=>dx||dy).map(dy=>[x+dx,y+dy]));
}
test('genuine enemy immobility skips without consuming a combat action or retrying',t=>{
  const f=fixture(t,{walls:ring(2,2),victory:'survive'});
  assert.equal(f.legal().length,0);
  f.app.playAiTurn(null);
  assert.equal(f.state.currentTurn,'player');
  assert.equal(f.state.combatActionsCompleted,0);
  assert.equal(f.state.roundsElapsed,1);
  assert.equal(f.count('ai.fallback'),0);
  assert.equal(f.count('turn.skipped'),1);
  assert.equal(f.schedules(),0);
});
test('both immobile bands resolve a draw without a search loop',t=>{
  const f=fixture(t,{walls:[...ring(2,2),...ring(6,6)]});
  f.app.playAiTurn(null);
  assert.equal(f.state.finished,true);
  assert.equal(f.count('test.draw'),1);
  assert.equal(f.state.combatActionsCompleted,0);
  assert.equal(f.schedules(),0);
});
for (const kind of ['capture','destroy']) {
  test('legal '+kind+' remains a canonical action',t=>{
    const f=fixture(t,{units:[king('e','enemy',2,2),king('p','player',6,6),
      {...king('target','player',3,2),pieceType:'pawn',moveProfile:'pawn',evolutionProfile:'pawn'}]});
    const action=f.legal().find(a=>a.kind===kind&&a.targetId==='target');
    assert.ok(action);
    f.app.playAiTurn(action);
    const target=f.state.units.find(u=>u.id==='target');
    assert.equal(target.captured,kind==='capture');
    assert.equal(target.destroyed,kind==='destroy');
    assert.equal(f.state.combatActionsCompleted,1);
    assert.equal(f.count('ai.fallback'),0);
  });
}
test('legal royal swap executes and consumes the charge once',t=>{
  const f=fixture(t,{units:[king('e','enemy',2,2,{evolutionStage:'evolved'}),king('p','player',6,6),
    king('q','enemy',4,4,{pieceType:'queen',moveProfile:'queen',evolutionStage:'evolved'})]});
  const action=f.legal().find(a=>a.kind==='royal-swap'&&a.unitId==='e');
  assert.ok(action);
  f.app.playAiTurn(action);
  assert.equal(f.state.teamEvolution.enemy.royalSwapCharges,0);
  assert.equal(f.state.units.find(u=>u.id==='e').x,4);
  assert.equal(f.state.combatActionsCompleted,1);
  assert.equal(f.count('ai.fallback'),0);
});
test('royal swap requires actual royal capabilities, not only an evolved flag',t=>{
  const f=fixture(t,{units:[king('e','enemy',2,2,{evolutionStage:'evolved'}),king('p','player',6,6),
    king('q','enemy',4,4,{pieceType:'queen',moveProfile:'queen',evolutionProfile:'pawn',evolutionStage:'evolved'})]});
  assert.ok(!f.legal().some(a=>a.kind==='royal-swap'));
});
