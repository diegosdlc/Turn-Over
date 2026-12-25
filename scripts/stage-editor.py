"""Publish an editor and a small shell pointing to this exact Godot export."""
import csv
import json
from pathlib import Path
import shutil
import sys

root = Path(__file__).resolve().parents[1]
dest = Path(sys.argv[1])
out = dest / 'editor'
shutil.copytree(root / 'editor', out, dirs_exist_ok=True)
catalogue = {'fields': {}}
for name in ['levels', 'enemy-formations', 'obstacles', 'player-presets', 'ai-profiles', 'pieces']:
    with (root / 'balance' / (name + '.csv')).open(encoding='utf-8-sig', newline='') as f:
        rows = csv.DictReader(f)
        catalogue['fields'][name] = rows.fieldnames
        catalogue[name] = list(rows)
catalogue['mechanics'] = json.loads((root / 'balance/level-mechanics.json').read_text())
(out / 'catalogue.json').write_text(json.dumps(catalogue, ensure_ascii=False), encoding='utf-8')
shell = (dest / 'index.html').read_text(encoding='utf-8')
if shell.count('<head>') != 1:
    raise ValueError('Missing Godot head')
boot = """<head><base href="../"><script>
window.turnOverEditor = true;
try { window.turnOverDraft = window.parent.editorSnapshot || ''; } catch {}
</script>"""
(out / 'play.html').write_text(shell.replace('<head>', boot, 1), encoding='utf-8')
