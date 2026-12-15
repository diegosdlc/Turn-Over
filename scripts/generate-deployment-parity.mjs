import {mkdirSync,writeFileSync} from 'node:fs';
import {getLevel} from '../src/content/levels/index.js';
import {playerPresetBandForLevel} from '../src/content/balance.js';
import {GameState} from '../src/core/GameState.js';
import assert from 'node:assert/strict';
const ids=['tutorial-01','tutorial-02','tutorial-03','tutorial-04'];
const factions=['green','red','yellow'];
const snap=s=>structuredClone(Object.fromEntries(['units','boardElements','teamEvolution','phase','currentTurn','roundsElapsed','deploymentMode','deploymentRound','deploymentTurn','deploymentCommittedIds','initialEnemyDeploymentIds','selectedId'].map(k=>[k,s[k]])));
const fixtures=[];
for(const id of ids)for(const faction of factions)for(const usePreset of [true,false]){
 const level=getLevel(id,{playerFactionId:faction,...(usePreset?{playerBand:playerPresetBandForLevel(id,faction)}:{})});
 const s=new GameState(level,{seed:123});
 const initial=snap(s),plan=s.enemyDeploymentPlan(),steps=[];
 function record(op,args,fn){const result=fn();steps.push({op,args,result,after:snap(s)});return result;}
 for(let round=1;round<=3;round++){
  for(const uid of plan.waves[round-1]){
   const u=s.units.find(p=>p.id===uid);
   const prefer=level.units.find(p=>p.id===uid);
   const cells=[[prefer.x,prefer.y],...Array.from({length:64},(_,i)=>[i%8,Math.floor(i/8)])];
   const pos=cells.find(([x,y])=>s.canDeployAt(u,x,y));
   assert.ok(pos);
   assert.ok(record('place',[uid,...pos],()=>s.placeDeploymentUnit(u,...pos)));
  }
  assert.ok(record('finish_enemy',[],()=>s.finishEnemyDeploymentRound()));
  const available=s.deploymentRoster('player').filter(u=>u.inReserve&&s.canAffordDeploymentUnit(u));
  for(const u of available){
   const pos=Array.from({length:64},(_,i)=>[i%8,Math.floor(i/8)]).find(([x,y])=>s.canDeployAt(u,x,y));
   if(!pos)continue;
   assert.ok(record('place',[u.id,...pos],()=>s.placeDeploymentUnit(u,...pos)));
   if(round===1){
    assert.ok(record('reserve',[u.id],()=>s.reserveDeploymentUnit(u)));
    assert.ok(record('place',[u.id,...pos],()=>s.placeDeploymentUnit(u,...pos)));
   }
   break;
  }
  if(round<3)assert.ok(record('advance',[],()=>s.advanceDeploymentRound()));
 }
 assert.ok(record('begin',[],()=>s.beginPlay()),id+' '+faction);
 fixtures.push({id,faction,usePreset,initial,plan,steps,level:Object.fromEntries(['id','name','nameKey','nextLevelId','board','teams','deployment','rules','units','boardElements'].map(k=>[k,level[k]]))});
}
mkdirSync('game/staged',{recursive:true});
writeFileSync('game/staged/deployment-parity.txt',JSON.stringify(fixtures));
console.log('Generated '+fixtures.length+' deployment fixtures from JS');
