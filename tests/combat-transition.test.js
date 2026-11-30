import test from 'node:test';
import assert from 'node:assert/strict';
import { GameState } from '../src/core/GameState.js';
import { GameApp } from '../src/main.js';
import { applyCombatAction } from '../src/core/TurnEngine.js';
import { simulateCombatAction } from '../src/ai/AIController.js';
import { legalActionsFor } from '../src/core/rules.js';

const profiles = { king:'king', queen:'queen', rook:'orthogonal', pawn:'pawn' };
const piece = (id, team, type, x, y, extra = {}) => ({
  id, team, pieceType:type, moveProfile:profiles[type], x, y,
  facing:team === 'player' ? 'north' : 'south',
  evolutionProfile:['king','queen'].includes(type) ? 'royal' : type,
  ...extra
});
function fixture(units, team, walls = [], behavior = undefined) {
  const level = { id:'qa003', board:{size:8}, rules:{victory:'elimination'},
    units, boardElements:walls.map(([x,y])=>({x,y,blocking:true})), behavior, ai:{} };
  const state = new GameState(level);
  state.currentTurn = team;
  return state;
}
function snapshot(s) {
  return structuredClone({
    units:s.units, boardElements:s.boardElements, teamEvolution:s.teamEvolution,
    combatActionsCompleted:s.combatActionsCompleted, roundsElapsed:s.roundsElapsed,
    currentTurn:s.currentTurn, phase:s.phase, finished:s.finished,
    pendingClosure:s.pendingClosure, encroachmentSeed:s.encroachmentSeed
  });
}
function liveApp(state) {
  const events=[];
  const app = Object.assign(Object.create(GameApp.prototype), {
    state, level:state.level,
    renderer:{queueMovement(){events.push('movement');},queueImpact(kind){events.push(kind);}},
    tutorial:{notify(event){events.push(event);}},
    finishMove(action){events.push({action});},
    render(){events.push('render');}
  });
  return {app,events};
}
function parity(state, action, expected, {player = state.currentTurn === 'player', frozen = false} = {}) {
  assert.ok(action);
  const before=snapshot(state);
  const simulated=simulateCombatAction(state,state.level,action);
  assert.ok(simulated);
  assert.deepEqual(snapshot(state),before,'search must not mutate original');
  const {app,events}=liveApp(state);
  if (player) {
    if (action.kind === 'capture' || action.kind === 'destroy') {
      app.perform(state.units.find(u=>u.id===action.unitId),{kind:'capture',x:action.x,y:action.y});
      assert.deepEqual(snapshot(state),before,'capture choice is not yet a combat action');
      app.resolveCapture(action.kind);
    } else {
      app.perform(state.units.find(u=>u.id===action.unitId),{...action,kind:frozen?'move-frozen':action.kind});
    }
  } else {
    app.executeAiAction(action);
  }
  assert.deepEqual(snapshot(state),snapshot(simulated),'live and search transition must match');
  assert.equal(state.combatActionsCompleted,before.combatActionsCompleted+1);
  assert.equal(state.roundsElapsed,before.roundsElapsed+(state.currentTurn==='enemy'?1:0));
  assert.equal(events.filter(e=>typeof e==='object'&&e.action).length,1);
  expected(state,events);
}
const find=(s,kind,id,x,y)=>legalActionsFor(s,s.level).find(a=>a.kind===kind&&a.unitId===id&&a.x===x&&a.y===y);
const unit=(s,id)=>s.units.find(u=>u.id===id);

