import { legalActionsFor } from '../src/core/rules.js';
import { validSeed } from '../src/core/SeededRandom.js';
import { victoryResultFor } from '../src/core/victory.js';

export class InvariantFailure extends Error {
  constructor(code, message) { super(code + ': ' + message); this.name='InvariantFailure'; this.code=code; }
}
export function requireInvariant(condition, code, message) {
  if (!condition) throw new InvariantFailure(code,message);
}
export const physicallyActive=u=>!u.destroyed&&!u.captured&&!u.inReserve;
const key=(x,y)=>x+','+y;
const count=n=>Number.isSafeInteger(n)&&n>=0;
const inside=(s,x,y)=>Number.isInteger(x)&&Number.isInteger(y)&&x>=0&&y>=0&&x<(s.level.board.size??8)&&y<(s.level.board.size??8);

// Independent structural checks. Never use state.active() for physical
// occupancy: escort and survival intentionally disable pieces at objectives.
export function assertStateInvariants(state) {
  const ids=new Set(), occupied=new Set();
  const walls=new Set(state.boardElements.filter(o=>o.blocking).map(o=>key(o.x,o.y)));
  for(const u of state.units){
    requireInvariant(typeof u.id==='string'&&u.id.length>0&&!ids.has(u.id),'INV-15','duplicate or missing unit id '+u.id);
    ids.add(u.id);
    requireInvariant(['player','enemy'].includes(u.team),'INV-15','unknown unit team '+u.id);
    requireInvariant(!(u.destroyed&&u.captured),'INV-04','destroyed prisoner '+u.id);
    if(u.destroyed||u.inReserve){
      requireInvariant(u.x===null&&u.y===null,'INV-01','off-board unit has coordinates '+u.id);
      requireInvariant(!u.captured,'INV-07','reserve/destroyed prisoner '+u.id);
    }else if(!(state.isDeploying()&&u.x===null&&u.y===null&&!u.captured)){
      requireInvariant(inside(state,u.x,u.y),'INV-01','piece outside board '+u.id);
      const cell=key(u.x,u.y);
      requireInvariant(!walls.has(cell),'INV-03','piece or prisoner on blocking cell '+u.id);
      if(physicallyActive(u)){
        requireInvariant(!occupied.has(cell),'INV-02','multiple active pieces at '+cell);
        occupied.add(cell);
      }
    }
    if(u.captured) requireInvariant(['player','enemy'].includes(u.capturedBy)&&u.capturedBy!==u.team,'INV-15','invalid captor '+u.id);
    else requireInvariant(u.capturedBy==null,'INV-15','non-prisoner has captor '+u.id);
    const shield=u.evolutionState?.shieldCharges;
    if(shield!==undefined) requireInvariant(count(shield)&&shield<=1,'INV-17','shield charge outside 0..1 '+u.id);
  }
  for(const team of ['player','enemy']){
    const charge=state.teamEvolution?.[team]?.royalSwapCharges;
    requireInvariant(count(charge)&&charge<=1,'INV-17','invalid royal charge '+team);
  }
  requireInvariant(count(state.combatActionsCompleted)&&count(state.roundsElapsed),'INV-17','invalid combat counters');
  requireInvariant(validSeed(state.matchSeed)&&validSeed(state.encroachmentSeed),'INV-16','invalid seed');
  const w=state.pendingClosure;
  if(w){
    requireInvariant(inside(state,w.x,w.y)&&!walls.has(key(w.x,w.y)),'INV-16','invalid warning cell');
    requireInvariant(count(w.forAction)&&(state.finished||w.forAction===state.combatActionsCompleted+1),'INV-16','warning action mismatch');
  }
  const committed=state.deploymentCommittedIds;
  requireInvariant(new Set(committed).size===committed.length&&committed.every(id=>ids.has(id)),'INV-15','invalid deployment commitment');
  if(state.isDeploying()){
    const budget=state.deploymentPointLimit();
    requireInvariant(budget===null||state.deploymentPointsSpent()<=budget,'INV-08','player budget exceeded');
    if(state.isAlternatingDeployment()) for(const team of ['player','enemy']){
      requireInvariant(state.deploymentRoundPlaced(team)<=state.deploymentRoundQuota(team),'INV-08','wave quota exceeded: '+team);
    }
  }
  if(state.finished) requireInvariant(state.turnResult&&['player','enemy',null].includes(state.turnResult.winner),'INV-11','missing terminal result');
}

