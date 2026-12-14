import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';

const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: 960, height: 640 } });
const errors = [];
page.on('pageerror', error => errors.push(error.message));
try {
  await page.goto('http://127.0.0.1:8765/Turn-Over/preview/migration-godot/index.html');
  await page.waitForFunction(() => window.turnOverMigrationSpike?.ready, null, { timeout: 90000 });
  const result = await page.evaluate(() => ({
    ...window.turnOverMigrationSpike,
    isolated: window.crossOriginIsolated
  }));
  assert.equal(result.levels, 4);
  assert.equal(result.audio_loaded, true);
  assert.equal(result.isolated, false);
  assert.deepEqual(errors, []);
  console.log('PASS: exported Godot Web, real CSV and audio resource, no cross-origin isolation');
} finally {
  await mkdir('testing-artifacts', { recursive: true });
  await page.screenshot({ path: 'testing-artifacts/godot-spike.png' }).catch(() => {});
  await browser.close();
}
