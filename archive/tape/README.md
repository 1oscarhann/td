# THE TAPE (archived)

A found-footage moment from "it's warm down here": a camcorder on a shelf in
zone 2's side room (Z2-7). Press play and you watch ~47 s of first-person 3D
footage through a worn VHS tape: the worker filming himself a few minutes
from now, a rigged 3D Thing wedged in the corridor, the chase, the door, the
fall, the head in the lens. After it, the REC light comes on by itself, the
door creaks, and the Thing comes in.

It was taken out of the game (at the user's request) after Build 0.8, with
its sound finished and part 6 (tests, FPS report, screenshots) not done. It
lives here, outside the Godot project (`night-shift/`), so Godot never
imports it and it isn't in any build.

## What's here

| here | was in the game at |
|---|---|
| `scenes/tape/` | `night-shift/scenes/tape/` (the view, the 3D world, the filmer, the Thing, the sound, the shaders) |
| `scenes/props/camcorder.gd` | `night-shift/scenes/props/` (the prop, play gate, room safety, the aftermath) |
| `tools/` | `night-shift/tools/` (cut_tape_audio.py, gen_tape_audio.py, record_tape.gd, render_tape.gd, render_thing.gd) |
| `audio/tape/` | `night-shift/audio/tape/` (123 files: the cut recordings and the synths) |
| `tests/` | `night-shift/_smoketest/` (local-only tests; that folder isn't in git) |
| `screenshots/` | `screenshots/tape/` (the 0.7 tape's screenshots and contact sheet) |
| `CREDITS-tape.md` | the tape's block in `night-shift/CREDITS.md` |
| `PROGRESS-tape.md` | its sections in `night-shift/PROGRESS.md` (how it's built, every decision, the critiques) |

The hooks it had in the rest of the game were removed in the same commit:
AudioDirector's Tape/TapeMic/TapeMicThing buses, its sound library, the
camcorder beep and tape hiss synths, `thing_breath_fast`; the save flag in
SaveStates; the camcorder in the level data and in `tools/gen_network.py`;
the Wedged Thing's scripted visit (`tape_visit`), its shelf-only search and
the door barring (`TestLevel.bar_room` / `door_barred`, `_portal_ok`); the
F3/F4 lines and the pause guard in `main.gd`.

## Bringing it back

All of the removal is one commit, so bringing it back is one revert:

```bash
git log --oneline --grep "Take THE TAPE out of the game"
```

```bash
git revert <that commit>
```

That moves every file back where it was and restores every hook. Then let
Godot reimport (`--import`) so the 123 sounds and the `class_name`s
(TapeWorld, TapeThing, TapeSound) are picked up again. If the code around it
has moved on a lot by then, the revert may conflict; the table above says
where everything goes.

Parked feedback on its sound (from the user, after the final mix): the
creature is too quiet, the door burst at 30.85 s is weak, and his breathing
still sounds fake (the bigsoundbank sources).
