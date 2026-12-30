import {pieces, factions, objectives, at, objective, identify, template, example, validate} from './model.js';
import {pack, readDraft} from './packet.js';

const $ = id => document.getElementById(id);
const symbols = {king:'♚', queen:'♛', rook:'♜', bishop:'♝', knight:'♞', pawn:'♟', flag:'⚑'};
const colors = {player:'#185948', enemy:'#a23f29', neutral:'#484675', wall:'#49463a'};
const stages = {base:'Base', evolved:'Evolucionada'};
const directions = {south:'Hacia abajo', north:'Hacia arriba'};
const square = (x,y) => 'ABCDEFGH'[x]+(8-y);
const entries = a => Object.fromEntries(a.map(v=>[v,v]));
const history = [], future = [];
const brush = {faction:'red', facing:'south', evolution_stage:'base'};
const recruit = {piece_type:'pawn', evolution_stage:'base'};
let catalogue, draft, tool='move', chosen, focusId, toastTimer, poll;
const kings = () => draft.mechanics.neutrals.filter(n=>n.pieceType==='king');
const selected = () => kings().find(u=>u.id===focusId) || kings()[0];
const includes = (list,x,y) => list.some(p=>at(p,x,y));
function toast(msg) {
  $('toast').textContent=msg;
  $('toast').hidden=false;
  clearTimeout(toastTimer);
  toastTimer=setTimeout(()=>$('toast').hidden=true,4200);
}
function node(parent,tag,text='',cls='') {
  const el=document.createElement(tag);
  el.textContent=text;
  el.className=cls;
  parent.append(el);
  return el;
}
function button(parent,label,click,cls='') {
  const el=node(parent,'button',label,cls);
  el.type='button';
  el.onclick=click;
  return el;
}
function field(parent,label,value,update,choices=null,type='text') {
  const wrap=node(parent,'label',label);
  const el=node(wrap,choices?'select':type==='textarea'?'textarea':'input');
  if(choices) for(const [key,name] of Object.entries(choices)) el.add(new Option(name,key));
  else if(type==='textarea') {el.rows=4;el.maxLength=900}
  else {el.type=type;if(type==='number') el.step='any'}
  el.value=value;
  el.oninput=()=>update(el.value);
  return el;
}
function edit(action,refresh=true) {
  history.push(structuredClone(draft));
  if(history.length>80) history.shift();
  future.length=0;
  action();
  chosen=null;
  if(refresh) render();
  else status();
}
function resetTools() {
  chosen=null;
  focusId=draft.mechanics.neutralId;
  tool='move';
}
function restore(from,to) {
  if(!from.length) return;
  to.push(draft);
  draft=from.pop();
  resetTools();
  render();
}
function load(data) {
  validate(data,catalogue);
  edit(()=>{draft=data;resetTools()});
}
function status() {
  $('undo').disabled=!history.length;
  $('redo').disabled=!future.length;
  $('title').textContent=draft.level.name;
  $('quota').textContent='Por ronda · '+(+draft.level.point_limit/3 || 0).toLocaleString('es')+' puntos';
  let error='';
  try {validate(draft,catalogue)} catch(e) {error=e.message}
  $('validation').textContent=error || '✓ Listo para probar y exportar';
  $('validation').className=error?'bad':'';
  $('play').disabled=$('export').disabled=!!error;
  $('play').title=$('export').title=error;
  $('hint').textContent=error || hints[tool] || 'Coloca piezas rivales en las filas 7 y 8.';
}
const hints={
  move:'Toca una pieza y después una casilla libre para moverla.',
  erase:'Toca una casilla para quitar la pieza y las zonas que contiene.',
  kingN:'Coloca un rey neutral en las filas 3 a 6 y pinta su destino.',
  goal:'Toca cada casilla para añadirla o quitarla del destino del rey seleccionado.',
  flag:'Coloca banderas en las filas 3 a 6.',
  player:'Toca las casillas de descarga del jugador para marcarlas o desmarcarlas.',
  enemy:'Toca las casillas de descarga del rival para marcarlas o desmarcarlas.',
  mission:'Coloca el rey de misión en las filas 1 y 2.',
  wall:'Coloca obstáculos fijos en casillas vacías.',
  breakable:'Coloca obstáculos que puedan destruirse durante la partida.'
};
function switchObjective(kind) {
  const l=draft.level,m=draft.mechanics;
  delete m.victory;
  delete m.neutralId;
  if(kind!=='capture-flags') {
    m.neutrals=kings();
    m.flagGoals={player:[],enemy:[]};
  }
  resetTools();
  l.victory=kind;
  l.mission_king_x=l.mission_king_y=l.target_row=l.survive_rounds='';
  if(kind==='survive') l.survive_rounds='20';
  if(kind==='escort-king') {l.target_row='0';tool='mission'}
  if(['protect-neutral','capture-flags'].includes(kind)) {
    l.victory='elimination';
    m.victory=kind;
    tool=kind==='capture-flags'?'flag':'kingN';
    if(kind==='protect-neutral') m.neutralId=kings().find(n=>n.goal.kind==='reach')?.id;
  }
}
function nextId(prefix) {
  const taken=new Set([...draft.enemies,...draft.band,...draft.walls,...draft.mechanics.neutrals].map(u=>u.id||u.unit_id||u.obstacle_id));
  let n=1;
  while(taken.has(prefix+'-'+n)) n++;
  return prefix+'-'+n;
}
function occupant(x,y) {
  const l=draft.level;
  if(l.mission_king_x!=='' && +l.mission_king_x===x && +l.mission_king_y===y) return {mission:true,x,y};
  return [...draft.enemies,...draft.walls,...draft.mechanics.neutrals].find(u=>at(u,x,y));
}
function zones(x,y) {
  const out=[];
  for(const [side,list] of Object.entries(draft.mechanics.flagGoals))
    if(includes(list,x,y)) out.push([side,side==='player'?'J':'R']);
  for(const n of kings()) if(includes(n.goal.cells||[],x,y)) out.push(['neutral',n.id.split('-').pop()]);
  if(draft.level.victory==='escort-king' && +draft.level.target_row===y) out.push(['player','♔']);
  return out;
}
function remove(u) {
  const m=draft.mechanics;
  if(u?.mission) draft.level.mission_king_x=draft.level.mission_king_y='';
  if(u?.id===m.neutralId && m.neutralId) delete m.neutralId;
  m.destructibleObstacles=m.destructibleObstacles.filter(id=>id!==u?.obstacle_id);
  for(const list of [draft.enemies,draft.walls,m.neutrals]) if(list.includes(u)) list.splice(list.indexOf(u),1);
}
function toggle(list,x,y) {
  const i=list.findIndex(p=>at(p,x,y));
  if(i<0) list.push({x,y});
  else list.splice(i,1);
}
function paint(x,y) {
  const m=draft.mechanics, l=draft.level, u=occupant(x,y), level_id=l.level_id;
  if(tool==='erase') return edit(()=>{
    remove(u);
    for(const list of [m.flagGoals.player,m.flagGoals.enemy,...kings().map(k=>k.goal.cells||[])])
      if(includes(list,x,y)) toggle(list,x,y);
  });
  if(['goal','player','enemy'].includes(tool)) {
    if(u?.obstacle_id) return toast('Esta casilla está bloqueada.');
    const list=tool==='goal'?selected()?.goal.cells:m.flagGoals[tool];
    if(!list) return toast('Elige un rey neutral con destino.');
    return edit(()=>toggle(list,x,y));
  }
  if(tool==='move' && (u || !chosen)) {
    chosen=u===chosen?null:u;
    if(u?.pieceType==='king') focusId=u.id;
    render();
    return;
  }
  const moving=tool==='move'?chosen:null;
  const kind=moving?(moving.mission?'mission':moving.obstacle_id?'wall':moving.pieceType?'kingN':moving.piece_type):tool;
  if(Object.hasOwn(pieces,kind) && y>1) return toast('El rival se despliega en las filas 7 y 8.');
  if(['kingN','flag'].includes(kind) && (y<2||y>5)) return toast('Coloca neutrales en las filas 3 a 6.');
  if(kind==='mission' && (y<6||u && !u.mission)) return toast('Elige una casilla libre de las filas 1 y 2.');
  if(['wall','breakable'].includes(kind) && (zones(x,y).length || u && !u.obstacle_id))
    return toast('Elige una casilla libre fuera de las zonas.');
  if(u && !(u.obstacle_id && ['wall','breakable'].includes(kind)) && !(u.unit_id && Object.hasOwn(pieces,kind)) && !u.mission)
    return toast('La casilla está ocupada.');
  if(u?.mission && kind!=='mission') return toast('Mueve primero al rey de misión.');
  edit(()=>{
    if(kind==='mission') {l.mission_king_x=String(x); l.mission_king_y=String(y);return}
    if(moving) {
      Object.assign(moving,moving.id?{x,y}:{x:String(x),y:String(y)});
      return;
    }
    remove(u);
    if(kind==='kingN'||kind==='flag') {
      const n={id:nextId('neutral'),pieceType:kind==='flag'?'flag':'king',x,y};
      if(kind==='kingN') {
        focusId=n.id;
        n.goal={kind:'reach',cells:[]};
        if(m.victory==='protect-neutral' && !m.neutralId) m.neutralId=n.id;
        tool='goal';
      }
      m.neutrals.push(n);
    } else if(kind==='wall'||kind==='breakable') {
      const obstacle_id=nextId('wall');
      draft.walls.push({...catalogue.obstacles[0],level_id,obstacle_id,x:String(x),y:String(y)});
      if(kind==='breakable') m.destructibleObstacles.push(obstacle_id);
    } else draft.enemies.push({level_id,unit_id:nextId('enemy'),piece_type:kind,...brush,x:String(x),y:String(y)});
  });
}
function board() {
  $('board').replaceChildren();
  for(let y=0;y<8;y++) for(let x=0;x<8;x++) {
    const u=occupant(x,y), list=zones(x,y);
    const el=button($('board'),'',()=>paint(x,y),'cell'+((x+y)%2?' dark':''));
    el.dataset.square=square(x,y);
    let desc=square(x,y);
    if(list.length) {
      el.classList.add('zone');
      el.style.setProperty('--zone',colors[list[0][0]]);
      node(el,'span',list.map(a=>a[1]).join('·'),'marker');
      desc+=' · '+list.map(([side,tag])=>({player:'Jugador',enemy:'Rival',neutral:'Destino '+tag})[side]).join(', ');
    }
    if(u) {
      let side='enemy', symbol=symbols[u.piece_type], name=pieces[u.piece_type], tag='';
      if(u.mission) {side='player';symbol='♚';name='Rey de misión'}
      else if(u.id) {side='neutral';symbol=symbols[u.pieceType];name=u.pieceType==='flag'?'Bandera':'Rey '+u.id;tag=u.pieceType==='king'?u.id.split('-').pop():''}
      else if(u.obstacle_id) {
        side='wall';
        const breakable=draft.mechanics.destructibleObstacles.includes(u.obstacle_id);
        symbol=breakable?'◩':'■';name=breakable?'Destruible':'Obstáculo';
      } else {
        tag=(u.evolution_stage==='evolved'?'★':'')+(u.facing==='north'?'↑':'');
        name+=' rival · '+(factions[u.faction]||'Como jugador')+' · '+stages[u.evolution_stage];
      }
      if(u===chosen || (tool==='goal' && u===selected())) el.classList.add('chosen');
      el.style.setProperty('--piece',colors[side]);
      node(el,'span',symbol,'unit');
      if(tag) node(el,'span',tag,'tag');
      desc+=' · '+name;
    }
    el.title=desc;
    el.setAttribute('aria-label',desc);
    if(!x) node(el,'i',8-y,'rank');
    if(y===7) node(el,'i','ABCDEFGH'[x],'file');
  }
}
function tools() {
  const panel=$('palette'), options=$('options'), m=draft.mechanics;
  panel.replaceChildren();
  options.replaceChildren();
  function group(label,buttons,css='') {
    if(label) node(panel,'h3',label);
    const grid=node(panel,'div','','grid '+css);
    for(const [key,icon,name] of buttons) {
      const el=button(grid,'',()=>{tool=key;chosen=null;render()});
      el.dataset.tool=key;
      el.setAttribute('aria-pressed',String(tool===key));
      el.setAttribute('aria-label',name);
      node(el,'b',icon);
      node(el,'span',name);
    }
  }
  group('Tablero',[['move','✥','Mover'],['erase','⌫','Borrar'],['wall','■','Obstáculo'],['breakable','◩','Destruible']]);
  group('Rival',Object.entries(pieces).map(([k,label])=>[k,symbols[k],label]),'pieces');
  if(Object.hasOwn(pieces,tool)) {
    field(panel,'Facción rival',brush.faction,v=>brush.faction=v,{...factions,player:'Como jugador'});
    field(panel,'Orientación',brush.facing,v=>brush.facing=v,directions);
    field(panel,'Evolución',brush.evolution_stage,v=>brush.evolution_stage=v,stages);
  }
  if(draft.level.victory==='escort-king') group('Jugador',[['mission','♔','Rey de misión']]);
  group('Neutrales',[['kingN','♚','Rey neutral'],['goal','◎','Destino']]);
  const active=selected();
  if(active) {
    focusId=active.id;
    field(panel,'Editar destino',active.id,v=>{focusId=v;tool='goal';render()},kingOptions(kings()));
    field(panel,'Comportamiento',active.goal.team||'reach',v=>edit(()=>{
      active.goal=v==='reach'?{kind:'reach',cells:[]}:{kind:'flee',team:v};
      tool=v==='reach'?'goal':'move';
    }),{reach:'Ir a la zona',player:'Huir del jugador',enemy:'Huir del rival'});
  }
  if(m.victory==='capture-flags') group('Banderas',[['flag','⚑','Bandera'],['player','J','Descarga J'],['enemy','R','Descarga R']]);
  else button(options,'Activar banderas',()=>edit(()=>switchObjective('capture-flags')));
}
function kingOptions(list) {
  return Object.fromEntries(list.map(n=>[n.id,'Rey '+n.id.slice(8)+' · '+square(n.x,n.y)]));
}
function properties() {
  const panel=$('properties'), l=draft.level, m=draft.mechanics;
  const open=new Set([...panel.querySelectorAll('details[open]')].map(e=>e.firstChild.textContent));
  panel.replaceChildren();
  function section(title) {
    const el=node(panel,'details');
    node(el,'summary',title);
    el.open=open.has(title);
    return el;
  }
  const number=(parent,label,key)=>field(parent,label,l[key],v=>edit(()=>l[key]=v,false),null,'number');
  field(panel,'Nombre',l.name,v=>edit(()=>l.name=v,false)).maxLength=70;
  field(panel,'ID del nivel',l.level_id,v=>edit(()=>identify(draft,v),false)).maxLength=63;
  field(panel,'Objetivo',objective(draft),v=>edit(()=>switchObjective(v)),objectives);
  if(m.victory==='protect-neutral') {
    const targets=kings().filter(n=>n.goal.kind==='reach');
    field(panel,'Rey protegido',m.neutralId||'',v=>edit(()=>{focusId=m.neutralId=v;tool='goal'}),
      {'':'Elige un rey',...kingOptions(targets)});
  }
  if(l.victory==='survive') number(panel,'Rondas de supervivencia','survive_rounds');
  if(l.victory==='escort-king') field(panel,'Fila de destino',l.target_row,v=>edit(()=>l.target_row=v),
    Object.fromEntries(Array.from({length:8},(_,i)=>[i,8-i])));
  const pair=node(panel,'div','','pair');
  number(pair,'Presupuesto','point_limit').step=3;
  number(pair,'Trampas desde','encroachment_start_action').placeholder='Sin trampas';
  node(panel,'small').id='quota';
  node(panel,'small','Las trampas empiezan en la acción indicada. Déjalo vacío para desactivarlas.');
  field(panel,'Facción de prueba',draft.faction,v=>edit(()=>draft.faction=v),factions);
  const powers=section('Poder de facción');
  const current=m.factionPowers?.[draft.faction]||{};
  const updatePower=(key,value)=>edit(()=>{
    m.factionPowers??={}; m.factionPowers[draft.faction]??={};
    m.factionPowers[draft.faction][key]=value;
  },false);
  field(powers,'Habilitado',String(current.enabled!==false),v=>updatePower('enabled',v==='true'),{'true':'Sí','false':'No'});
  const charges=field(powers,'Cargas por batalla',current.charges??({green:2,red:3,yellow:1}[draft.faction]),v=>updatePower('charges',v===''?-1:Number(v)),null,'number');
  charges.min=0; charges.max=10; charges.step=1;
  if(draft.faction==='yellow') {
    const duration=field(powers,'Turnos propios de vuelo',current.duration??2,v=>updatePower('duration',v===''?0:Number(v)),null,'number');
    duration.min=1; duration.max=10; duration.step=1;
  }
  const ai=section('Inteligencia artificial');
  field(ai,'Perfil',l.ai_profile,v=>edit(()=>l.ai_profile=v,false),entries(catalogue['ai-profiles'].map(p=>p.profile_id)));
  number(ai,'Profundidad (1–20)','ai_depth');
  number(ai,'Aleatoriedad (0–1)','ai_randomness');
  number(ai,'Agresividad (0–5)','ai_aggression');
  number(ai,'Espera (ms)','ai_think_delay_ms');
  const band=section('Banda de prueba'), roster={...pieces,special:'Especial de facción'};
  node(band,'small','En campaña se conserva la banda del jugador. ★ indica una pieza evolucionada.');
  for(const u of draft.band) {
    const line=node(band,'div','','line');
    const label=roster[u.piece_type]+(u.evolution_stage==='evolved'?' ★':'');
    node(line,'span',label);
    button(line,'−',()=>edit(()=>draft.band.splice(draft.band.indexOf(u),1))).setAttribute('aria-label','Quitar '+label);
  }
  field(band,'Pieza',recruit.piece_type,v=>recruit.piece_type=v,roster);
  field(band,'Estado',recruit.evolution_stage,v=>recruit.evolution_stage=v,stages);
  button(band,'+ Añadir a la banda',()=>edit(()=>draft.band.push({...recruit,level_id:l.level_id,unit_id:nextId('player'),faction:'player',facing:'north'})),'wide');
  field(section('Carta de misión'),'Mensaje inicial',draft.briefing,v=>edit(()=>draft.briefing=v,false),null,'textarea');
}
function render() {
  tools();
  properties();
  board();
  status();
}
function stop() {
  clearInterval(poll);
  $('test').querySelector('iframe')?.remove();
  $('test').hidden=true;
  $('test').inert=true;
  document.querySelector('main').inert=document.querySelector('header').inert=false;
  delete window.editorSnapshot;
}
function play() {
  stop();
  window.editorSnapshot=JSON.stringify(draft);
  $('testTitle').textContent=draft.level.name;
  $('loading').textContent='Cargando el tablero de Godot…';
  $('test').hidden=$('test').inert=false;
  document.querySelector('main').inert=document.querySelector('header').inert=true;
  const frame=node($('test'),'iframe');
  frame.title='Prueba de nivel';
  frame.src='play.html';
  const start=Date.now();
  poll=setInterval(()=>{
    const w=frame.contentWindow;
    if(w.turnOverEditorError || w.turnOverTableLab?.editor || Date.now()-start>90000) {
      clearInterval(poll);
      $('loading').textContent=w.turnOverEditorError || (w.turnOverTableLab?.editor?'':'Godot tarda en cargar. Puedes reiniciar la prueba.');
    }
  },300);
}
async function init() {
  document.querySelector('header').inert=true;
  const response=await fetch('catalogue.json');
  if(!response.ok) throw Error('Catálogo no disponible');
  catalogue=await response.json();
  draft=example(catalogue,'capture-flags');
  $('undo').onclick=()=>restore(history,future);
  $('redo').onclick=()=>restore(future,history);
  $('new').onclick=()=>load(example(catalogue,'elimination'));
  $('copy').onclick=()=>edit(()=>{
    draft.level.name=draft.level.name.slice(0,62)+' · Copia';
    identify(draft,draft.level.level_id.slice(0,56)+'-copia');
  });
  $('open').onclick=()=>$('library').showModal();
  function item(label,make) {
    button($('templates'),label,()=>{
      try {load(make());$('library').close()} catch(e) {toast(e.message)}
    });
  }
  node($('templates'),'h3','Ejemplos');
  item('Paso de las banderas',()=>example(catalogue,'capture-flags'));
  item('La última escolta',()=>example(catalogue,'protect-neutral'));
  node($('templates'),'h3','Copiar de la campaña');
  for(const l of catalogue.levels.filter(l=>l.kind==='campaign')) item(l.name,()=>template(catalogue,l.level_id));
  $('import').onclick=()=>$('file').click();
  $('file').onchange=async e=>{
    const file=e.target.files[0];
    e.target.value='';
    if(!file) return;
    try {load(await readDraft(file));toast('Nivel importado')} catch(err) {toast('No se pudo importar. '+err.message)}
  };
  $('export').onclick=()=>{
    const a=document.createElement('a');
    a.href=URL.createObjectURL(pack(draft,catalogue));
    a.download=draft.level.level_id+'.zip';
    a.click();
    setTimeout(()=>URL.revokeObjectURL(a.href),30000);
  };
  $('play').onclick=$('retry').onclick=play;
  $('back').onclick=stop;
  render();
  document.querySelector('header').inert=false;
}
init().catch(e=>{console.error(e);$('hint').textContent='No se pudo abrir el editor. '+e.message});
