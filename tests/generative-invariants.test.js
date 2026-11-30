import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync,writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { GameState } from '../src/core/GameState.js';
import { AIController } from '../src/ai/AIController.js';
import { legalActionsFor } from '../src/core/rules.js';
import { stateHash } from '../src/core/Replay.js';
import { assertStateInvariants } from '../testing/Invariants.js';
import { MISSIONS,FACTIONS,choicesFor,generatedLevel,runGeneratedCase,shrinkChoices } from '../testing/GenerativeCases.js';

function verify(spec){
  const result=runGeneratedCase(spec);
  if(result.ok)return;
  // Preserve the original and the minimized counterexample. Same invariant
  // (or exception text) must recur, not merely a different crash.
  const shrunk=shrinkChoices(spec.choices,choices=>{
    const r=runGeneratedCase({...spec,choices});
    return !r.ok&&r.code===result.code&&(r.code!=='EXCEPTION'||r.message===result.message);
  });
  const minimal={...spec,choices:shrunk.choices};
  const failure={spec,minimal,attempts:shrunk.attempts,original:result,reduced:runGeneratedCase(minimal)};
  const dir=resolve(process.env.QA_ARTIFACT_DIR??'testing-artifacts');
  mkdirSync(dir,{recursive:true});
  const file=resolve(dir,'invariant-'+spec.seed+'-'+(spec.levelId??spec.mission)+'-'+(spec.faction??'synthetic')+'.json');
  writeFileSync(file,JSON.stringify(failure,null,2));
  assert.fail(result.message+'; replay: QA_CASE='+JSON.stringify(JSON.stringify(minimal))+' npm run test:invariants; artifact: '+file);
}
const custom=process.env.QA_CASE?JSON.parse(process.env.QA_CASE):null;
if(custom){
  test('replay generated counterexample',()=>verify(custom));
}else{
  for(const [index,mission] of MISSIONS.entries()){
    test('generated legal sequences: '+mission,()=>{
      for(let n=0;n<8;n++){
        const seed=index*100+n+1;
        verify({seed,mission,choices:choicesFor(seed,24)});
      }
    });
  }
  for(let level=1;level<=4;level++){
    test('production deployments and combat: tutorial-0'+level,()=>{
      for(const [i,faction] of FACTIONS.entries()){
        const seed=1000+level*10+i;
        verify({seed,levelId:'tutorial-0'+level,faction,choices:choicesFor(seed,12)});
      }
    });
  }
}
test('invariant oracle rejects duplicate occupancy rather than trusting state.active',()=>{
  const state=new GameState(generatedLevel(3,'elimination'));
  Object.assign(state.units[1],{x:state.units[0].x,y:state.units[0].y});
  assert.throws(()=>assertStateInvariants(state),{code:'INV-02'});
});
test('reducer removes irrelevant choices and reduces words while keeping same failure',()=>{
  const failure=xs=>xs.includes(7)&&xs.includes(9);
  const result=shrinkChoices([42,7,5,0,9,100],failure);
  assert.ok(failure(result.choices));
  assert.deepEqual(result.choices,[7,9]);
  assert.ok(result.attempts<=80);
});
test('small positions compare fully evaluated pruned and unpruned root scores',()=>{
  for(let seed=1;seed<=6;seed++){
    const level=generatedLevel(seed,'elimination');
    level.units=level.units.filter(u=>u.pieceType==='king');
    delete level.rules.encroachmentStartAction;
    const state=new GameState(level,{seed});
    const config={team:'player',depth:2,randomness:0,searchBudgetNodes:10000};
    const full=new AIController(config),pruned=new AIController(config);
    const before=stateHash(state);
    const a=full.chooseAction(state,level,{pruneRoot:false}),b=pruned.chooseAction(state,level);
    if(!legalActionsFor(state,level).length)continue;
    assert.equal(full.lastSearch.completedDepth,2);
    assert.equal(pruned.lastSearch.completedDepth,2);
    assert.equal(full.lastSearch.bestScore,pruned.lastSearch.bestScore);
    assert.ok(a&&b);
    assert.equal(stateHash(state),before);
  }
});

test('regression: generated survival sequence 303 must not release two active pieces onto one tile',()=>{
  verify({seed:303,mission:'survive',choices:[1172320184,0,4073583898,4281872714,653625663,0,3393292643,530319631,313585442,947716602,0,1,0]});
});
