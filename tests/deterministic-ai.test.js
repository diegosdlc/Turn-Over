import test from 'node:test';
import assert from 'node:assert/strict';
import { GameState } from '../src/core/GameState.js';
import { AIController, randomnessMargin } from '../src/ai/AIController.js';
import { aiRequestFor, chooseAiAction } from '../src/ai/AIWorker.js';
import { applyCombatAction, completeTurnLifecycle } from '../src/core/TurnEngine.js';
import { legalActionsFor } from '../src/core/rules.js';
import { GameSessionStore, restoreSessionState } from '../src/systems/GameSessionStore.js';
import { MatchLog } from '../src/systems/MatchLog.js';
import { hashSeed, seedStreams, createSeededRandom, decisionSeed, aiDecisionSeed } from '../src/core/SeededRandom.js';

const king = (id, team, x, y) => ({id,team,x,y,pieceType:'king',moveProfile:'king',
  evolutionProfile:'royal',facing:team==='player'?'north':'south'});
function fixture(seed=123, config={}) {
  const level={id:'qa005',board:{size:8},rules:{victory:'elimination',encroachmentStartAction:10},
    units:[king('p','player',1,1),king('e','enemy',6,6)],boardElements:[],
    teams:{player:'green',enemy:'red'},ai:{team:'enemy',depth:3,searchBudgetNodes:25,randomness:0.1,...config}};
  return {level,state:new GameState(level,{seed})};
}
function logicalStats({elapsedMs,...stats}) { return stats; }
function logicalState(s) {
  return structuredClone({units:s.units,currentTurn:s.currentTurn,finished:s.finished,turnResult:s.turnResult,
    combatActionsCompleted:s.combatActionsCompleted,roundsElapsed:s.roundsElapsed,
    matchSeed:s.matchSeed,encroachmentSeed:s.encroachmentSeed,pendingClosure:s.pendingClosure,
    boardElements:s.boardElements,teamEvolution:s.teamEvolution});
}

test('seeded streams are reproducible and independent, including zero',()=>{
  const a=createSeededRandom(0),b=createSeededRandom(0);
  assert.deepEqual(Array.from({length:5},a),Array.from({length:5},b));
  const streams=seedStreams(123);
  assert.equal(new Set(Object.values(streams)).size,4);
  const {state}=fixture(123);
  const before=aiDecisionSeed(state);
  const bot=createSeededRandom(decisionSeed(state,'bot',0));
  const deploy=createSeededRandom(decisionSeed(state,'deployment',1));
  for(let n=0;n<100;n++){bot();deploy();}
  assert.equal(aiDecisionSeed(state),before);
  assert.equal(state.encroachmentSeed,123);
  assert.notEqual(aiDecisionSeed(fixture(124).state),before);
  assert.throws(()=>fixture(-1),RangeError);
});

test('default seed preserves original arena behavior and reset restores original seed',()=>{
  const {level}=fixture();
  const state=new GameState(level);
  assert.equal(state.encroachmentSeed,hashSeed(level.id));
  const custom=new GameState(level,{seed:0});
  custom.encroachmentSeed=999;
  custom.reset();
  assert.equal(custom.matchSeed,0);
  assert.equal(custom.encroachmentSeed,0);
});

test('node budget is independent of clock speed; search does not mutate live state',()=>{
  const {level,state}=fixture();
  state.currentTurn='enemy';
  const before=logicalState(state);
  const fast=new AIController(level.ai),slow=new AIController(level.ai);
  let fastTick=0,slowTick=0;
  const a=fast.chooseAction(state,level,{now:()=>fastTick++});
  const b=slow.chooseAction(state,level,{now:()=>slowTick+=1000000});
  assert.deepEqual(a,b);
  assert.deepEqual(logicalStats(fast.lastSearch),logicalStats(slow.lastSearch));
  assert.equal(fast.lastSearch.mode,'nodes');
  assert.equal(fast.lastSearch.nodes,25);
  assert.equal(fast.lastSearch.nodeLimitReached,true);
  assert.equal(fast.lastSearch.timedOut,false);
  assert.ok(fast.lastSearch.completedDepth>=1);
  assert.deepEqual(logicalState(state),before);
});

