# HOLLOWAY

2D top-down zombie game, Godot 4 (GDScript). Built and tested on **Godot 4.5.1**; should work on 4.3+ (needs `TileMapLayer`).

Open `holloway/project.godot` in Godot and press **F5**.

## Controls
| Key | Action |
| --- | --- |
| WASD / arrows | Move (8 directions) |
| Shift (hold) | Sprint: fast, LOUD |
| Ctrl or C (hold) | Sneak: slow, quiet, harder to spot |
| Space / J / left click | Melee |
| E | Interact (talk, rest at a candle to save) |

Debug builds only: **F2** caption test, **F3** debug overlay (noise rings, zombie vision cones and states), **F5** quick save, **F7** loud noise at the player, **F9** load latest save.

## Folder structure
```
autoload/      Game, SaveManager, CaptionManager, ChapterManager (global singletons)
actors/        player/, zombie/ (+ states/), npc/
chapters/      ChapterScript base + one story script per chapter
common/        reusable bits: state machine, interactable, trigger zone, camera shake, noise bus, JSON utils
data/          chapters.json, speakers.json, dialogue/*.json
world/         world.tscn (the one persistent world), chunk streaming, chunks/, props/
ui/            HUD, captions, title card, main menu, objective marker, debug overlay
art/           placeholder/ tiles.png + tileset.tres (swap in pixel art here)
tests/         smoke_test (automated playthrough), screenshots (dev helper)
```
Planned for later phases: `shaders/` (greyscale), `cutscenes/`, `audio/`.

## How the systems fit
- **One world, streamed in chunks.** `world/chunks/chunk_X_Y.tscn` are 512x512px (32x32 tiles) pieces loaded around the player on a background thread by `ChunkStreamer`. A missing file = empty space. Zombies spawn into `World/Actors` (not the chunk) so chases cross chunk borders; killed zombies are remembered by id (`chunk_0_1/Z1`) and never respawn.
- **Placeholder maps are ASCII.** Each chunk's root has a `layout` string (legend in `world/chunk.gd`) that paints the tile layers, in the editor too. When you hand-paint real tiles, clear `layout` first.
- **3/4 walls.** A `#` cell with no `#` below it shows the brick *front face*; otherwise it's the dark *top*. Only tops (and big obstacles) cast shadows, so lamps light the wall faces in front of them.
- **Noise.** `NoiseBus.emit(tree, pos, radius)` tells every zombie in range. Walls halve the radius. Walk 90px, sprint 200px, sneak 20px, swing 110px.
- **Zombie FSM:** Idle/Wander -> Investigate (noise) -> Chase (seen; brief "notice" beat) -> Attack (red wind-up, dodgeable) -> Search (lost you, looks around) -> Wander. Hit = Stagger, then it hunts you.
- **Captions:** speech only, `SPEAKER: line`, colour per speaker (`data/speakers.json`), length-based timing, queue. Conversations live in `data/dialogue/<file>.json`, played as `"file/conversation"`. Entries: `{speaker,text}`, `{wait}`, `{rename,to}`, `{include}`. Rename at runtime with `CaptionManager.set_speaker_name()` (saved).
- **Chapters:** `data/chapters.json` + a `ChapterScript` per chapter. Start = black title card -> autosave -> script. Scripts must be resumable from flags (a load re-runs `begin()`).
- **Saves:** JSON in `user://saves/` (`autosave.json` at chapter start, `manual.json` at candles). Project > Open User Data Folder to find them.

## Swapping in pixel art
- Tiles: replace `art/placeholder/tiles.png` keeping the same 16px grid (row 0 = walkable floors, row 1 = solids), or build a new TileSet with the same physics/occlusion/navigation layers.
- Characters: replace the polygons under `Visual` in player/zombie scenes. `PlayerVisual` / `ZombieVisual` are the only scripts that touch visuals.

## Exporting
Add `*.json` to Export > Resources > "Filters to export non-resource files", or dialogue/chapter data will be missing.

## Tests
```bash
godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
```
Plays the whole Phase 1 slice with simulated input (walks out of the flat, triggers the street, fights, saves, loads, dies) and exits 0 on success. It deletes your saves.
