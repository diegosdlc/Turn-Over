// Small, uncompressed UTF-8 ZIP. Import reads only the editor's draft,
// never extracts arbitrary paths and never decompresses untrusted content.
const encode = value => new TextEncoder().encode(value);
function checksum(bytes) {
  let n = -1;
  for (const byte of bytes) {
    n ^= byte;
    for (let bit = 0; bit < 8; bit++) n = (n >>> 1) ^ (n & 1 ? 0xedb88320 : 0);
  }
  return (n ^ -1) >>> 0;
}
function header(size, signature) {
  const view = new DataView(new ArrayBuffer(size));
  view.setUint32(0, signature, true);
  return view;
}
export function archive(files) {
  const parts = [], directory = [];
  let offset = 0, length = 0;
  for (const [path, text] of Object.entries(files)) {
    const name = encode(path), body = encode(text);
    const local = header(30, 0x04034b50), central = header(46, 0x02014b50);
    local.setUint16(4, 20, true);
    local.setUint16(6, 0x800, true);
    local.setUint16(12, 33, true);
    local.setUint32(14, checksum(body), true);
    local.setUint32(18, body.length, true);
    local.setUint32(22, body.length, true);
    local.setUint16(26, name.length, true);
    central.setUint16(4, 20, true);
    new Uint8Array(central.buffer).set(new Uint8Array(local.buffer, 4), 6);
    central.setUint32(42, offset, true);
    directory.push(central, name);
    parts.push(local, name, body);
    length += 46 + name.length;
    offset += 30 + name.length + body.length;
  }
  const end = header(22, 0x06054b50);
  for (const i of [8, 10]) end.setUint16(i, directory.length / 2, true);
  end.setUint32(12, length, true);
  end.setUint32(16, offset, true);
  return new Blob([...parts, ...directory, end], {type:'application/zip'});
}
export async function readDraft(file) {
  if (file.size > 1048576) throw Error('El archivo supera 1 MB.');
  if (file.name.endsWith('.json')) return JSON.parse(await file.text());
  const view = new DataView(await file.arrayBuffer());
  const u32 = i => view.getUint32(i,true), u16 = i => view.getUint16(i,true);
  const dec = new TextDecoder('utf-8',{fatal:true});
  if (view.byteLength < 52 || u32(0) !== 0x04034b50 || u16(8) !== 0 ||
      u32(view.byteLength - 22) !== 0x06054b50 || dec.decode(new Uint8Array(view.buffer,30,u16(26))) !== 'draft.json')
    throw Error('Usa el ZIP original del editor o su draft.json.');
  const bytes = new Uint8Array(view.buffer,30 + u16(26) + u16(28),u32(18));
  if (checksum(bytes) !== u32(14)) throw Error('El borrador está dañado.');
  return JSON.parse(dec.decode(bytes));
}
const csv = (fields, rows) => [fields,...rows.map(row => fields.map(key => row[key]))]
  .map(row => row.map(v => /[",\n\r]/.test(v) ? '"'+v.replaceAll('"','""')+'"' : v).join(',')).join('\n')+'\n';
export function pack(d,catalogue) {
  const files = {'draft.json':JSON.stringify(d,null,2)+'\n'};
  for (const [name,rows] of Object.entries({levels:[d.level],'enemy-formations':d.enemies,obstacles:d.walls,'player-presets':d.band}))
    files['balance/'+name+'.csv'] = csv(catalogue.fields[name],rows);
  const id = d.level.level_id;
  files['balance/level-mechanics.json'] = JSON.stringify({[id]:d.mechanics},null,2)+'\n';
  if (d.briefing) files['locales/texts.csv'] = csv(['key','description','es','en','context'],[{
    key:'deck.welcome.'+id.replaceAll('-','_'),description:d.level.name,es:d.briefing,en:d.briefing,context:'Misión'
  }]);
  files['LEEME.txt'] = 'Incorpora las filas por level_id y la entrada JSON por clave. Conserva los demás niveles. Enlaza el predecesor y revisa next_level_id. Si hay texto, traduce la columna en. Para reabrir el diseño importa este ZIP o draft.json.';
  return archive(files);
}
