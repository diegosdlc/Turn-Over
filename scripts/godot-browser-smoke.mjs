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
  const gameUrl = process.env.GODOT_SMOKE_URL || 'http://127.0.0.1:8765/Turn-Over/preview/migration-godot/index.html';
  await page.goto(gameUrl);
  await page.waitForFunction(()=>window.turnOverTableLab?.start_menu===true,null,{timeout:90000});
  const menu = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(menu.load_enabled,false);
  await mkdir('testing-artifacts',{recursive:true});
  await page.screenshot({path:'testing-artifacts/godot-main-menu.png'});
  assert.equal(menu.speaker.enabled,false);
  await clickLogical(menu.speaker.points.mute,menu);
  await page.waitForFunction(()=>window.turnOverTableLab?.speaker?.enabled===true);
  let audio = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(audio.speaker.points.up,audio);
  await page.waitForFunction(()=>window.turnOverTableLab?.speaker?.level===4);
  audio = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(audio.speaker.points.down,audio);
  await page.waitForFunction(()=>window.turnOverTableLab?.speaker?.level===3);
  audio = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(audio.speaker.points.mute,audio);
  await page.waitForFunction(()=>window.turnOverTableLab?.speaker?.enabled===false);
  assert.equal(await page.evaluate(()=>window.turnOverTableLab.book_open),false);
  await clickLogical(menu.menu_points.mission,menu);
  await clickLogical(menu.menu_points.load,menu);
  assert.equal(await page.evaluate(()=>window.turnOverTableLab.start_menu),true);
  assert.equal(await page.evaluate(()=>window.turnOverTableLab.book_open),false);
  await clickLogical(menu.book_cover_point,menu);
  await page.waitForFunction(()=>window.turnOverTableLab?.book_open===true && window.turnOverTableLab.book_section==='rules');
  const reading = await page.evaluate(()=>window.turnOverTableLab);
  await page.screenshot({path:'testing-artifacts/godot-main-menu-rules.png'});
  // Reading zoom uses the actual canvas wheel and drag; normal book taps stay active.
  const readingCanvas = await page.locator('canvas').boundingBox();
  const readingCenter = {x:readingCanvas.x+readingCanvas.width/2,y:readingCanvas.y+readingCanvas.height/2};
  await page.mouse.move(readingCenter.x,readingCenter.y);
  for (let i=0;i<3;i++) {
    await page.mouse.wheel(0,-120);
    await page.waitForTimeout(100);
  }
  await page.waitForFunction(()=>window.turnOverTableLab?.book_zoom>1.2 && window.turnOverTableLab.book_open);
  await page.mouse.down();
  await page.mouse.move(readingCenter.x+55,readingCenter.y+25,{steps:5});
  await page.mouse.up();
  await page.waitForFunction(()=>Math.hypot(...window.turnOverTableLab.book_pan)>0.1);
  assert.equal(await page.evaluate(()=>window.turnOverTableLab.book_page),0);
  await page.screenshot({path:'testing-artifacts/godot-reading-zoom.png'});
  for (let i=0;i<7;i++) {
    await page.mouse.wheel(0,120);
    await page.waitForTimeout(75);
  }
  await page.waitForFunction(()=>Math.abs(window.turnOverTableLab?.book_zoom-1)<0.001 && Math.hypot(...window.turnOverTableLab.book_pan)<0.001);
  // Real touch pinch in the notebook (not browser page zoom or gameplay zoom).
  const readingCdp = await page.context().newCDPSession(page);
  await readingCdp.send('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:2});
  const readTouch = (id,x,y) => ({id,x,y});
  await readingCdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[readTouch(0,readingCenter.x-35,readingCenter.y),readTouch(1,readingCenter.x+35,readingCenter.y)]});
  await readingCdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[readTouch(0,readingCenter.x-55,readingCenter.y),readTouch(1,readingCenter.x+55,readingCenter.y)]});
  await readingCdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  await page.waitForFunction(()=>window.turnOverTableLab?.book_zoom>1.15 && window.turnOverTableLab.book_open);
  assert.equal(await page.evaluate(()=>window.turnOverTableLab.book_page),0);
  await readingCdp.send('Emulation.setTouchEmulationEnabled',{enabled:false});
  await readingCdp.detach();
  await page.mouse.move(readingCenter.x,readingCenter.y);
  for (let i=0;i<7;i++) {
    await page.mouse.wheel(0,120);
    await page.waitForTimeout(75);
  }
  await page.waitForFunction(()=>Math.abs(window.turnOverTableLab?.book_zoom-1)<0.001 && Math.hypot(...window.turnOverTableLab.book_pan)<0.001);
  await clickLogical(reading.speaker.points.mute,reading);
  await page.waitForFunction(()=>window.turnOverTableLab?.speaker?.enabled===true && window.turnOverTableLab.book_open===true);
  audio = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(audio.speaker.points.mute,audio);
  await page.waitForFunction(()=>window.turnOverTableLab?.speaker?.enabled===false && window.turnOverTableLab.book_open===true);
  await clickLogical(reading.book_next_point,reading);
  await page.waitForFunction(()=>window.turnOverTableLab?.book_open===true && window.turnOverTableLab.book_page===1);
  const turned = await page.evaluate(()=>window.turnOverTableLab);
  await page.screenshot({path:'testing-artifacts/godot-main-menu-rules-page2.png'});
  // The dense illustrated deployment page must be readable at the new 400% cap.
  const detailAnchor = {
    x:readingCanvas.x+turned.book_next_point[0]*readingCanvas.width/turned.width,
    y:readingCanvas.y+turned.book_next_point[1]*readingCanvas.height/turned.height
  };
  await page.mouse.move(detailAnchor.x,detailAnchor.y);
  for (let i=0;i<12;i++) {
    await page.mouse.wheel(0,-120);
    await page.waitForTimeout(80);
  }
  await page.waitForFunction(()=>Math.abs(window.turnOverTableLab?.book_zoom-4)<0.001 && window.turnOverTableLab.book_page===1);
  await page.screenshot({path:'testing-artifacts/godot-manual-detail-400.png'});
  for (let i=0;i<12;i++) {
    await page.mouse.wheel(0,120);
    await page.waitForTimeout(80);
  }
  await page.waitForFunction(()=>Math.abs(window.turnOverTableLab?.book_zoom-1)<0.001 && Math.hypot(...window.turnOverTableLab.book_pan)<0.001);
  await clickLogical(turned.book_close_point,turned);
  await page.waitForFunction(()=>window.turnOverTableLab?.start_menu===true && window.turnOverTableLab.book_open===false);
  const closed = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(closed.menu_points.new,closed);
  await page.waitForFunction(()=>window.turnOverTableLab?.choosing);
  const firstPicker = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(firstPicker.chosen,-1);
  await page.screenshot({path:'testing-artifacts/godot-faction-picker.png'});
  await clickLogical(firstPicker.back,firstPicker);
  await page.waitForFunction(()=>window.turnOverTableLab?.start_menu && !window.turnOverTableLab.choosing);
  const reopened = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(reopened.load_enabled,false);
  await clickLogical(reopened.menu_points.new,reopened);
  await page.waitForFunction(()=>window.turnOverTableLab?.choosing && window.turnOverTableLab.chosen===-1);
  const picker = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(picker.green,picker);
  await page.waitForFunction(()=>window.turnOverTableLab?.chosen===0);
  const chosen = await page.evaluate(()=>window.turnOverTableLab);
  await page.screenshot({path:'testing-artifacts/godot-faction-detail.png'});
  await clickLogical(chosen.confirm,chosen);
  await page.waitForFunction(()=>window.turnOverTableLab?.ready && window.turnOverTableLab.level_id==='tutorial-00' && window.turnOverTableLab.phase==='deployment',null,{timeout:90000});
  await page.waitForFunction(()=>window.turnOverTableLab?.phase_notice==='deployment');
  await page.screenshot({path:'testing-artifacts/godot-phase-deployment.png'});
  await page.waitForFunction(()=>window.turnOverTableLab?.lesson==='area');
  const opening = await page.evaluate(()=>window.turnOverTableLab);
  await page.waitForTimeout(750);
  await page.screenshot({path:'testing-artifacts/godot-training-deployment.png'});
  await clickLogical([opening.board_rect[0]+12,opening.board_rect[1]+12],opening);
  await page.waitForFunction(()=>window.turnOverTableLab?.lesson==='' && window.turnOverTableLab?.deployment_turn==='player' && window.turnOverTableLab?.deployment_round===1 && window.turnOverTableLab?.ai_enabled===true,null,{timeout:15000});
  const campaign = await page.evaluate(()=>window.turnOverTableLab);
  assert.ok(Object.keys(campaign.reserves).length>0);
  assert.equal(campaign.difficulty,'normal');
  await mkdir('testing-artifacts',{recursive:true});
  await page.screenshot({path:'testing-artifacts/godot-campaign-start.png'});
  // Zoom out, prove the return coin is inert, then open the notebook to enable it.
  const campaignCanvas = await page.locator('canvas').boundingBox();
  await page.mouse.move(campaignCanvas.x+campaignCanvas.width/2,campaignCanvas.y+campaignCanvas.height/2);
  for (let i=0;i<4;i++) {
    await page.mouse.wheel(0,120);
    await page.waitForTimeout(100);
  }
  await page.waitForFunction(()=>window.turnOverTableLab?.zoom<=0.301);
  const overview = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(overview.return_enabled,false);
  await clickLogical(overview.speaker.points.mute,overview);
  await page.waitForFunction(()=>window.turnOverTableLab?.speaker?.enabled===true && window.turnOverTableLab.level_id==='tutorial-00');
  audio = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(audio.speaker.points.mute,audio);
  await page.waitForFunction(()=>window.turnOverTableLab?.speaker?.enabled===false);
  await clickLogical(overview.return_coin,overview);
  await page.waitForTimeout(300);
  assert.equal(await page.evaluate(()=>window.turnOverTableLab?.level_id),'tutorial-00');
  assert.equal(await page.evaluate(()=>window.turnOverTableLab?.return_enabled),false);
  await clickLogical(overview.book_cover_point,overview);
  await page.waitForFunction(()=>window.turnOverTableLab?.book_open===true && window.turnOverTableLab.return_enabled===true);
  const readingCampaign = await page.evaluate(()=>window.turnOverTableLab);
  await page.screenshot({path:'testing-artifacts/godot-campaign-book.png'});
  await clickLogical(readingCampaign.return_coin,readingCampaign);
  await page.waitForFunction(()=>window.turnOverTableLab?.start_menu===true && window.turnOverTableLab.load_enabled===true,null,{timeout:10000});
  const returned = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(returned.menu_points.load,returned);
  await page.waitForFunction(()=>window.turnOverTableLab?.level_id==='tutorial-00' && window.turnOverTableLab.phase==='deployment',null,{timeout:10000});
  const resumedCampaign = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(resumedCampaign.lesson,'');
  assert.equal(resumedCampaign.deployment_round,campaign.deployment_round);
  assert.equal(resumedCampaign.deployment_turn,campaign.deployment_turn);
  assert.deepEqual(Object.keys(resumedCampaign.reserves).sort(),Object.keys(campaign.reserves).sort());
  assert.equal(resumedCampaign.phase_notice,'');
  await clickLogical(resumedCampaign.reserves['player-queen'].point,resumedCampaign);
  await page.waitForFunction(()=>window.turnOverTableLab?.selected==='player-queen');
  await clickLogical(resumedCampaign.points[50],resumedCampaign);
  await page.waitForFunction(()=>window.turnOverTableLab?.lesson==='budget');
  await page.waitForTimeout(1000);
  await clickLogical([resumedCampaign.board_rect[0]+12,resumedCampaign.board_rect[1]+12],resumedCampaign);
  await page.waitForFunction(()=>window.turnOverTableLab?.lesson==='');
  for (let round=1;round<=3;round++) {
    await page.waitForFunction(round=>{
      const s=window.turnOverTableLab;
      return s?.deployment_turn==='player' && s.deployment_round===round && s.coin?.confirmable && s.coin.motion==='rest';
    },round,{timeout:20000});
    const wave=await page.evaluate(()=>window.turnOverTableLab);
    await clickLogical(wave.coin.point,wave);
  }
  await page.waitForFunction(()=>window.turnOverTableLab?.phase_notice==='play',null,{timeout:20000});
  await page.screenshot({path:'testing-artifacts/godot-phase-play.png'});
  await page.waitForFunction(()=>window.turnOverTableLab?.lesson==='movement');
  const playing=await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(playing.turn,'player');
  assert.equal(playing.actions,0);
  assert.equal(playing.phase_notice,'');
  const labUrl = new URL('lab/',gameUrl);
  await page.goto(labUrl.toString());
  await page.waitForFunction(()=>window.turnOverTableLab?.ready && window.turnOverTableLab.objective==='protect-neutral' && window.turnOverTableLab.ai_enabled===true,null,{timeout:90000});
  const mechanicsLab = await page.evaluate(()=>window.turnOverTableLab);
  assert.ok(mechanicsLab.lab_options.includes('Escoltar rey neutral'));
  assert.ok(mechanicsLab.lab_options.includes('Capturar banderas'));
  assert.equal(new URL(page.url()).search,'');
  console.log('PASS: independent mechanics lab opens without URL parameters');
  const fixture = new URL(gameUrl);
  fixture.searchParams.set('qa','synthetic');
  await page.goto(fixture.toString());
  await page.waitForFunction(()=>window.turnOverTableLab?.ready && window.turnOverTableLab.level_id==='godot-rules-lab' && window.turnOverTableLab.pieces===12,null,{timeout:90000});
  assert.equal(await page.evaluate(()=>window.crossOriginIsolated),false);
  assert.equal(await page.evaluate(()=>typeof window.turnOverMigrationSpike), "undefined");
  assert.deepEqual(errors, []);
  console.log("PASS: exported Godot Web opens physical menu and transitions to 3D, no cross-origin isolation");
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
  // Zoom is gesture-only. Reach the overview through the real mouse wheel.
  assert.equal(lab.zoom_overview, undefined);
  assert.equal(lab.zoom_reset, undefined);
  const initialRect = await page.locator('canvas').boundingBox();
  await page.mouse.move(initialRect.x+initialRect.width/2,initialRect.y+initialRect.height/2);
  for (let i=0;i<5;i++) {
    await page.mouse.wheel(0,120);
    await page.waitForTimeout(100);
  }
  await page.waitForFunction(()=>Math.abs(window.turnOverTableLab?.zoom-0.3)<0.001);
  await page.screenshot({path:"testing-artifacts/godot-table-overview.png"});
  // Reload the fixture between independent camera tests; no hidden UI reset.
  async function reloadFixture() {
    await page.reload();
    await page.waitForFunction(()=>window.turnOverTableLab?.ready && window.turnOverTableLab.level_id==='godot-rules-lab' && window.turnOverTableLab.pieces===12 && Math.abs(window.turnOverTableLab.zoom-1)<0.001 && Math.hypot(...window.turnOverTableLab.pan)<0.001,null,{timeout:90000});
  }
  await reloadFixture();
  lab = await page.evaluate(()=>window.turnOverTableLab);
  const rect = await page.locator('canvas').boundingBox();
  const toScreen = (p, state) => ({x:rect.x+p[0]*rect.width/state.width,y:rect.y+p[1]*rect.height/state.height});
  const mid = toScreen([lab.board_rect[0]+lab.board_rect[2]/2,lab.board_rect[1]+lab.board_rect[3]/2],lab);
  await page.mouse.move(mid.x,mid.y);
  await page.mouse.down();
  await page.mouse.move(mid.x+55,mid.y+15,{steps:5});
  await page.mouse.up();
  await page.waitForFunction(()=>Math.hypot(...window.turnOverTableLab.pan)>0.1);
  lab = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(lab.selected,null);
  assert.equal(lab.actions,0);
  await reloadFixture();
  // Chromium CDP sends actual multi-touch events through the Web engine.
  const cdp = await page.context().newCDPSession(page);
  await cdp.send('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:2});
  const touch = (id,x,y) => ({id,x,y});
  await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[touch(0,mid.x-35,mid.y),touch(1,mid.x+35,mid.y)]});
  await cdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[touch(0,mid.x-50,mid.y),touch(1,mid.x+50,mid.y)]});
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  await page.waitForFunction(()=>window.turnOverTableLab.zoom>1.05);
  lab = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(lab.selected,null);
  assert.equal(lab.actions,0);
  await cdp.send('Emulation.setTouchEmulationEnabled',{enabled:false});
  await reloadFixture();
  lab = await page.evaluate(()=>window.turnOverTableLab);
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
  lab = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(lab.attack_menu,false);
  await clickLogical(lab.points[17],lab);
  await page.waitForFunction(()=>window.turnOverTableLab.selected==='e-rook');
  lab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(lab.points[41],lab);
  await page.waitForFunction(()=>window.turnOverTableLab.attack_menu);
  lab = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(lab.actions,1);
  assert.deepEqual(Object.keys(lab.attack_points).sort(),['Capturar','Destruir']);
  assert.ok(lab.attack_points.Capturar[0] < lab.attack_points.Destruir[0]);
  await page.screenshot({path:'testing-artifacts/godot-attack-menu.png'});
  await clickLogical(lab.points[17],lab);
  await page.waitForFunction(()=>!window.turnOverTableLab.attack_menu);
  lab = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(lab.actions,1);
  await clickLogical(lab.points[41],lab);
  await page.waitForFunction(()=>window.turnOverTableLab.attack_menu);
  lab = await page.evaluate(()=>window.turnOverTableLab);
  const button = toScreen(lab.attack_points.Capturar,lab);
  await cdp.send('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:2});
  await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[touch(0,button.x,button.y)]});
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  await page.waitForFunction(()=>!window.turnOverTableLab.attack_menu && window.turnOverTableLab.actions===2);
  await cdp.send('Emulation.setTouchEmulationEnabled',{enabled:false});
  await page.waitForTimeout(350);
  await mkdir('testing-artifacts',{recursive:true});
  await page.screenshot({path:'testing-artifacts/godot-table-3d.png'});
  assert.deepEqual(errors,[]);
  console.log('PASS: 3D table actual canvas selection and legal knight movement');
  // Faction props are exercised via real canvas input, not injected commands.
  lab = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(lab.power.faction,'green');
  assert.equal(lab.power.available,true);
  await clickLogical(lab.power.points[0],lab);
  await page.waitForFunction(()=>window.turnOverTableLab?.actions===0 && window.turnOverTableLab.power.charges===1,null,{timeout:10000});
  await page.waitForTimeout(700);
  await page.screenshot({path:'testing-artifacts/godot-power-kundora.png'});
  const redFixture = new URL(fixture);
  redFixture.searchParams.set('faction','red');
  await page.goto(redFixture.toString());
  await page.waitForFunction(()=>window.turnOverTableLab?.power?.faction==='red' && window.turnOverTableLab.power.points.length===3,null,{timeout:90000});
  lab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(lab.power.points[0],lab);
  await page.waitForFunction(()=>window.turnOverTableLab?.power?.selecting);
  lab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(lab.points[29],lab);
  await page.waitForFunction(()=>window.turnOverTableLab?.power?.charges===2 && window.turnOverTableLab.actions===0,null,{timeout:10000});
  await page.screenshot({path:'testing-artifacts/godot-power-tolias.png'});
  const yellowFixture = new URL(fixture);
  yellowFixture.searchParams.set('faction','yellow');
  await page.goto(yellowFixture.toString());
  await page.waitForFunction(()=>window.turnOverTableLab?.power?.faction==='yellow' && window.turnOverTableLab.power.points.length===1,null,{timeout:90000});
  lab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(lab.power.points[0],lab);
  await page.waitForFunction(()=>window.turnOverTableLab?.power?.remaining===2 && window.turnOverTableLab.power.wings===6 && window.turnOverTableLab.actions===0,null,{timeout:10000});
  await page.screenshot({path:'testing-artifacts/godot-power-yg-gwol-tsung.png'});
  console.log('PASS: faction props, free placement, flyover visual and bounded rewind');
  // Same real 3D combat fixture, but enable the actual production enemy controller.
  const aiUrl = new URL(gameUrl);
  aiUrl.searchParams.set('qa','ai');
  await page.goto(aiUrl.toString());
  await page.waitForFunction(()=>window.turnOverTableLab?.ready && window.turnOverTableLab.level_id==='godot-rules-lab' && window.turnOverTableLab.ai_enabled===true,null,{timeout:90000});
  let aiLab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(aiLab.points[54],aiLab);
  await page.waitForFunction(()=>window.turnOverTableLab?.selected==='p-knight');
  aiLab = await page.evaluate(()=>window.turnOverTableLab);
  await clickLogical(aiLab.points[39],aiLab);
  await page.waitForFunction(()=>window.turnOverTableLab?.actions===1 && window.turnOverTableLab.turn==='enemy',null,{timeout:10000});
  await page.waitForFunction(()=>window.turnOverTableLab?.actions===2 && window.turnOverTableLab.turn==='player',null,{timeout:20000});
  assert.equal(await page.evaluate(()=>window.turnOverTableLab.ai_busy),false);
  await page.screenshot({path:'testing-artifacts/godot-ai-combat.png'});
  assert.deepEqual(errors,[]);
  console.log('PASS: production opponent responds automatically to real canvas move');

  // Real survival deployment. Only use the player's pieces and three coin taps.
  const survivalUrl = new URL(gameUrl);
  survivalUrl.searchParams.set('qa','survival-deployment');
  await page.goto(survivalUrl.toString());
  await page.waitForFunction(()=>window.turnOverTableLab?.phase_notice==='deployment',null,{timeout:90000});
  await page.waitForFunction(()=>window.turnOverTableLab?.phase_notice==='');
  const deployment = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(deployment.ai_enabled,true);
  await clickLogical(deployment.reserves['player-queen'].point,deployment);
  await page.waitForFunction(()=>window.turnOverTableLab?.selected==='player-queen');
  await clickLogical(deployment.points[50],deployment);
  await page.waitForFunction(()=>!window.turnOverTableLab.reserves['player-queen']);
  for (let round=1;round<=3;round++) {
    await page.waitForFunction(round=>{
      const s=window.turnOverTableLab;
      return s.deployment_turn==='player' && s.deployment_round===round && s.coin.confirmable && s.coin.motion==='rest';
    },round,{timeout:20000});
    const wave=await page.evaluate(()=>window.turnOverTableLab);
    await clickLogical(wave.coin.point,wave);
  }
  await page.waitForFunction(()=>window.turnOverTableLab?.phase_notice==='play',null,{timeout:30000});
  await page.waitForFunction(()=>window.turnOverTableLab?.phase_notice==='');
  const combat = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(combat.turn,'player');
  assert.equal(combat.actions,0);
  assert.ok(combat.rounds_remaining>0);
  assert.deepEqual(combat.reserves,{});
  await page.screenshot({path:'testing-artifacts/godot-survival-deployment.png'});
  console.log('PASS: survival AI closes all three deployment waves');

  const finishUrl = new URL(gameUrl);
  finishUrl.searchParams.set('qa','survival');
  await page.goto(finishUrl.toString());
  await page.waitForFunction(()=>window.turnOverTableLab?.rounds_remaining===1,null,{timeout:90000});
  const lastRound = await page.evaluate(()=>window.turnOverTableLab);
  await page.screenshot({path:'testing-artifacts/godot-survival-counter.png'});
  await clickLogical(lastRound.points[50],lastRound);
  await page.waitForFunction(()=>window.turnOverTableLab?.selected==='p-king');
  await clickLogical(lastRound.points[42],lastRound);
  await page.waitForFunction(()=>window.turnOverTableLab?.turn==='enemy');
  assert.equal(lastRound.ai_enabled,true);
  await page.waitForFunction(()=>window.turnOverTableLab?.victory_action,null,{timeout:30000});
  const win = await page.evaluate(()=>window.turnOverTableLab);
  assert.equal(win.rounds_remaining,0);
  await page.screenshot({path:'testing-artifacts/godot-victory.png'});
  await clickLogical(win.victory_action,win);
  await page.waitForFunction(()=>window.turnOverTableLab?.start_menu || window.turnOverTableLab?.phase==='deployment');
  assert.deepEqual(errors,[]);
  console.log('PASS: physical countdown, victory and campaign continuation');
} catch (error) {
  console.log('Last diagnostics:',JSON.stringify(await page.evaluate(()=>({lab:window.turnOverTableLab}))));
  throw error;
} finally {
  await mkdir('testing-artifacts', { recursive: true });
  await page.screenshot({ path: 'testing-artifacts/godot-last-frame.png' }).catch(() => {});
  await browser.close();
}
