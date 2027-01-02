# Audio (Godot)
## Runtime
The active Godot runtime owns one MusicManager and one SFXManager per tabletop. The speaker is the sole music control (mute/resume and five volume steps); the book has no audio player or music toggle. Audio begins with user interaction, retaining the existing initially muted music behavior for browsers. The book's Settings → Credits lists shipped audio and is localized via locales/texts.csv.
The gameplay controller and presentation consume *live* state only; no sounds play during AI search, no audio changes combat state, and reloading a save reconstructs the music/tension without replaying old SFX. No network download at runtime. Missing optional assets are silent; the existing provisional soundtrack remains the fallback.
## Shared score · Ritmo da Vitória
The menu and levels without a dedicated score use `game/audio/music/default/`. Enable the speaker to hear the 7.71 s intro. Entering the first encounter from the menu preserves playback. The 64-bar loop keeps the original tempo changes (roughly 130–134 BPM). Each stereo Vorbis loop decodes to 5,556,583 samples per channel at 48 kHz (115.762 s). Align edits by sample position, not a fixed 132 BPM grid.

The source is a stereo master. Complementary spectral masks reserve some bass and transients for the first warning and more attack and brightness for the fourth closure. Summing all three recovers the edited mix before lossy encoding. The result cues use the closing phrase, a slowed and filtered ending for defeat and a single final hit for a draw. No separate bridge is needed for this shared theme.

## Adding music
Copy original mastered OGG Vorbis files into `game/audio/music/<campaign-level-id>/` (IDs from balance/levels.csv). Use `menu/` for the start screen or `default/` for shared fallback.
- `base_loop.ogg` (required for an adaptive theme): seamless rhythmic loop.
- `intro.ogg`: one-shot introduction, then automatically starts base.
- `tension_01.ogg`: additional stem at the first trap warning.
- `tension_02.ogg`: additional stem after four closed hazard cells (provisional tuning). The second layer requires the first.
- `victory.ogg`, `defeat.ogg`, `draw.ogg`: one-shot musical resolutions. Missing resolution stops the music.
- `transition.ogg`: optional bridge before the new theme intro on a level change.
All looping stems must have identical duration, meter, BPM, alignment, zero loop offset and compatible harmonies. Export stems separately with exact loop boundaries, without trailing silence and with enough headroom for summing. The manager rejects a stem whose duration differs by more than 10 ms and falls back to the available intensity. Intro/bridge/resolution do not loop. The interactive stream automatically advances from intro to base and switches between aligned synchronized mixes at the same playback position, with a short crossfade. Theme transitions are authored musically by the composer. If the menu and first level use the same default theme, the current intro or loop continues without restarting. Music is independent of the scene's animation.
For Web, adaptive graphs explicitly use stream playback rather than the default browser sample path; validate actual gapless/phase alignment and latency on Chrome Android, Safari iOS and desktop using real stems before shipping. The MP3 fallback and one-shot SFX use platform defaults.
## Adding SFX
Store files in `game/audio/sfx/` as `<event>.wav` or `<event>.ogg`, with optional numbered variations `<event>_01.wav` through `_05.wav` (choose one file format per variant). The pool overlaps up to eight sounds, randomly selects variants and slightly varies pitch. Effects are unlocked after user interaction.
| Category | Event IDs |
|---|---|
| Menu | menu_coin, faction_select, speaker |
| Book/cards | book_open, book_close, page_turn, card_open, card_close, card_turn |
| Deployment | piece_select, piece_place, piece_remove, invalid, deployment_start |
| Combat | combat_start, piece_move, capture, destroy, release, evolution, shield, royal_swap |
| Turn | coin_turn, round_counter |
| Hazard | trap_warning, trap_activate |
| Result | victory, defeat, draw, level_transition |
Reserved: obstacle_destroy (bind when destructible obstacles land). Phase, selection, movement, traps, turn, result and evolution are observed from live state diffs; UI-only sounds come from physical interactions.
## Asset selection and credits
Use CC0 where possible for an open-source repository. Candidate packs (not yet included):
- [Kenney Interface Sounds](https://kenney.nl/assets/interface-sounds) — CC0; clicks, paper-like UI cues.
- [Kenney Impact Sounds](https://kenney.nl/assets/impact-sounds) — CC0; physical impacts.
- [Kenney RPG Audio](https://kenney.nl/assets/rpg-audio) — check each pack's license before use.
- [Freesound](https://freesound.org/help/faq/) — search each asset for CC0; CC BY requires specific attribution; avoid NC and unclear licenses.
When importing audio, record original filename, author, source URL, exact license and modifications in the table below, retain license/provenance, and update the book credits in locales/texts.csv (both ES and EN). Do not claim candidate packs have shipped. Do not mix Pixabay's content license with CC0; confirm the existing track's distribution permissions before a public release or replace it with original music.
| File | Credit | Source / license |
|---|---|---|
| assets/music/magiksolo-pirate-tavern-full-version-167990.mp3 | Pirate Tavern (Full Version!), Magiksolo / Artem Hramushkin | [Pixabay](https://pixabay.com/music/main-title-pirate-tavern-full-version-167990/) / Pixabay Content License; provisional legacy asset |
| game/audio/music/default/*.ogg | Ritmo da Vitória — diegorevocs (Suno) | Project owner supplied WhatsApp Audio 2026-11-11 at 21.43.28.mpeg and confirmed permission to publish the edited OGG files in this repository. No independent reuse license specified. Edits described above. |
