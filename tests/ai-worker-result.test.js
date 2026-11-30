import test from 'node:test';
import assert from 'node:assert/strict';
import { GameApp } from '../src/main.js';

// Exercise the real controller method, not a regex over its source.
// QA-008 will cover actual browser and worker transport.
for (const delay of [0, 100000]) {
  test('final worker result is applied once, not progress or fallback (delay ' + delay + ')', t => {
    const timers = new Map();
    let nextTimer = 0;
    const fakeWindow = {
      setTimeout(fn) { timers.set(++nextTimer, fn); return nextTimer; },
      clearTimeout(id) { timers.delete(id); }
    };
    class FakeWorker {
      postMessage(request) { this.request = request; }
      terminate() { assert.fail('Successful worker must not be terminated'); }
    }

    for (const [name, value] of Object.entries({ window: fakeWindow, Worker: FakeWorker })) {
      const previous = Object.getOwnPropertyDescriptor(globalThis, name);
      Object.defineProperty(globalThis, name, { configurable: true, writable: true, value });
      t.after(() => {
        if (previous) Object.defineProperty(globalThis, name, previous);
        else delete globalThis[name];
      });
    }

    const played = [];
    const events = [];
    const app = Object.assign(Object.create(GameApp.prototype), {
      state: { currentTurn: 'enemy' },
      level: { id: 'worker-result-test', board: {}, rules: {}, boardElements: [], ai: {} },
      ai: { isTurn: state => state.currentTurn === 'enemy', searchBudgetMs: 4000, depth: 2 },
      gameShell: { hidden: false },
      aiRequest: null,
      aiWorker: null,
      aiTimer: null,
      renderTurnIndicator() {},
      logEvent(type, details) { events.push({ type, details }); },
      playAiTurn(action) { played.push(action); this.state.currentTurn = 'player'; }
    });

    const interim = { unitId: 'enemy-1', kind: 'move', x: 1, y: 1 };
    const final = { unitId: 'enemy-1', kind: 'move', x: 2, y: 2 };
    const stats = { completedDepth: 2, requestedDepth: 2, elapsedMs: 20 };
    app.requestAiAction(delay);
    const worker = app.aiWorker;
    assert.ok(worker.request);
    const watchdog = app.aiRequest.watchdog;
    const expire = timers.get(watchdog);
    assert.equal(typeof expire, 'function');
    worker.onmessage({ data: { progress: { action: interim, completedDepth: 1 } } });
    assert.deepEqual(app.aiRequest.progress.action, interim);
    assert.deepEqual(played, []);
    assert.ok(timers.has(watchdog));

    // The stray identifier in the old handler threw here.
    assert.doesNotThrow(() => worker.onmessage({ data: { action: final, stats } }));
    assert.equal(timers.has(watchdog), false);
    worker.onmessage({ data: { action: final, stats } });
    expire();

    if (delay) {
      assert.deepEqual(played, []);
      assert.equal(timers.size, 1);
      const [id, apply] = [...timers][0];
      timers.delete(id);
      apply();
    }
    assert.deepEqual(played, [final]);
    assert.equal(app.aiRequest, null);
    assert.equal(app.aiTimer, null);
    assert.equal(timers.size, 0);
    assert.deepEqual(events.filter(event => event.type === 'ai.result'), [
      { type: 'ai.result', details: { action: final, stats } }
    ]);
    assert.ok(!events.some(event => event.type === 'ai.failure' || event.type === 'ai.fallback'));
  });
}
