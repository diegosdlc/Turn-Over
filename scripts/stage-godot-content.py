"""Stage the canonical root data and existing music for the Godot spike.

Do not edit generated files; rerun before import/export. CSV bytes are preserved
with a .txt suffix to avoid Godot's translation CSV importer.
"""
from pathlib import Path
import shutil

root = Path(__file__).resolve().parents[1]
target = root / "game" / "staged"
target.mkdir(parents=True, exist_ok=True)
sources = {
    "levels.txt": "balance/levels.csv",
    "level-mechanics.txt": "balance/level-mechanics.json",
    "pieces.txt": "balance/pieces.csv",
    "enemy-formations.txt": "balance/enemy-formations.csv",
    "obstacles.txt": "balance/obstacles.csv",
    "ai-profiles.txt": "balance/ai-profiles.csv",
    "player-presets.txt": "balance/player-presets.csv",
    "texts.txt": "locales/texts.csv",
    "book-title.webp": "assets/menu/title-turn-over (20260817071053).webp",
    "music.mp3": "assets/music/magiksolo-pirate-tavern-full-version-167990.mp3",
}
for name, source in sources.items():
    shutil.copyfile(root / source, target / name)
print(f"Staged {len(sources)} canonical inputs in {target}")
