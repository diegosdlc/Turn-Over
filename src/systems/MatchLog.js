import { RANDOM_VERSION } from '../core/SeededRandom.js';
import { createReplayHeader, makeReplayStep } from '../core/Replay.js?v=20261130-qa007-rescue-1';

// Local playtest diagnostics. Never write into campaign/session storage or send telemetry.
export const MATCH_LOG_KEY = 'turn-over:match-logs:v1';
export const MATCH_LOG_BUILD = '20261130-qa007-rescue-1';
const MAX_MATCHES = 8;
const MAX_EVENTS = 300;
const MAX_BYTES = 1000000; // conservative character limit for browser storage
const copy = value => JSON.parse(JSON.stringify(value));

export function matchSnapshot(state) {
  if (!state) return null;
  return {
    phase: state.phase, turn: state.currentTurn, finished: Boolean(state.finished),
    actions: state.combatActionsCompleted ?? 0, rounds: state.roundsElapsed ?? 0,
    deploymentRound: state.deploymentRound, deploymentTurn: state.deploymentTurn,
    pendingClosure: state.pendingClosure ?? null, encroachmentSeed: state.encroachmentSeed,
    matchSeed: state.matchSeed,
    teamEvolution: state.teamEvolution, pendingCapture: state.pendingCapture ?? null,
    units: (state.units ?? []).map(u => ({
      id:u.id, team:u.team, factionId:u.factionId, pieceType:u.pieceType,
      moveProfile:u.moveProfile, x:u.x, y:u.y, facing:u.facing,
      inReserve:!!u.inReserve, captured:!!u.captured, capturedBy:u.capturedBy,
      destroyed:!!u.destroyed, recruitedBy:u.recruitedBy, missionKing:!!u.missionKing,
      evolutionStage:u.evolutionStage, evolutionProfile:u.evolutionProfile, evolutionState:u.evolutionState
    })),
    obstacles: (state.boardElements ?? []).map(o => ({id:o.id,type:o.type,x:o.x,y:o.y,blocking:!!o.blocking}))
  };
}

export class MatchLog {
  constructor(storage, { now = () => new Date().toISOString() } = {}) {
    this.storage = storage;
    this.now = now;
    this.matches = [];
    this.current = null;
    this.storageAvailable = true;
    try {
      const raw = storage?.getItem(MATCH_LOG_KEY);
      const data = raw && JSON.parse(raw);
      if (data?.schema === 1 && Array.isArray(data.matches)) {
        this.matches = data.matches.filter(m => m && Array.isArray(m.events)).slice(-MAX_MATCHES);
      }
    } catch { this.storageAvailable = false; }
  }

  begin(level, state, { mode = 'campaign', reason = 'new' } = {}) {
    try {
      const startedAt = this.now();
      this.current = {
        id: globalThis.crypto?.randomUUID?.() ?? startedAt + '-' + Math.random().toString(36).slice(2),
        build: MATCH_LOG_BUILD, startedAt, mode, reason, randomVersion:RANDOM_VERSION, matchSeed:state.matchSeed,
        levelId:level.id, teams:copy(level.teams ?? {}), rules:copy(level.rules ?? {}),
        board:copy(level.board ?? {}), ai:copy(level.ai ?? null),
        droppedEvents:0, events:[]
      };
      if (typeof state.isDeploying === 'function') {
        try { this.current.replay = createReplayHeader(level,state,reason); }
        catch { this.current.replay = {error:'initialization-failed'}; }
      }
      this.matches.push(this.current);
      this.record('match.started', {reason}, state);
    } catch { this.current = null; }
  }

  recordReplay(command, state) {
    const header = this.current?.replay;
    if (!header || header.unsupported || header.error) return;
    try {
      this.record('replay.step', makeReplayStep(header,command,state));
    } catch {
      header.error = 'step-recording-failed';
    }
  }

  record(type, details = {}, state = null) {
    if (!this.current) return;
    try {
      const match = this.current;
      const event = copy({ seq:match.droppedEvents + match.events.length + 1,
        at:this.now(), type, details, state:matchSnapshot(state) });
      match.events.push(event);
      while (match.events.length > MAX_EVENTS) {
        match.events.shift();
        match.droppedEvents++;
      }
      this.persist();
    } catch { /* Diagnostics must not interrupt gameplay. */ }
  }

  persist() {
    this.matches = this.matches.slice(-MAX_MATCHES);
    let json = JSON.stringify({schema:1,matches:this.matches});
    while (json.length > MAX_BYTES && this.matches.length > 1) {
      this.matches.shift();
      json = JSON.stringify({schema:1,matches:this.matches});
    }
    while (json.length > MAX_BYTES && this.current?.events.length > 1) {
      this.current.events.shift();
      this.current.droppedEvents++;
      json = JSON.stringify({schema:1,matches:this.matches});
    }
    try {
      if (!this.storage) throw new Error('Storage unavailable');
      this.storage.setItem(MATCH_LOG_KEY,json);
      this.storageAvailable = true;
    } catch { this.storageAvailable = false; }
  }

  exportJson() {
    return JSON.stringify({schema:1,exportedAt:this.now(),storageAvailable:this.storageAvailable,
      matches:this.matches},null,2);
  }

  download(document, urlApi = URL) {
    const url = urlApi.createObjectURL(new Blob([this.exportJson()], {type:'application/json'}));
    const link = document.createElement('a');
    link.href=url;
    link.download='turn-over-logs-'+this.now().replace(/[:.]/g,'-')+'.json';
    document.body.append(link);
    try { link.click(); }
    finally { link.remove(); setTimeout(() => urlApi.revokeObjectURL(url), 1000); }
  }
}

export function browserMatchLog() {
  let storage;
  try { storage = globalThis.localStorage; } catch { /* private mode / disabled storage */ }
  return new MatchLog(storage);
}
