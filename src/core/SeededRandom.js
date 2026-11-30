// Versioned, platform-independent 32-bit pseudo-random streams.
// Not cryptographic. Do not use global Math.random for simulation decisions.
export const RANDOM_VERSION = 1;

export function hashSeed(value) {
  let seed = 2166136261;
  for (const character of String(value)) {
    seed = Math.imul(seed ^ character.charCodeAt(0), 16777619) >>> 0;
  }
  return seed;
}

export function validSeed(value) {
  return Number.isInteger(value) && value >= 0 && value <= 0xffffffff;
}

export function deriveSeed(seed, ...labels) {
  if (!validSeed(seed)) throw new RangeError('Seed must be an unsigned 32-bit integer');
  return hashSeed(JSON.stringify([seed, ...labels]));
}

// The arena stream keeps the original level-derived initial seed by default;
// its mutable cursor is state.encroachmentSeed, never the master seed.
export function seedStreams(seed) {
  return Object.freeze({
    arena: seed >>> 0,
    ai: deriveSeed(seed, 'ai'),
    bot: deriveSeed(seed, 'bot'),
    deployment: deriveSeed(seed, 'deployment')
  });
}

// Mulberry32: stable unsigned arithmetic, including seed zero.
export function createSeededRandom(seed) {
  if (!validSeed(seed)) throw new RangeError('Seed must be an unsigned 32-bit integer');
  let cursor = seed >>> 0;
  return () => {
    cursor = (cursor + 0x6D2B79F5) >>> 0;
    let t = Math.imul(cursor ^ (cursor >>> 15), cursor | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function matchSeedFor(state, level = state?.level) {
  return validSeed(state?.matchSeed) ? state.matchSeed : hashSeed(level?.id ?? '');
}

// Stateless decision keys isolate retries, other streams, and search branches.
// Future player bots can use the same API with stream 'bot' and their own keys.
export function decisionSeed(state, stream, ...keys) {
  const streams = seedStreams(matchSeedFor(state));
  if (!Object.hasOwn(streams, stream) || stream === 'arena') throw new RangeError('Unknown decision stream: ' + stream);
  return deriveSeed(streams[stream], ...keys);
}

export function aiDecisionSeed(state, level = state?.level) {
  return deriveSeed(seedStreams(matchSeedFor(state, level)).ai,
    state.currentTurn, state.combatActionsCompleted ?? 0, state.roundsElapsed ?? 0);
}
