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

Debug builds only: **F2** caption test, **F3** debug overlay (noise rings, zombie vision cones and states), **F4** the Chapter 7 "snap" effect demo (cutscene, anywhere), **F5** quick save, **F7** loud noise at the player, **F9** load latest save.

## Folder structure
```
autoload/      Game, SaveManager, CaptionManager, ChapterManager, Audio, ScreenFX (global singletons)
actors/        player/, zombie/ (+ states/), npc/
chapters/      ChapterScript base + one story script per chapter
cutscenes/     Cutscene class + one scene per cutscene (AnimationPlayer timelines)
common/        reusable bits: state machine, interactable, trigger zone, camera shake, noise bus, JSON utils
data/          chapters.json, speakers.json, dialogue/*.json
world/         world.tscn (the one persistent world), chunk streaming, chunks/, props/
ui/            HUD, captions, title card, main menu, objective marker, debug overlay
art/           placeholder/ tiles.png + tileset.tres + headlight.png (swap in pixel art here)
audio/         placeholder/ generated .wav sounds (swap in real ones, see Audio.SOUNDS)
shaders/       screen_fx.gdshader (greyscale / darken / vignette / flash)
tests/         smoke_test (automated playthrough), screenshots + screenshots_ch1 (dev helpers)
default_bus_layout.tres   audio buses (see Audio below)
```

## How the systems fit
- **One world, streamed in chunks.** `world/chunks/chunk_X_Y.tscn` are 512x512px (32x32 tiles) pieces loaded around the player on a background thread by `ChunkStreamer`. A missing file = empty space. Zombies spawn into `World/Actors` (not the chunk) so chases cross chunk borders; killed zombies are remembered by id (`chunk_0_1/Z1`) and never respawn.
- **Placeholder maps are ASCII.** Each chunk's root has a `layout` string (legend in `world/chunk.gd`) that paints the tile layers, in the editor too. When you hand-paint real tiles, clear `layout` first.
- **3/4 walls.** A `#` cell with no `#` below it shows the brick *front face*; otherwise it's the dark *top*. Only tops (and big obstacles) cast shadows, so lamps light the wall faces in front of them.
- **Noise.** `NoiseBus.emit(tree, pos, radius)` tells every zombie in range. Walls halve the radius. Walk 90px, sprint 200px, sneak 20px, swing 110px.
- **Zombie FSM:** Idle/Wander -> Investigate (noise) -> Chase (seen; brief "notice" beat) -> Attack (red wind-up, dodgeable) -> Search (lost you, looks around) -> Wander. Hit = Stagger, then it hunts you.
- **Captions:** speech only, `SPEAKER: line`, colour per speaker (`data/speakers.json`), length-based timing, queue. Conversations live in `data/dialogue/<file>.json`, played as `"file/conversation"`. Entries: `{speaker,text}`, `{wait}`, `{rename,to}`, `{include}`. Rename at runtime with `CaptionManager.set_speaker_name()` (saved).
- **Chapters:** `data/chapters.json` + a `ChapterScript` per chapter. Start = black title card -> autosave -> script. Scripts must be resumable from flags (a load re-runs `begin()`).
- **Saves:** JSON in `user://saves/` (`autosave.json` at chapter start and at checkpoints, `manual.json` at candles). Dying loads the newest. Project > Open User Data Folder to find them.
- **Cutscenes:** a scene in `cutscenes/` with `cutscene.gd` on the root, an `AnimationPlayer` with an animation called `main`, and `Markers/` (Marker2D positions). Play with `World.play_cutscene(path)` / `ChapterScript.play_cutscene(path)`. While one runs: input locked, HUD hidden, letterbox bars, **every zombie frozen**. The timeline uses:
  - property tracks on the root: `shake`, `greyscale`, `vignette`, `darken`, `letterbox`, `world_volume_db`
  - property tracks on its own children (`Truck:position`, `Holloway:visible`)
  - method tracks calling helpers: `play_conversation`, `hold_for_captions`, `say`, `flash_conversation`, `move_actor(_path)`, `place_actor`, `face_actor`, `actor_call`, `spawn_zombie` / `release_zombie`, `sfx`, `start_loop` / `fade_loop` / `stop_loop`, `kick`, `flash_white`, `camera_focus` / `camera_reset`, `emit_event`
  - **`hold_for_captions()` pauses the timeline until the captions finish**, because caption length depends on the text. `move_actor(..., wait=true)` does the same for walks.
  - Actors are named by id: `"player"`, an Npc's `actor_id` (`"jamie"`), or a child of the cutscene (`"Holloway"`). Npcs remember position/pose (`stand`, `aim`, `down`, `dead`) in the save.
- **Audio:** buses `Master <- World <- (Music, Ambience, SFX)`, plus `Cutscene` and `Echo` (big reverb) straight to Master. "The world goes quiet, only the heartbeat" = turn the World bus down and play the heartbeat on `Cutscene`. Sounds are referenced by name from `Audio.SOUNDS`.
- **ScreenFX** (CanvasLayer 85, under captions): `greyscale`, `darken`, `vignette`, `letterbox`, `flash()`. Captions sit above it, so they keep their colour when the world drains to grey. Scene changes reset it and the audio buses, so a cutscene cut short by a death can't leave the game grey.

## Swapping in pixel art
- Tiles: replace `art/placeholder/tiles.png` keeping the same 16px grid (row 0 = walkable floors, row 1 = solids), or build a new TileSet with the same physics/occlusion/navigation layers.
- Characters: replace the polygons under `Visual` in player/zombie scenes. `PlayerVisual` / `ZombieVisual` are the only scripts that touch visuals.

## Exporting
Add `*.json` to Export > Resources > "Filters to export non-resource files", or dialogue/chapter data will be missing.

## Tests
```bash
godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
```
Plays all of Chapter 1 into Chapter 2 with simulated input: walks out of the flat, the street, fights, saves/loads, the time skip, all three cutscenes, dies in the ambush and checks it reloads at the door, Jamie's death, the Chapter 2 card, the F4 snap effect, then dies again. Exits 0 on success. It deletes your saves.

Screenshots (needs a display, or `xvfb-run`):
```bash
HOLLOWAY_SHOTS=/some/folder godot --path . --fixed-fps 60 res://tests/screenshots_ch1.tscn
```
