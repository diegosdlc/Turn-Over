import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';

const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: 960, height: 640 } });
const errors = [];
page.on('pageerror', error => errors.push(error.message));
page.on('console', msg => {
  const message = msg.text();
  if (msg.type() === 'error' || msg.type() === 'warning') console.log('Browser '+msg.type()+': '+message);
  if (msg.type() === 'error' || /(?:SCRIPT ERROR|ERROR|Parse Error):/i.test(message)) errors.push(message);
});
page.on('requestfailed', request => errors.push(request.url() + ': ' + request.failure()?.errorText));
page.on('response', response => {
  if (response.status() >= 400 && /\.(?:wasm|pck|js|html)(?:\?|$)/i.test(response.url())) errors.push(response.status()+' '+response.url());
});
try {
  await page.goto(process.env.GODOT_SMOKE_URL || 'http://127.0.0.1:8765/Turn-Over/preview/migration-godot/index.html');
  await page.waitForFunction(()=>window.turnOverTableLab?.ready && window.turnOverTableLab.pieces===12,null,{timeout:90000});
  assert.equal(await page.evaluate(()=>window.crossOriginIsolated),false);
  assert.equal(await page.evaluate(()=>typeof window.turnOverMigrationSpike), "undefined");
  assert.deepEqual(errors, []);
  console.log("PASS: exported Godot Web opens directly in 3D, no cross-origin isolation");
  async function clickLogical(point, dimensions) {
    const rect = await page.locator('canvas').boundingBox();
    assert.ok(rect && dimensions.width > 0 && dimensions.height > 0);
    const x = rect.x + point[0]*rect.width/dimensions.width;
    const y = rect.y + point[1]*rect.height/dimensions.height;
    assert.ok(x >= rect.x && x < rect.x+rect.width && y >= rect.y && y < rect.y+rect.height, 'click inside canvas');
    console.log('Canvas click', JSON.stringify({point,dimensions:[dimensions.width,dimensions.height],rect,x,y}));
    await page.mouse.move(x,y);
    await page.mouse.down();
    await page.waitForTimeout(100);
    await page.mouse.up();
  }
  await mkdir('testing-artifacts',{recursive:true});
  await page.screenshot({path:"testing-artifacts/godot-start-3d.png"});
  let lab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(lab.zoom_overview,lab);
  await page.waitForFunction(()=>Math.abs(window.turnOverTableLab?.zoom-0.4)<0.001);
  await page.screenshot({path:"testing-artifacts/godot-table-overview.png"});
  lab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(lab.zoom_reset,lab);
  await page.waitForFunction(()=>Math.abs(window.turnOverTableLab?.zoom-1)<0.001);
  lab = await page.evaluate(()=>window.turnOverTableLab);
  const rect = await page.locator('canvas').boundingBox();
  await page.mouse.move(rect.x+lab.points[54][0]*rect.width/lab.width,rect.y+lab.points[54][1]*rect.height/lab.height);
  await page.mouse.wheel(0,120);
  await page.waitForFunction(()=>window.turnOverTableLab?.zoom < 0.99);
  lab = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(lab.selected,null);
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
} catch (error) {
  console.log('Last diagnostics:',JSON.stringify(await page.evaluate(()=>({lab:window.turnOverTableLab}))));
  throw error;
} finally {
  await mkdir('testing-artifacts', { recursive: true });
  await page.screenshot({ path: 'testing-artifacts/godot-last-frame.png' }).catch(() => {});
  await browser.close();
}
