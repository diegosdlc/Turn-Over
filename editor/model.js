export const pieces = {king:'Rey',queen:'Reina',rook:'Torre',bishop:'Alfil',knight:'Caballo',pawn:'Peón'};
export const factions = {green:'Verde',red:'Roja',yellow:'Amarilla'};
export const objectives = {elimination:'Destrucción','capture-king':'Capturar al rey','escort-king':'Escoltar al rey',survive:'Supervivencia','protect-neutral':'Escoltar neutral','capture-flags':'Capturar banderas'};
export const at = (u,x,y) => +u.x === x && +u.y === y;
export const objective = d => d.mechanics.victory || d.level.victory;
export function identify(d,id) {
  for (const row of [d.level,...d.enemies,...d.walls,...d.band]) row.level_id=id;
  d.level.name_key='';
  d.level.next_level_id='';
  return d;
}
export function template(c,id) {
  const rows = table => structuredClone(c[table].filter(r=>r.level_id===id));
  const d={version:1,faction:'green',briefing:'',level:rows('levels')[0],enemies:rows('enemy-formations'),
    walls:rows('obstacles'),band:rows('player-presets'),mechanics:structuredClone(c.mechanics[id]||{})};
  const m=d.mechanics;
  m.neutrals??=[]; m.destructibleObstacles??=[]; m.flagGoals??={player:[],enemy:[]};
  for (const u of m.neutrals) if (u.goal?.kind==='reach' && !u.goal.cells)
    u.goal={kind:'reach',cells:[{x:u.goal.x,y:u.goal.y}]};
  return identify(d,id+'-copia');
}
export function example(c,kind) {
  const d=template(c,'tutorial-01');
  d.level.name=kind==='capture-flags'?'Paso de las banderas':kind==='protect-neutral'?'La última escolta':'Nueva misión';
  d.level.encroachment_start_action='';
  d.walls=[];
  const m=d.mechanics;
  if(kind==='capture-flags') {
    m.victory=kind;
    m.neutrals=[{id:'neutral-1',pieceType:'flag',x:2,y:3},{id:'neutral-2',pieceType:'flag',x:5,y:4}];
    m.flagGoals={player:[{x:0,y:7},{x:1,y:7}],enemy:[{x:6,y:0},{x:7,y:0}]};
  }
  if(kind==='protect-neutral') {
    m.victory=kind; m.neutralId='neutral-1';
    m.neutrals=[{id:m.neutralId,pieceType:'king',x:3,y:5,goal:{kind:'reach',cells:[{x:0,y:0},{x:1,y:0}]}}];
  }
  return identify(d,kind==='capture-flags'?'paso-banderas':kind==='protect-neutral'?'ultima-escolta':'nueva-mision');
}
export function validate(d,c) {
  const l=d.level,m=d.mechanics;
  const require=(ok,msg)=>{if(!ok) throw Error(msg)};
  const integer=(s,min,max)=>/^\d+$/.test(s) && +s>=min && +s<=max;
  const num=(s,max)=>/^\d+(\.\d+)?$/.test(s) && +s<=max;
  const id=s=>typeof s==='string' && /^[a-z0-9][a-z0-9_-]{0,62}$/.test(s);
  require(d.version===1 && Object.hasOwn(factions,d.faction) && typeof d.briefing==='string' && d.briefing.length<=900,'Formato de borrador incorrecto.');
  require(id(l.level_id) && !c.levels.some(row=>row.level_id===l.level_id),'Usa un ID nuevo con minúsculas, números, guiones o guiones bajos.');
  require(l.name.trim() && l.name.length<=70 && !/^[=+@-]/.test(l.name.trim()),'Revisa el nombre del nivel.');
  require(l.kind==='campaign' && l.next_level_id==='' && l.name_key==='' && ['elimination','escort-king','capture-king','survive'].includes(l.victory),'Misión base incorrecta.');
  if(m.factionPowers!==undefined) {
    require(m.factionPowers && typeof m.factionPowers==='object' && !Array.isArray(m.factionPowers),'Configuración de poderes inválida.');
    for(const [f,p] of Object.entries(m.factionPowers)) {
      require(Object.hasOwn(factions,f) && p && typeof p==='object' && !Array.isArray(p),'Poder de facción inválido.');
      for(const [key,value] of Object.entries(p)) require(
        key==='enabled'?typeof value==='boolean':(['charges','duration'].includes(key)&&Number.isInteger(value)&&integer(value,key==='charges'?0:1,10)),
        'Revisa las cargas y duración del poder.');
    }
  }
  require(!m.victory || (['protect-neutral','capture-flags'].includes(m.victory) && l.victory==='elimination'),'Objetivo incorrecto.');
  require(integer(l.point_limit,3,2147483647) && +l.point_limit%3===0,'El presupuesto debe ser positivo y divisible por tres.');
  require(!l.encroachment_start_action || integer(l.encroachment_start_action,1,2147483647),'Revisa la acción de inicio de las trampas.');
  require(integer(l.ai_depth,1,20) && num(l.ai_randomness,1) && num(l.ai_aggression,5) && integer(l.ai_think_delay_ms,0,10000) &&
    c['ai-profiles'].some(a=>a.profile_id===l.ai_profile),'Revisa los parámetros de IA.');
  for(const [table,rows] of Object.entries({levels:[l],'enemy-formations':d.enemies,obstacles:d.walls,'player-presets':d.band})) {
    require(Array.isArray(rows) && rows.length<=64 && rows.every(r=>r.level_id===l.level_id && c.fields[table].every(k=>typeof r[k]==='string' && r[k].length<256 && !/[\r\n]/.test(r[k]))),'Tabla no válida: '+table);
  }
  const occupied=new Set(), blocked=new Set(), ids=new Set([l.level_id+'-mission-king']);
  function unique(key) {require(id(key) && !ids.has(key),'Identificador de pieza repetido o inválido.');ids.add(key)}
  function occupy(u,min,max) {
    const key=+u.y*8 + +u.x;
    require(integer(u.x,0,7) && integer(u.y,min,max) && !occupied.has(key),'Hay piezas fuera de su zona o superpuestas.');
    occupied.add(key);return key;
  }
  require(d.enemies.some(u=>u.piece_type==='king'),'Coloca un rey rival en las dos filas superiores.');
  let affordable=0;
  for(const list of [d.enemies,d.band]) for(const u of list) {
    unique(u.unit_id);
    const preset=list===d.band, special=preset && u.piece_type==='special' && u.faction==='player';
    require(!u.unit_id.startsWith('neutral-') && (Object.hasOwn(pieces,u.piece_type)||special) && ['north','south'].includes(u.facing) &&
      ['base','evolved'].includes(u.evolution_stage) && (u.faction==='player'||Object.hasOwn(factions,u.faction)),'Pieza de banda incorrecta.');
    if(!preset) occupy(u,0,1);
    else if(+c.pieces.find(p=>p.piece_type===(special?'bishop':u.piece_type))[u.evolution_stage]<=+l.point_limit/3) affordable++;
  }
  require(affordable>=3,'Añade al menos tres piezas asequibles por separado con el cupo de una ronda.');
  for(const w of d.walls) {
    unique(w.obstacle_id);
    require(w.blocking==='true' && w.type==='blocker' && (!w.scale || (num(w.scale,100) && +w.scale>=0.01)) && (!w.y_offset || /^-?\d+(\.\d+)?$/.test(w.y_offset) && Math.abs(+w.y_offset)<=10),'Obstáculo incorrecto.');
    blocked.add(occupy(w,0,7));
  }
  require(Array.isArray(m.destructibleObstacles)&&m.destructibleObstacles.every(k=>d.walls.some(w=>w.obstacle_id===k)),'Obstáculo destruible inexistente.');
  if(l.victory==='survive') require(integer(l.survive_rounds,1,2147483647),'Indica cuántas rondas hay que resistir.');
  if(l.victory==='escort-king') {
    require(integer(l.target_row,0,7) && l.mission_king_y!==l.target_row,'Revisa la fila de destino.');
    occupy({x:l.mission_king_x,y:l.mission_king_y},6,7);
  } else require(!l.mission_king_x && !l.mission_king_y,'Retira al rey de misión.');
  require([...Array(16)].some((_,i)=>!occupied.has(48+i)),'Deja alguna casilla de despliegue libre.');
  function zone(cells,label) {
    require(Array.isArray(cells)&&cells.length>0&&cells.length<=64,'Pinta la zona de '+label+'.');
    const seen=new Set();
    for(const p of cells) {
      const key=p.y*8+p.x;
      require(Number.isInteger(p.x)&&Number.isInteger(p.y)&&integer(p.x,0,7)&&integer(p.y,0,7)&&!seen.has(key)&&!blocked.has(key),'Casilla bloqueada o repetida en la zona de '+label+'.');
      seen.add(key);
    }
    return seen;
  }
  require(Array.isArray(m.neutrals)&&m.neutrals.length<=32,'Lista de neutrales incorrecta.');
  for(const n of m.neutrals) {
    unique(n.id);
    require(n.id.startsWith('neutral-') && Number.isInteger(n.x) && Number.isInteger(n.y),'Neutral inválido.');
    const pos=occupy(n,2,5);
    if(n.pieceType==='flag') {require(m.victory==='capture-flags','Activa Capturar banderas o borra las banderas.');continue}
    require(n.pieceType==='king','Solo se admiten reyes neutrales y banderas.');
    if(n.goal.kind==='reach') require(!zone(n.goal.cells,'destino de '+n.id).has(pos),'El neutral ya está en su destino.');
    else require(n.goal.kind==='flee' && ['player','enemy'].includes(n.goal.team),'Comportamiento neutral incorrecto.');
  }
  if(m.victory==='protect-neutral') require(m.neutrals.some(n=>n.id===m.neutralId && n.goal?.kind==='reach'),'Selecciona un rey neutral con destino para protegerlo.');
  if(m.victory==='capture-flags') {
    require(m.neutrals.some(n=>n.pieceType==='flag'),'Coloca al menos una bandera.');
    const a=zone(m.flagGoals.player,'descarga del jugador'),b=zone(m.flagGoals.enemy,'descarga del rival');
    require(![...a].some(i=>b.has(i)),'Las zonas de descarga deben estar separadas.');
  } else require(m.flagGoals.player.length===0 && m.flagGoals.enemy.length===0,'Retira las zonas de descarga o activa Capturar banderas.');
  require(JSON.stringify(d).length<=131072,'El borrador es demasiado grande.');
}