for (const team of ['player','enemy']) {
  const opponent=team==='player'?'enemy':'player';
  test(team+' move preserves facing, promotion and counters',()=>{
    const y=team==='player'?1:6, end=team==='player'?0:7;
    const s=fixture([piece('a',team,'pawn',2,y),piece('b',opponent,'king',6,4)],team);
    parity(s,find(s,'move','a',2,end),(next,events)=>{
      assert.equal(unit(next,'a').evolutionStage,'evolved');
      assert.equal(unit(next,'a').facing,team==='player'?'north':'south');
      assert.ok(events.includes('movement'));
      assert.ok(events.includes('move-completed'));
    });
  });
  for (const kind of ['capture','destroy']) {
    test(team+' '+kind+' and prisoner rescue share exactly one transition',()=>{
      const s=fixture([piece('a',team,'rook',2,2),piece('b',opponent,'king',2,4),
        piece('c',team,'pawn',2,2)],team);
      Object.assign(unit(s,'c'),{captured:true,capturedBy:opponent});
      parity(s,find(s,kind,'a',2,4),(next,events)=>{
        assert.equal(unit(next,'a').y,4);
        assert.equal(unit(next,'c').captured,false);
        assert.equal(unit(next,'c').capturedBy,null);
        assert.equal(unit(next,'b').captured,kind==='capture');
        assert.equal(unit(next,'b').destroyed,kind==='destroy');
        assert.equal(unit(next,'b').x,kind==='capture'?2:null);
        assert.ok(events.includes(kind));
      });
    });
    for (const blocked of [false,true]) {
      test(team+' '+kind+' rejected by rook shield, blocked='+blocked,()=>{
        const s=fixture([piece('a',team,'rook',2,2),
          piece('b',opponent,'rook',2,4,{evolutionStage:'evolved'})],team,blocked?[[2,5]]:[]);
        parity(s,find(s,kind,'a',2,4),(next,events)=>{
          assert.equal(unit(next,'b').evolutionState.shieldCharges,0);
          assert.equal(unit(next,'b').destroyed,false);
          assert.equal(unit(next,'a').y,blocked?2:5);
          assert.equal(events.find(e=>e.action).action.rejected,true);
          assert.ok(!events.includes('movement'));
        });
      });
    }
  }
  test(team+' royal swap uses one charge and one action',()=>{
    const s=fixture([piece('a',team,'king',2,2,{evolutionStage:'evolved'}),
      piece('q',team,'queen',4,4,{evolutionStage:'evolved'}),piece('b',opponent,'king',7,7)],team);
    parity(s,find(s,'royal-swap','a',4,4),(next)=>{
      assert.equal(unit(next,'a').x,4);
      assert.equal(unit(next,'q').x,2);
      assert.equal(next.teamEvolution[team].royalSwapCharges,0);
    });
  });
}
test('landing on a friendly frozen prisoner uses a canonical move and preserves display event',()=>{
  const s=fixture([piece('a','player','king',2,2),piece('c','player','pawn',3,2),
    piece('b','enemy','king',7,7)],'player');
  Object.assign(unit(s,'c'),{captured:true,capturedBy:'enemy'});
  parity(s,find(s,'move','a',3,2),(next,events)=>{
    assert.equal(unit(next,'a').x,3);
    assert.equal(unit(next,'c').captured,true);
    assert.equal(events.find(e=>e.action).action.kind,'move-frozen');
  },{frozen:true});
});
test('state-local beforeLeaveOrigin hook runs on both live and simulated state',()=>{
  const s=fixture([piece('a','player','king',2,2),piece('b','enemy','king',7,7)],'player',[],
    {beforeLeaveOrigin({state,unit,x,y}){state.units.find(u=>u.id==='b').facing='north'; assert.equal(unit.x,x); assert.equal(unit.y,y);}});
  parity(s,find(s,'move','a',3,2),next=>assert.equal(unit(next,'b').facing,'north'));
});
test('invalid actions and finalized/deploying states do not mutate combat state',()=>{
  const s=fixture([piece('a','player','king',2,2),piece('b','enemy','king',7,7)],'player');
  const valid=find(s,'move','a',3,2);
  for (const invalid of [null,{...valid,x:99},{...valid,unitId:'b'},{...valid,kind:'destroy',targetId:'b'}]) {
    const before=snapshot(s);
    assert.equal(applyCombatAction(s,s.level,invalid),null);
    assert.deepEqual(snapshot(s),before);
  }
  for(const phase of ['deployment','play']){
    s.phase=phase;s.finished=phase==='play';
    const before=snapshot(s);
    assert.equal(applyCombatAction(s,s.level,valid),null);
    assert.deepEqual(snapshot(s),before);
  }
});