test('budget of one node gives a legal choice without exceeding cap',()=>{
  const {level,state}=fixture(12,{searchBudgetNodes:1});
  state.currentTurn='enemy';
  const ai=new AIController(level.ai);
  const action=ai.chooseAction(state,level,{now:()=>0});
  assert.equal(ai.lastSearch.nodes,1);
  assert.equal(ai.lastSearch.completedDepth,0);
  assert.ok(legalActionsFor(state,level).some(a=>JSON.stringify(a)===JSON.stringify(action)));
  for(const invalid of [0,-1,1.5,Infinity]) assert.throws(()=>new AIController({searchBudgetNodes:invalid}),RangeError);
});

test('zero randomness removes the eight-point margin and never samples RNG',()=>{
  assert.equal(randomnessMargin(100,0),0);
  assert.equal(randomnessMargin(-100,0),0);
  assert.equal(randomnessMargin(100,0.1),18);
  const {level,state}=fixture(123,{randomness:0,depth:1,searchBudgetNodes:100});
  state.currentTurn='enemy';
  const ai=new AIController(level.ai);
  const action=ai.chooseAction(state,level,{random:()=>{assert.fail('zero randomness sampled RNG');}});
  assert.deepEqual(ai.chooseAction(state,level,{random:()=>0.999}),action);
});

test('worker and direct search agree on node-limited decision, stats and progress',()=>{
  const {level,state}=fixture();
  state.currentTurn='enemy';
  const ai=new AIController(level.ai);
  const progress=[],workerProgress=[];
  const direct=ai.chooseAction(state,level,{onProgress:p=>progress.push(p)});
  let stats;
  const result=chooseAiAction(structuredClone(aiRequestFor(state,level)),s=>stats=s,p=>workerProgress.push(p));
  assert.deepEqual(result,direct);
  assert.deepEqual(workerProgress,progress);
  assert.deepEqual(logicalStats(stats),{...logicalStats(ai.lastSearch),requestedDepth:ai.depth});
});

test('same seed and node cap replay a multi-turn history, even through arena closure',()=>{
  function run(now) {
    const {level,state}=fixture(2468,{depth:2,searchBudgetNodes:20});
    const history=[];
    for(let n=0;n<14&&!state.finished;n++){
      const legal=legalActionsFor(state,level);
      assert.ok(legal.length);
      const ai=new AIController({...level.ai,team:state.currentTurn});
      const action=ai.chooseAction(state,level,{now});
      assert.ok(applyCombatAction(state,level,action));
      completeTurnLifecycle(state,level);
      history.push({action,stats:logicalStats(ai.lastSearch),state:logicalState(state)});
    }
    return history;
  }
  let fast=0,slow=0;
  const first=run(()=>fast++);
  const second=run(()=>slow+=1000000);
  assert.deepEqual(first,second);
  assert.ok(first.some(t=>t.state.boardElements.some(o=>o.type==='encroachment')));
});

test('save/restore retains master seed and arena cursor; older saves use level seed',t=>{
  const {level,state}=fixture(1234);
  state.currentTurn='enemy';
  state.encroachmentSeed=4321;
  state.combatActionsCompleted=8;
  const data=new Map();
  const storage={getItem:k=>data.get(k)??null,setItem:(k,v)=>data.set(k,v)};
  const previous=Object.getOwnPropertyDescriptor(globalThis,'localStorage');
  Object.defineProperty(globalThis,'localStorage',{configurable:true,value:storage});
  t.after(()=>previous?Object.defineProperty(globalThis,'localStorage',previous):delete globalThis.localStorage);
  const store=new GameSessionStore('session',7,['green']);
  store.save(level,state);
  const saved=store.load().state;
  const restored=new GameState(level);
  restoreSessionState(restored,saved);
  assert.equal(restored.matchSeed,1234);
  assert.equal(restored.encroachmentSeed,4321);
  assert.equal(aiDecisionSeed(restored),aiDecisionSeed(state));
  const ai=new AIController(level.ai);
  assert.deepEqual(ai.chooseAction(restored,level),ai.chooseAction(state,level));
  const legacy=new GameState(level);
  delete saved.matchSeed;
  restoreSessionState(legacy,saved);
  assert.equal(legacy.matchSeed,hashSeed(level.id));
  assert.equal(legacy.encroachmentSeed,4321);
  const log=new MatchLog(storage);
  log.begin(level,state);
  const match=JSON.parse(log.exportJson()).matches[0];
  assert.equal(match.randomVersion,1);
  assert.equal(match.matchSeed,1234);
  assert.equal(match.events[0].state.matchSeed,1234);
});
