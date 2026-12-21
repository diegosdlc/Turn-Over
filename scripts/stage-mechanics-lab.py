"""Add the mechanics lab entry point to a Godot Web export.

The base URL keeps the exported engine and assets in the parent directory.
Pages rewrites it when the same entry is copied to the stable /lab/ URL.
"""
from pathlib import Path
import sys

dest = Path(sys.argv[1])
shell = (dest / "index.html").read_text(encoding="utf-8")
if shell.count("<head>") != 1:
    raise SystemExit("Unexpected Godot HTML shell: expected one <head>")
lab = dest / "lab"
lab.mkdir(exist_ok=True)
(lab / "index.html").write_text(
    shell.replace("<head>", '<head>\n<base href="../">', 1), encoding="utf-8"
)