export function assertLegalActions(state, actions=legalActionsFor(state,state.level)){
  const byId=new Map(state.units.map(u=>[u.id,u]));
  for(const a of actions){
    const u=byId.get(a.unitId);
    requireInvariant(u&&physicallyActive(u)&&u.team===state.currentTurn,'INV-05','inactive/wrong-team actor '+a.unitId);
    requireInvariant(!u.inReserve,'INV-07','reserve action '+a.unitId);
    requireInvariant(inside(state,a.x,a.y),'INV-06','illegal destination');
    requireInvariant(!state.boardElements.some(o=>o.blocking&&o.x===a.x&&o.y===a.y),'INV-06','blocked destination');
    if(a.kind==='move') requireInvariant(!state.units.some(v=>physicallyActive(v)&&v.x===a.x&&v.y===a.y),'INV-06','move onto active unit');
    else{
      const target=byId.get(a.targetId);
      requireInvariant(target&&physicallyActive(target)&&target.x===a.x&&target.y===a.y,'INV-15','invalid action target');
      requireInvariant(a.kind==='royal-swap'?target.team===u.team:['capture','destroy'].includes(a.kind)&&target.team!==u.team,'INV-06','invalid action kind/team');
    }
  }
  return actions;
}

export function assertTransition(before, state, skippedTeams){
  requireInvariant(state.combatActionsCompleted===before.combatActionsCompleted+1,'INV-09','action counter increment');
  const skippedEnemy=state.level.rules.victory==='survive'?skippedTeams.filter(t=>t==='enemy').length:0;
  requireInvariant(state.roundsElapsed===before.roundsElapsed+(before.currentTurn==='enemy'?1:0)+skippedEnemy,'INV-09','round counter increment');
  if(!state.finished){
    const expected=skippedTeams.length?before.currentTurn:before.currentTurn==='player'?'enemy':'player';
    requireInvariant(state.currentTurn===expected,'INV-09','incorrect turn after action/skip');
    requireInvariant(legalActionsFor(state,state.level).length>0,'INV-09','unresolved immobility');
    requireInvariant(!victoryResultFor(state,state.level),'INV-11','unresolved victory');
  }
  for(const old of before.units){
    const u=state.units.find(v=>v.id===old.id);
    requireInvariant(Boolean(u),'INV-15','unit disappeared '+old.id);
    if(old.destroyed) requireInvariant(u.destroyed,'INV-04','destroyed unit returned '+old.id);
    if(old.inReserve) requireInvariant(u.inReserve,'INV-07','reserve joined combat '+old.id);
    if(old.evolutionStage==='evolved') requireInvariant(u.evolutionStage==='evolved','INV-17','lost evolution '+old.id);
    if(old.evolutionState?.shieldCharges!==undefined) requireInvariant(u.evolutionState.shieldCharges<=old.evolutionState.shieldCharges,'INV-17','shield replenished '+old.id);
  }
  for(const team of ['player','enemy']) requireInvariant(state.teamEvolution[team].royalSwapCharges<=before.teamEvolution[team].royalSwapCharges,'INV-17','royal swap replenished');
}

// Independent flood fill after a real nonterminal closure. The rules require
// shared 8-neighbor connectivity (not actual movement paths of each piece).
export function assertClosureConnectivity(state){
  if(state.finished) return;
  const active=state.units.filter(physicallyActive);
  const walls=new Set(state.boardElements.filter(o=>o.blocking).map(o=>key(o.x,o.y)));
  const queue=[[active[0].x,active[0].y]],seen=new Set([key(...queue[0])]);
  for(let i=0;i<queue.length;i++){
    const [x,y]=queue[i];
    for(let dx=-1;dx<=1;dx++)for(let dy=-1;dy<=1;dy++){
      const nx=x+dx,ny=y+dy,k=key(nx,ny);
      if(inside(state,nx,ny)&&!walls.has(k)&&!seen.has(k)){seen.add(k);queue.push([nx,ny]);}
    }
  }
  requireInvariant(active.every(u=>seen.has(key(u.x,u.y))),'INV-16','closure split active units');
  if(state.level.rules.victory==='escort-king') requireInvariant(queue.some(([,y])=>y===(state.level.rules.targetRow??0)),'INV-16','closure removed escort exit');
  for(const team of ['player','enemy']){
    const view=Object.assign(Object.create(Object.getPrototypeOf(state)),state,{currentTurn:team});
    requireInvariant(legalActionsFor(view,state.level).length>0,'INV-16','closure removed team mobility');
  }
}
