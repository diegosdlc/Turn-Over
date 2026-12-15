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
  async function clickLogical(point, dimensions) {
    const rect = await page.locator('canvas').boundingBox();
    assert.ok(rect && dimensions.width > 0 && dimensions.height > 0);
    await page.mouse.click(rect.x + point[0]*rect.width/dimensions.width, rect.y + point[1]*rect.height/dimensions.height);
  }
  await page.screenshot({path:'testing-artifacts/godot-spike.png'}).catch(()=>{});
  await clickLogical(result.table_button,result);
  await page.waitForFunction(()=>window.turnOverTableLab?.ready && window.turnOverTableLab.pieces===12,null,{timeout:30000});
  let lab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(lab.points[54],lab);
  await page.waitForFunction(()=>window.turnOverTableLab?.selected==='p-knight',null,{timeout:10000});
  lab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(lab.points[39],lab);
  await page.waitForFunction(()=>window.turnOverTableLab?.actions===1 && window.turnOverTableLab.turn==='enemy',null,{timeout:10000});
  await page.waitForTimeout(350);
  await mkdir('testing-artifacts',{recursive:true});
  await page.screenshot({path:'testing-artifacts/godot-table-3d.png'});
  assert.deepEqual(errors,[]);
  console.log('PASS: 3D table actual canvas selection and legal knight movement');
} finally {
  await mkdir('testing-artifacts', { recursive: true });
  await page.screenshot({ path: 'testing-artifacts/godot-last-frame.png' }).catch(() => {});
  await browser.close();
}
