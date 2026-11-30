import { readFile } from 'node:fs/promises';
import { replayExport } from '../src/core/Replay.js';

try {
  const files=process.argv.slice(2);
  if(!files.length) throw new Error('Usage: npm run replay -- path/to/log.json [more.json]');
  for(const file of files){
    const results=replayExport(await readFile(file,'utf8'));
    console.log(JSON.stringify({file,results},null,2));
    if(!results.length || results.some(r=>r.status!=='verified')) process.exitCode=1;
  }
}catch(error){
  console.error(String(error));
  process.exitCode=2;
}
