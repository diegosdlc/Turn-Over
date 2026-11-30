import test from 'node:test';
import assert from 'node:assert/strict';
import { MatchLog, MATCH_LOG_KEY, matchSnapshot } from '../src/systems/MatchLog.js';

function memoryStorage() {
  const values = new Map();
  return { getItem:key=>values.get(key) ?? null, setItem:(key,value)=>values.set(key,value) };
}
const level={id:'tutorial-01',teams:{player:'green',enemy:'red'},rules:{victory:'elimination'},board:{size:8}};
function position() {
  return {phase:'play',currentTurn:'player',units:[{id:'p',team:'player',pieceType:'king',x:0,y:0}],
    boardElements:[{id:'wall',x:1,y:0,blocking:true}],combatActionsCompleted:9,
    pendingClosure:{x:1,y:1,forAction:10},encroachmentSeed:123};
}
const now=()=> '2026-11-30T00:00:00.000Z';

test('events capture immutable board snapshots and ordered action details',()=>{
  const log=new MatchLog(memoryStorage(),{now});
  const state=position();
  log.begin(level,state,{mode:'lab'});
  state.units[0].x=2;
  const action={kind:'move',unitId:'p',from:{x:0,y:0},to:{x:2,y:0}};
  log.record('combat.action',action,state);
  action.to.x=7;
  state.units[0].x=4;
  const {matches}=JSON.parse(log.exportJson());
  assert.equal(matches[0].mode,'lab');
  assert.equal(matches[0].events[0].state.units[0].x,0);
  assert.equal(matches[0].events[1].state.units[0].x,2);
  assert.equal(matches[0].events[1].details.to.x,2);
  assert.deepEqual(matches[0].events.map(e=>e.seq),[1,2]);
  assert.equal(matchSnapshot(state).pendingClosure.forAction,10);
});

test('automatic reset preserves ended encounter and history after reload',()=>{
  const storage=memoryStorage();
  const log=new MatchLog(storage,{now});
  const state=position();
  log.begin(level,state);
  log.record('arena.closure',{status:'trapped',mobility:{player:3,enemy:0}},state);
  log.record('match.ended',{winner:'enemy',reason:'encroachment'},state);
  log.record('match.reset',{reason:'encroachment'},state);
  log.begin(level,position(),{reason:'reset:encroachment'});
  const reloaded=new MatchLog(storage,{now});
  const {matches}=JSON.parse(reloaded.exportJson());
  assert.equal(matches.length,2);
  assert.equal(matches[0].events[2].details.reason,'encroachment');
  assert.equal(matches[0].events[3].type,'match.reset');
  assert.equal(matches[1].reason,'reset:encroachment');
  assert.ok(storage.getItem(MATCH_LOG_KEY));
  assert.equal(storage.getItem('campaign'),null);
});

test('bounded logs mark discarded events and keep monotonic sequence numbers',()=>{
  const log=new MatchLog(memoryStorage(),{now});
  log.begin(level,position());
  for(let i=0;i<320;i++) log.record('ai.request',{i});
  const match=JSON.parse(log.exportJson()).matches[0];
  assert.equal(match.events.length,300);
  assert.equal(match.droppedEvents,21);
  assert.equal(match.events[0].seq,22);
  assert.equal(match.events.at(-1).seq,321);
  for(let i=0;i<12;i++) log.begin(level,position());
  assert.equal(JSON.parse(log.exportJson()).matches.length,8);
});

test('corrupt or unavailable storage does not prevent logging or export',()=>{
  const storage={getItem:()=>'{',setItem:()=>{throw new Error('quota');}};
  const log=new MatchLog(storage,{now});
  log.begin(level,position());
  log.record('turn.skipped',{team:'enemy'});
  const data=JSON.parse(log.exportJson());
  assert.equal(data.storageAvailable,false);
  assert.equal(data.matches[0].events.at(-1).type,'turn.skipped');
});

test('size cap retains recent diagnostic events and marks truncated history',()=>{
  const storage=memoryStorage();
  const log=new MatchLog(storage,{now});
  log.begin(level,position());
  const message='x'.repeat(10000);
  for(let i=0;i<120;i++) log.record('runtime.error',{message,i});
  assert.ok(storage.getItem(MATCH_LOG_KEY).length<=1000000);
  const match=JSON.parse(log.exportJson()).matches[0];
  assert.ok(match.droppedEvents>0);
  assert.equal(match.events.at(-1).details.i,119);
});
