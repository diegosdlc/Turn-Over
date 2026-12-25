import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import { mkdir, readFile } from 'node:fs/promises';

const browser = await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const page = await browser.newPage({viewport:{width:1180,height:820},hasTouch:true});
const errors=[];
page.on('pageerror', e=>errors.push(e.message));
page.on('console', msg=>{
  if (/SCRIPT ERROR:|ERROR:|Parse Error:/i.test(msg.text())) errors.push(msg.text());
});
const tool=key=>page.tap('[data-tool="'+key+'"]');
const cell=key=>page.tap('[data-square="'+key+'"]');
async function play(id,objective,count) {
  await page.tap('#play');
  const frame=await (await page.waitForSelector('iframe')).contentFrame();
  await frame.waitForFunction(()=>window.turnOverEditorError || window.turnOverTableLab?.editor,null,{timeout:90000});
  const data=await frame.evaluate(()=>window.turnOverTableLab || window.turnOverEditorError);
  assert.equal(data.level_id,id,JSON.stringify(data));
  assert.equal(data.objective,objective);
  assert.equal(data.phase,'deployment');
  assert.equal(data.ai_enabled,true);
  assert.equal(data.editor_neutrals,count);
  await page.tap('#back');
  assert.equal(page.frames().length,1);
}
try {
  await mkdir('testing-artifacts',{recursive:true});
  await page.goto(process.env.EDITOR_URL || 'http://127.0.0.1:8765/Turn-Over/preview/migration-godot/editor/');
  await page.waitForSelector('[data-square="A1"]');
  await page.screenshot({path:'testing-artifacts/editor.png'});
  await tool('player');
  await cell('A1'); await cell('B1');
  assert(await page.isDisabled('#play') && await page.isDisabled('#export'));
  await cell('C1');
  await tool('enemy'); await cell('C1');
  assert(await page.isDisabled('#play'));
  await page.tap('#undo');
  await tool('flag'); await cell('D5');
  await tool('breakable'); await cell('B5');
  const [download]=await Promise.all([page.waitForEvent('download'),page.tap('#export')]);
  const zip=await readFile(await download.path());
  await page.tap('#new');
  await page.setInputFiles('#file',{name:'draft.zip',mimeType:'application/zip',buffer:zip});
  await page.waitForFunction(()=>document.querySelector('#title').textContent==='Paso de las banderas');
  assert.equal(await page.locator('.cell.zone').count(),3);
  assert.match(await page.getAttribute('[data-square="B5"]','title'),/Destruible/);
  await play('paso-banderas','capture-flags',3);
  assert.equal(await page.locator('.cell.zone').count(),3);
  await page.tap('#open');
  await page.getByText('La última escolta',{exact:true}).tap();
  await tool('kingN'); await cell('B4');
  assert(await page.isDisabled('#export'));
  await cell('B7'); await cell('C7');
  await page.getByLabel('Rey protegido').selectOption('neutral-2');
  await play('ultima-escolta','protect-neutral',2);
  assert.equal(await page.locator('.cell.zone').count(),4);
  for(const width of [800,390]) {
    await page.setViewportSize({width,height:900});
    assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
    await page.screenshot({path:'testing-artifacts/editor-'+width+'.png',fullPage:true});
  }
  assert.deepEqual(errors,[]);
  console.log('PASS editor: touch, validation, export/import, flags, neutral escort and Godot AI');
} finally {
  if(errors.length) console.log(errors);
  await browser.close();
}
