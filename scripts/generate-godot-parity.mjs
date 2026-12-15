// Generate expectations from the untouched JavaScript rules, not from Godot.
import { writeFileSync, mkdirSync } from 'node:fs';
import { GameState } from '../src/core/GameState.js';
import { legalActionsFor } from '../src/core/rules.js';
import { applyCombatAction, completeTurnLifecycle, resolveTurnLifecycle } from '../src/core/TurnEngine.js';
import { buildNextPlayerBand } from '../src/core/campaign.js';
import assert from 'node:assert/strict';

const profiles={king:'king',queen:'queen',rook:'orthogonal',bishop:'diagonal',knight:'knight',pawn:'pawn'};
const p=(id,team,type,x,y,extra={})=>({id,team,pieceType:type,moveProfile:profiles[type],evolutionProfile:['king','queen'].includes(type)?'royal':type,facing:team==='player'?'north':'south',x,y,...extra});
const ring=(x,y)=>[-1,0,1].flatMap(dx=>[-1,0,1].filter(dy=>dx||dy).map(dy=>[x+dx,y+dy]));
const fixtures=[];
const snapshot=s=>structuredClone(Object.fromEntries(['units','boardElements','teamEvolution','currentTurn','phase','finished','roundsElapsed','combatActionsCompleted','pendingClosure','encroachmentSeed','turnResult'].map(k=>[k,s[k]])));
function make(name,units,{team='player',walls=[],rules={},mutate=()=>{},action,steps=0,resolve=false,seed=123}={}){
 const level={id:name,board:{size:8,projection:{xAxis:{y:0.6},yAxis:{y:1}}},rules:{victory:'elimination',...rules},units,boardElements:walls.map(([x,y])=>({x,y,blocking:true}))};
 const s=new GameState(level,{seed});
 s.currentTurn=team;mutate(s);
 const initial=snapshot(s);
 const sequence=[];
 if(resolve){const result=resolveTurnLifecycle(s,level);sequence.push({resolve:true,result,after:snapshot(s)});}
 for(let i=0;i<Math.max(steps,action?1:0)&&!s.finished;i++){
   const legal=legalActionsFor(s,level);
   if(!legal.length) break;
   const chosen=i===0&&action?legal.find(a=>Object.entries(action).every(([k,v])=>a[k]===v)):legal[(i*13+3)%legal.length];
   assert.ok(chosen,name+' action missing');
   const transition=applyCombatAction(s,level,chosen);
   assert.ok(transition);
   const lifecycle=completeTurnLifecycle(s,level);
   sequence.push({legal,action:chosen,transition,lifecycle,after:snapshot(s)});
 }
 const init=new GameState(level,{seed});init.currentTurn=team;mutate(init);
 fixtures.push({name,level,seed,initial,initialLegal:legalActionsFor(init,level),sequence,finalLegal:legalActionsFor(s,level),campaign:buildNextPlayerBand(s.units,level.id)});
}
const k=(id,t,x,y,e={})=>p(id,t,'king',x,y,e);
for(const team of ['player','enemy']){
 const other=team==='player'?'enemy':'player';
 const y=team==='player'?1:6,end=team==='player'?0:7;
 make(team+' promotion',[p('a',team,'pawn',2,y),k('b',other,6,4)],{team,action:{unitId:'a',kind:'move',x:2,y:end},steps:4});
 for(const type of Object.keys(profiles)){
   for(const stage of ['base','evolved']){
     make(team+' '+type+' '+stage,[p('a',team,type,3,3,{evolutionStage:stage}),k('b',other,5,5),p('c',team,'pawn',4,3),p('d',other,'pawn',2,2),p('f',team,'pawn',3,2),p('g',other,'pawn',3,4)],{team,walls:[[4,4],[1,1]],mutate:s=>{for(const id of ['f','g'])Object.assign(s.units.find(u=>u.id===id),{captured:true,capturedBy:id==='f'?other:team});},steps:3});
   }
 }
 for(const kind of ['capture','destroy']){
   make(team+' stacked rescue '+kind,[p('a',team,'rook',2,2),k('b',other,2,4),p('c',team,'pawn',2,2),p('d',team,'pawn',2,2),k('e',other,7,7)],{team,mutate:s=>{for(const id of ['c','d'])Object.assign(s.units.find(u=>u.id===id),{captured:true,capturedBy:other});},action:{unitId:'a',kind,x:2,y:4},steps:4});
   for(const blocked of [false,true])make(team+' shield '+kind+' '+blocked,[p('a',team,'rook',2,2),p('b',other,'rook',2,4,{evolutionStage:'evolved'}),k('e',other,7,7)],{team,walls:blocked?[[2,5]]:[],action:{unitId:'a',kind,x:2,y:4},steps:3});
 }
 make(team+' swap',[k('a',team,2,2,{evolutionStage:'evolved'}),p('q',team,'queen',4,4,{evolutionStage:'evolved'}),k('b',other,7,7)],{team,action:{unitId:'a',kind:'royal-swap',x:4,y:4},steps:3});
}
make('escort goal',[k('p','player',1,1,{missionKing:true}),k('e','enemy',6,6)],{rules:{victory:'escort-king',targetRow:0},action:{unitId:'p',x:1,y:0,kind:'move'}});
make('capture king',[k('p','player',1,1),k('e','enemy',2,1)],{rules:{victory:'capture-king'},action:{unitId:'p',x:2,y:1,kind:'capture'}});
make('attacker king not objective',[k('p','player',1,1),k('e','enemy',2,1),k('other','player',6,6)],{team:'enemy',rules:{victory:'capture-king'},action:{unitId:'e',x:1,y:1,kind:'destroy'}});
make('survival deadline',[k('p','player',1,1),k('e','enemy',2,1)],{team:'enemy',rules:{victory:'survive',surviveRounds:20,encroachmentStartAction:10},mutate:s=>Object.assign(s,{roundsElapsed:19,combatActionsCompleted:9,pendingClosure:{x:2,y:2,forAction:10}}),action:{unitId:'e',x:2,y:2,kind:'move'}});
make('survival skip',[k('p','player',1,1),k('e','enemy',6,6)],{walls:ring(6,6),rules:{victory:'survive',surviveRounds:20},mutate:s=>{s.roundsElapsed=19;},action:{unitId:'p',x:2,y:1,kind:'move'}});
make('double skip',[k('p','player',1,1),k('e','enemy',6,6)],{walls:[...ring(1,1),...ring(6,6)],resolve:true});
make('seeded arena',[k('p','player',1,1),k('e','enemy',6,6)],{rules:{encroachmentStartAction:10},mutate:s=>{s.combatActionsCompleted=8;},steps:7});
make('closure destroys mission king',[k('p','player',1,1,{missionKing:true}),k('e','enemy',6,6)],{rules:{victory:'escort-king',targetRow:0,encroachmentStartAction:10},mutate:s=>Object.assign(s,{combatActionsCompleted:9,pendingClosure:{x:2,y:1,forAction:10}}),action:{unitId:'p',x:2,y:1,kind:'move'}});
make('campaign reserve and recruits',[k('p','player',1,1),p('q','player','queen',2,1),p('r','player','rook',3,1),p('f','player','pawn',4,1),k('e','enemy',6,6),p('c','enemy','bishop',5,5)],{mutate:s=>{Object.assign(s.units[2],{inReserve:true,x:null,y:null});Object.assign(s.units[3],{destroyed:true,x:null,y:null});Object.assign(s.units[5],{captured:true,capturedBy:'player'});}});
mkdirSync('game/staged',{recursive:true});
writeFileSync('game/staged/combat-parity.txt',JSON.stringify(fixtures));
console.log('Generated '+fixtures.length+' JS reference fixtures');
