import test from 'node:test';
import assert from 'node:assert/strict';
import { GameState } from '../src/core/GameState.js';
import { applyCombatAction } from '../src/core/TurnEngine.js';
import { simulateCombatAction } from '../src/ai/AIController.js';
import { stateHash } from '../src/core/Replay.js';

const piece=(id,team,x,y,type='rook',extra={})=>({id,team,x,y,pieceType:type,
  moveProfile:type==='rook'?'orthogonal':type==='king'?'king':'knight',evolutionProfile:type==='king'?'royal':type,
  facing:team==='player'?'north':'south',...extra});
function fixture(team,shield=false){
  const rival=team==='enemy'?'player':'enemy';
  const level={id:'stacked-rescue',board:{size:8},rules:{victory:'elimination'},
    units:[piece('actor',team,2,2),piece('first',team,2,2,'rook'),piece('second',team,2,2,'knight'),
      piece('other-prisoner',rival,2,2,'knight'),piece('target',rival,2,4,'rook',{evolutionStage:shield?'evolved':'base'}),
      piece('other',rival,7,7,'king')],boardElements:[]};
  const state=new GameState(level);
  state.currentTurn=team;
  const unit=id=>state.units.find(u=>u.id===id);
  for(const id of ['first','second','other-prisoner']){
    const u=unit(id);
    u.captured=true;u.capturedBy=u.team===team?rival:team;
  }
  return {state,level,unit};
}
function activeAt(state,x,y){return state.units.filter(u=>!u.captured&&!u.destroyed&&!u.inReserve&&u.x===x&&u.y===y);}
for(const team of ['player','enemy']){
  test(team+' stacked rescues release one at a time in stable roster order',()=>{
    const {state,level,unit}=fixture(team);
    const action={kind:'move',unitId:'actor',x:3,y:2};
    const simulated=simulateCombatAction(state,level,action);
    assert.ok(applyCombatAction(state,level,action));
    assert.equal(stateHash(state),stateHash(simulated));
    assert.deepEqual(activeAt(state,2,2).map(u=>u.id),['first']);
    assert.equal(unit('second').captured,true);
    assert.equal(unit('other-prisoner').captured,true);
    assert.ok(applyCombatAction(state,level,{kind:'move',unitId:'first',x:2,y:3}));
    assert.deepEqual(activeAt(state,2,2).map(u=>u.id),['second']);
    assert.equal(unit('second').capturedBy,null);
    assert.equal(unit('other-prisoner').captured,true);
  });
  test(team+' shield push uses the same single-release rule',()=>{
    const {state,level,unit}=fixture(team,true);
    const action={kind:'capture',unitId:'actor',targetId:'target',x:2,y:4};
    const simulated=simulateCombatAction(state,level,action);
    const result=applyCombatAction(state,level,action);
    assert.ok(result?.rejected);
    assert.equal(stateHash(state),stateHash(simulated));
    assert.deepEqual(activeAt(state,2,2).map(u=>u.id),['first']);
    assert.equal(unit('second').captured,true);
    assert.equal(unit('actor').y,5);
    assert.equal(unit('target').evolutionState.shieldCharges,0);
  });
}
