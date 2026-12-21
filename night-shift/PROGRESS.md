# it's warm down here: progress log

## Builds
The build number is in the bottom-right corner of the screen (testing only).
A round bumps the number; a bug-fix build of it adds a letter (0.1a, 0.1b...).
It lives in project.godot (`application/config/version`).

| build | what's in it |
|---|---|
| 0.1 | Round 1: zone 2 fairness (spots behind beams, tight doors, door adrenaline, the one-time slow creak) |
| 0.2 | The bottom text revamp: two voices (W and T), the new script |
| 0.3 | Round 2: the flooded section (zone 3b, between C1 and C2) |
| 0.3a | Hotfix: the timed-door softlock, the basement door locks behind you, keybinds, screams |
| 0.4 | Identity + front end: "it's warm down here", boot, title, save/continue, settings, temperature, credits |
| 0.4a | The water is fair: tells, visible rings, 0.6 s warning, first find isn't death, safe spots, 70%+ wading, checkpoints, the rat |
| 0.5 | Zone 4 rebuilt (six rooms inside something alive), the torch takeover, the ending ("it takes the torch"), the credits, after the credits |
| 0.6 | Art pass 2: pixel fonts everywhere, zone 4 fills the frame, zone 4 real art (forms, anatomy, focal features, lit valve and door sprites), the ending close-up redrawn at 1x (five drawings, cuts, banded light), before/after side-by-sides |
| 0.7 | THE TAPE: one found-footage moment in zone 2 (a camcorder in a side room, ~40 s of first-person 3D footage through a VHS shader, the aftermath). Plus two fairness fixes it turned up |
| 0.8 | THE TAPE, REBUILT: the footage is now a found-footage chase. The worker filming himself a few minutes from now, a rigged 3D Thing wedged in the corridor, the run, the door, the fall, the head in the lens |

### Windows exe (Build 0.7)
- **`its-warm-down-here-0.7-windows.zip`** (42 MB): `its_warm_down_here.exe`
  (107 MB, the whole game in one file) and a short README.txt. It's a
  release build, 64-bit, and unsigned, so SmartScreen will ask: More info ->
  Run anyway.
- Release build, so **the zone 4 jump keys (F3 + 1-7) aren't in it**: they're
  debug builds only. F3/F4 overlays and F5/F9/F6 savestates are in.
- **How it was made here (Linux):**
  1. Official Godot 4.4.1 export templates, SHA-512 checked against
     Godot's SHA512-SUMS.
  2. The icon and version info (0.7.0.0, "it's warm down here") are patched
     into the release template with `tools/patch_exe_resources.js`, because
     rcedit is a Windows program.
  3. Exported with the Windows Desktop preset.
- **Checked:**
  - Valid x64 GUI exe; the version info reads back.
  - The packed game boots from the exe (`godot --main-pack
    its_warm_down_here.exe`) with no script errors.
  - CREDITS, CONTROLS, licences and every JSON the game reads by hand are in
    the pack.
  - In-game, Build 0.7 shows in the corner and the tape plays (the 3D scene
    loads).
- **Not checked:** an actual Windows machine. Nothing here can run a Windows
  exe. If it doesn't start on yours, tell me what it does.
- `export_presets.cfg`: the exe version is bumped to 0.7.0.0.

## Test this first: THE TAPE's sound, finished

Play the tape in the side room with headphones, or listen to a recording
(`tools/record_tape.gd` makes one; the command is in its header). What
changed since the half-done sound fix, in short:
- **There was never any clipping.** The "1.28 peak" I measured last time
  was my meter. ffmpeg's mono mixdown added left and right at 0.707 each,
  so everything read ~3 dB hot. Per channel, the real peak is **0.93**, with
  **0 samples over full scale**. The meter's fixed.
- The `Tape` bus gets its own final limiter anyway (ceiling -0.3 dB). The
  hiss and the glitches join after the mic's ceiling, so this guarantees it.
- **The walk was too quiet** (-37 dB RMS, ~20 dB under the loud bits: on
  laptop speakers the first 12 s were nearly nothing). His walking breath
  is up 4 dB, his walking steps 3 dB, the room tone 4 dB, and the
  held-breath leaks 3 dB. The walk now sits at -34. The hits didn't move,
  so the jump into the chase is still there.
- Full numbers and the critique: Build 0.8, part 5, below.

## Next: the menus on the PSX UI pack + the ObsydianX sounds

**The menus** use FREE PSX UI by rohhsa, skin 01 (dark rust), with our words
(you picked "pack art, our words" and Skin01).
- Every menu is on the pack's smear: title, pause, settings, keys, controls,
  credits, the yes / no. `tools/import_psxui.py` wipes the pack's baked words
  off its start screen, crops it to 16:9 (never stretched) and scales it down
  by exactly 3. It also cuts the text-block panel and the "PAUSE" lettering.
  Output: `art/ui/psx/`.
- Our words are drawn the way the pack draws its own (`scenes/ui/psx_ui.gd`,
  `scenes/ui/menu_list.gd`):
  - ">>  new shift" in light grey; the selected item goes white with the
    pack's soft pink-grey halo.
  - Headings are dark capitals on the bright part of the smear ("SETTINGS",
    "CONTROLS", the game's name).
  - Settings look like the pack's options screen: rows in capitals,
    tick-bar sliders for the volumes, "[ ON / OFF ]" choices.
  - The yes / no is "YES  NO" side by side on the pack's text block.
  - Pause: the game dimmed behind, the pack's "PAUSE" lettering, ">>"
    items. Controls and settings from pause are full screens on the smear.
- **The font is Source Sans 3** (Adobe, OFL), the closest free match to the
  pack's lettering, which looks like Myriad. It's tracked tight (-1 px) at
  the big sizes, like the pack, and plain at small sizes; tight small text
  ate the spaces. It's antialiased, unlike the pixel fonts: the pack's
  lettering is soft too.
- **The live crack title scene is gone**, as you OK'd. That took the
  after-ending title with it (his torch on the step). Instead, after the
  ending:
  - the title reads "it's warm in here" with a still cursor;
  - the smear has gone warm;
  - the drone is a broken glitch one.
- Mouse: hover selects, click activates. Click left or right of a slider's
  middle to turn it down or up.

**The sounds** come from ObsydianX's Horror SFX Volume 1 packs (CC BY 4.0,
credited). `tools/import_obsydianx.py` copies only what's used, cut down:
1.5 MB, out of ~300 MB of packs.
- **Title:** a slow, swelling drone (drone 17) under the hum and drips. A
  deep impact as "new shift" / "continue" fades to black.
- **In the game:** two recorded drones over the old synth sub drone, both
  following the tension.
  - The low one (drone 13) comes in at any tension.
  - The high one (drone 19) only past 0.55, i.e. a chase.
  - Both cut out when the Thing sees you (hush) and on death, and swell back.
  - Each is a seamless 45-48 s loop (the end crossfaded over the start).
- **The Thing sees you:** an impact under its own notice sting (4 variants),
  at most once every 20 s, so a chase doesn't turn into a drum solo.
- **Caught:** a deep drum under the death sting.
- **Credits after the ending:** one long ring-mod piano note as they start.
- **F4** shows both drones' levels, how many stings, and the sting cooldown.

**Test:**
- [ ] The title: hover and click everything. The yes / no (new shift over a
  save). Controls, settings, keys, a rebind.
- [ ] Pause in the game: the same, plus restart from checkpoint.
- [ ] Get the Thing to see you: the hit, then the drones coming up in the
  chase (F4 shows the levels).
- [ ] Die once: the drum under the sting.

**Honest critique:**
- **The pack's licence isn't stated.** Its readme just says it's free;
  there's no licence text. Check rohhsa's itch page before you sell this.
  It's credited either way.
- **The menus are prettier but less *ours* than the crack scene was.** That
  scene was the game's own art and had a story beat (the torch on the step).
  The pack's smear is generic PS1 menu art. It fits the PS1 look and reads
  better, but other games will have this exact backdrop.
- **The pack has no "it's warm down here".** The game's name is drawn in the
  pack's heading style, so there's no logo.
- **Antialiased text is new for this game.** Every other screen is pixel
  fonts. The pack's lettering is soft at its native res, so matching it
  meant going soft. If it bugs you, the menus can go back to Pixelify, but
  they won't match the pack.
- **The drones are loud-ish under a chase** (-12 dB at full tension, on top
  of the synth). That's on purpose, but if the creature sounds get buried,
  turn down HIGH_MAX_DB in `autoload/audio_director.gd`.
- **Not used, on purpose:**
  - The violin stingers: too "movie jump scare" for this game.
  - Every glitch stinger: the tape cuts to dead silence at the blue, and a
    stinger there was worse than the silence.
  - The rain, wind and crows: there's no weather and no outside.
  - Most of the 50 glitch drones: one is the broken title drone.
  If you want any of them somewhere specific, say where.
- **Still open from before:** the tape's sound fix (the >1.0 peaks and the
  final level pass) and tape part 6.

## Build 0.8, THE TAPE REBUILT (in progress)

Phased; each part is committed as it lands.

**Newest: part 5, the tape has sound (finished).** Everything the
camcorder's mic heard, in sync with the picture, cut from real recordings.
Play it with headphones:
- the walk (quiet; you hear him breathing);
- 12 s, the taps from the dark; then him holding his breath;
- 18 s, it moves;
- the chase, the door (29.9-31 s), the fall (38.5 s);
- 43-44.5 s, dead silence; then the head.

There's also a recording of the whole tape with sound (`tools/record_tape.gd`
makes it), so you can hear it without playing to the side room.

- [x] **Part 1, remove.**
  - Gone: the old footage, all of it. That's the four clips of your route,
    the billboard creatures, the hidden-things list, the box man and "him
    from behind".
  - Also gone: `art/tape/` (the baked sprites), `tools/bake_tape_sprites.gd`,
    and the camcorder's route/hiding-spot tracking (only the old tape used
    it).
  - The tape is now **one take** down three zone 2 corridors, built in code
    from boxes and cylinders only. Nothing flat in it.
    - C1, where it starts: a side room to check and a dead end past where
      it waits.
    - C2: a heavy fire door he slams.
    - C3: where he falls, with a hose across the floor.
  - The camera's timeline for beats a-f is in. The world's empty for now.
- [x] **Part 2, the filmer: the worker himself, a few minutes from now.**
  - `scenes/tape/tape_filmer.gd`: him in pieces, low-poly boxes in his
    sprite's colours.
    - The camcorder's at his face in his right hand; the torch is in his
      left.
    - His left arm: the polo's long dark sleeve (the sprite's are long), the
      yellow hi-vis stripe round it, the cuff, his hand wrapped round the
      torch. Two-bone IK from his shoulder.
    - The torch **is** the light: the spotlight comes out of its head, so
      wherever his hand swings, the light goes.
    - His chest and his legs and boots, running (a step cycle from how far
      he's gone), seen when the camera swings down at the floor.
  - **When his arm's in frame:** checking the recess door and the side room
    (the hand comes up into frame with the torch), pointing it at the Thing
    while he backs off, flailing in and out while he runs, shoving the door
    shut. The rest of the time it's low beside the camera, out of frame.
  - **The timestamp is tonight's date, 4 min 7 s AFTER your system clock**,
    counting up through the take. Never explained.
- [x] **Part 3, the Thing in 3D** (`scenes/tape/tape_thing.gd`,
  `scenes/tape/thing3d.gdshader`). No sprites: a real skinned mesh on a
  Skeleton3D, built in code.
  - **The rig:** 30 bones. Pelvis, abdomen, chest, two neck bones, the head,
    then 8 limbs of 3 bones each (upper, lower, and a hand or a spike).
  - **The mesh:** ~1,100 vertices, low-poly tubes, joints weighted half and
    half so they bend smoothly. Its parts:
    - a huge hunched body, ribbed, with the knobs of its spine along the top;
    - a thick neck;
    - a tall narrow head: one big yellowed eye with a slit pupil, a heavy
      brow, a wet gash of a mouth with crooked teeth (**replaced in part 3b:
      a man's head, upside down**);
    - two arms with long four-fingered hands and claws;
    - six spider legs ending in spikes of bare bone.
  - **PS1 look:** the vertices snap to a 160x90 grid (it wobbles when it
    moves). The skin is a generated 64 px texture, nearest-filtered: the
    game's Thing palette, mottled, with veins.
  - **Wet:** its own light() gives hard two-band highlights, only on the
    skin's wet patches. In the dark it's mostly glints.
    - It's darker than the palette's flat grey. Under the warm torch, that
      grey read pale and beige, so the skin is tinted down to ~60%.
  - **Wedged:** it's over a metre wide and nearly a metre deep, filling the
    top of the corridor. Its back scrapes the ceiling. The limbs brace in
    pairs:
    - 0/1, arms: hands flat on the walls ahead;
    - 2/3: into the top corners ahead;
    - 4/5: out and back to the walls, the knees up by the ceiling;
    - 6/7: down and back to where the floor meets the walls.
    - Its head hangs low (~1.05 m still, 1.2 m chasing) on the neck.
  - **The gait (IK, a pure function of tape time):**
    - The limbs move in two groups of four, half a stride (1.3 m) apart,
      staggered inside a group, so each landing is a quick ta-ta-ta-tap.
    - Each limb is in the air 30% of a stride.
    - Each plant is where a ray from its root, at that step's mid-stance,
      meets a wall, the floor or the ceiling. It's worked out from the step
      number, so it seeks anywhere.
    - Two-bone IK from the root, the knee or elbow toward a pole. The hand
      lies flat on the wall; a spike drives into it.
    - Plants never land on the door's line.
  - **Still (0-18 s):** at s 5.6, at the fog's edge, every limb planted. Only
    the head moves: a slow drift, plus three jerks at 13.25, 14.9 and 16.75.
  - **The head is always locked on the camera.** Chasing, it swings out
    sideways to keep the camera in its eye. Moving, the body bobs as each
    group lands, sways and rolls.
  - **The track:** still → the lurch at 18-19.25 (5.6 → 9.1 m) → the chase.
    - Gaps to him at the looks back: ~5.4, 4.3, 2.2 m (body to body; its
      head is 1.3 m ahead of its body).
    - Held behind the slammed door: its head never goes past the door.
    - It hits the door at 30.25 (the door jumps), pulls back, then bursts
      through at **30.85**, ducking under the lintel.
    - I moved the burst from 30.65 to 30.85 so it's ~1 s after the slam, as
      you asked. His keys moved with it.
  - **F3:** the TAPE line now ends with
    `thing still/MOVING x m/s s .. (.. m behind him) limbs down n/8`.
- [x] **Part 4, the footage** (a-f, ~46 s then blue).
  - a-d were keyed in parts 1-2. The Thing is now in them:
    - still at the fog's edge while he walks up and freezes;
    - the lurch at 18;
    - looks back 1-3 with it 5.4 → 3.1 → 2.2 m behind him (its head 1.3 m
      nearer than that; at look 3 it fills about half the frame);
    - the slam at 29.88, the thud at 30.25, the burst at 30.85. Its head and
      eye come through the door at ~31.0.
  - **e, he trips (37.9):**
    - The camera's last hand-held frame carries on into a keyed fall: his
      foot catches (a jolt), it pitches down and rolls, flies out of his
      hand, tumbles, hits the floor at 38.55, bounces once, and settles on
      its side by 39.0 (rolled 90°, 9 cm up).
    - It's looking back up the corridor along the floor, a little across
      it.
    - The torch flips out of his other hand and lands off to the side, out
      of shot, shining across in front of the lens. It flickers as it hits.
    - **Him on the floor** (`TapeFilmer.pose_fallen`): face down, his head
      turned, his left arm out toward the camera. The hand is open now (a
      new clawing hand: palm, four fingers that curl, a thumb), the hi-vis
      sleeve in the torch light ~0.45 m from the lens.
    - **The drag, 40.0-41.3:** it has his ankles and pulls him back 2.4 m in
      three yanks. His fingers claw at the floor, and his hand slides off
      the edge of the frame into the dark. Its eye glints behind him.
    - **41.4-42.6:** it comes on over the camera, crouching. One hand
      slams down right by the lens (41.85, cut by the frame's edge), the
      other further in (42.25). The floor jumps under the camera each time.
  - **f, silence (43.0-44.5), then the head:** everything holds still. At
    43.6 its head comes down past the top of the frame and into the lens.
    - Its head turns on its side to match the camera's, so on the tape it's
      the right way up. (Since part 3b, the head is a man's hung upside down,
      so on the tape his face is upside down, his mouth over his eyes.)
    - The eye is ~0.48 m from the lens, dead centre, lit from the side by
      the dropped torch (since part 3b: ~0.36 m, his face filling the
      frame). The auto-focus hunts, then locks.
    - Hold to 46.0, then the VCR's blue.
  - **The tape breaks up** (new `vhs.gdshader` uniforms, driven by
    `TapeWorld.tracking/dropout/gain`):
    - **tracking:** running (and the harder the camera swings), the lines
      drift harder, a second band rips up the frame, blocks of lines tear
      sideways, and the picture hops. It spikes at the slam, the thud, the
      burst, the trip, the landing and its two hands. It goes dead steady in
      the silence.
    - **dropout:** more white streaks with it.
    - **gain (auto-exposure):** on his feet it follows the torch. Pointed at
      a near wall, it stops down; pointed into the dark, it opens up
      (brighter, noisier), lagging ~0.6 s. On the floor it hunts in the
      dark, then stops down when its head is in the light.
    - **The burst:** I gave it only a small glitch (it was a full-screen
      wipe-out in my first try: you'd have missed it come through).
  - **F3:** the TAPE line shows `tracking`, `gain` and the beat ("e: his
    hand dragged out", "e: its limbs past the lens", ...).
  - `tools/render_tape.gd` now renders a warm-up frame first (its first shot
    used to come out with no light).
- [x] **Part 3b, the Thing redesigned** (you: "looks like a spongebob
  character. complete redesign, super scary", then "try again").
  - **Attempt 1** (thrown out): a pale dead face with one bulging eye and an
    orange iris. Still a cartoon.
  - **Attempt 2** (thrown out): a grey corpse face, two black eye holes with
    eyeshine, a dislocated jaw. It read as a skull mask or a sock puppet.
  - **Attempt 3, now: a real man's head, upside down, on the black spider
    body.**
    - **The idea:** the neck goes in under his jaw, so his chin is at the top
      and his crown hangs at the bottom. Realism plus wrongness beats
      monster features.
    - **Size:** a little over life size (×1.25).
    - **The body:** unchanged (starved torso, ribs, guts, the arms and the
      scythe legs).
  - **The head mesh** (`TapeThing._head`, all in code):
    - 36 rings × 37 sides, more of them spent on his face than the back of
      his skull.
    - A real head profile, with his face in relief: nose (ridge, tip,
      wings), brow ridge, sunk sockets, cheekbones, fallen-in cheeks, hollow
      temples, lips, chin.
    - The skin is cut at his mouth: two rings in one place, the lower one on
      the jaw bone.
    - **Eyeballs:** real ones, wide open and staring at the lens. Big dark
      irises, the pupils wide, yellowed bloodshot whites.
    - **Eyelids:** a skin shell over each eyeball with an almond opening,
      the rims red and wet.
    - Ears; ordinary yellow teeth with a couple gone grey; gums; tongue; a
      black throat; one string of spit.
  - **The face texture** (256 px, painted from where things are on a real
    face):
    - grey dead skin, bruised;
    - the blood settled dark into his forehead and scalp (he hangs head
      down);
    - a cropped dark buzz cut, thin eyebrows (under his eyes, the way he
      hangs);
    - dark sockets; the folds from nose to mouth; forehead creases;
      stubble;
    - blue-grey cracked lips, a little torn at the corners;
    - **a nosebleed run the wrong way:** up over his nose and forehead into
      his hair, with a thin string of blood hanging off it;
    - under his jaw, a raw seam where his skin ends and its own black skin
      begins.
    - It builds in ~185 ms when the tape starts.
  - **His jaw:** its own bone, hinged in front of his ears.
    - It swings open further than a jaw can (≈42° at full stretch).
    - The corners of his mouth and his cheeks are half on the jaw, so they
      stretch with it.
    - Still, it hangs slack. Chasing, it gapes with chattering teeth. Into
      the lens, it drops all the way.
  - **The head in the lens, reframed:**
    - His eyes are now ~0.36 m from the lens, a little under centre, so his
      gaping mouth (above them on the tape) is in the frame too.
    - On the tape his face is **upside down**, and it tilts as it holds.
    - The `fin` point is now set from the camera's own axes.
  - **New tool:** `tools/render_thing.gd`. It renders the Thing's head,
    chest or hand at any tape time, distance and angle, through the VHS view
    (`t:target:dist:yaw:pitch`).
  - **~5,100 vertices** in all, up from ~3,600.
  - **Honest critique:**
    - **What works:** the door burst (his upside-down face coming through
      under the black body) and the head in the lens are real horror images
      now. A pale upside-down face in the dark at the look-backs reads
      instantly.
    - **The weak angle:** from three-quarters below, under the torch, his
      skull reads as a big smooth egg. The footage hardly ever shows it from
      there.
    - **The nose:** with side light in the final shot, its shading reads a
      bit like a skull's nose hole.
    - **The open mouth:** from the side, open, it looks a little like a beak
      (the stretched cheeks).
    - **The eyes:** they don't track. They're fixed dead ahead, which is
      where the lens always is.
- [x] **Part 3c, mystery, not entirely seen** (you: "looks too human.
  should be mystery, not entirely seen").
  - **You were right.** The problem wasn't only the face: I'd lit it like a
    portrait. A face you can study under a full torch isn't scary,
    whatever's on it.
  - **The head:** the same upside-down, shaped-like-a-man's head, but
    nothing human is left on it.
    - Black and wet like the body, so the torch only picks out pieces where
      the wet catches: a cheekbone, the edge of a socket, teeth.
    - No hair, brows, lips, ears or eyelids. Two slits for a nose.
    - Sockets twice as deep, more skull (cheekbones, fallen cheeks).
  - **Its eyes:** a black ball deep in each socket whose front throws the
    torch back (eyeshine, yellow-green).
    - A faint glow of their own too (new `glow` uniform in
      `thing3d.gdshader`), so they're two points even in the dark.
  - **Teeth:** too many (15 over 13), thin, crowded, pointed, gone dark.
    The wet runs down its face are dark, not red.
  - **The ending, rebuilt around not seeing it** (`torch_power`):
    - **43.35:** in the silence, the dropped torch stutters and dies to a
      dull glow.
    - The camera's auto-exposure opens right up (grain), and it's too slow
      for what comes next (`GAIN_KEYS`).
    - **43.6-44.5:** in the dark, its head comes down into the lens. All you
      see are the two points of its eyes coming closer.
    - **The flashes:** the torch stutters back on five times, for a few
      frames each (44.12, 44.66, 44.76, 45.28 for ~7 frames, 45.8). Each
      flash shows a piece:
      - the empty corridor;
      - the shape of its head;
      - the jaw dropping, the teeth.
      - Then dark again, just its eyes.
    - The auto-focus hunts again at 45.2.
  - **F3:** the TAPE line shows `torch` (its power). The beat reads "f:
    silence, the torch dies" / "f: the torch dies, the head".
  - **Screenshots:** the shot list now has 18 "the torch dies, its eyes"
    (44.4) and 19 "the head in the lens, a flash" (45.35). Blue is 20.
  - **Honest critique:**
    - **What works:** the dark frames with just its eyes are the scariest
      thing on the tape now. The door burst and look back 3 are a black
      shape with two points in it.
    - **The flash frames:** they still show the whole outline of its head
      for 1-7 frames. That's deliberate (you have to get *something*). If
      it's still too much, shorten the 45.28 flash or drop it.
    - **The look-backs:** its eyes are only 1-2 px there, so on a dim
      screen you may barely see anything. The sound (part 5) has to carry
      those.
- [x] **Part 5, audio** (first pass 348e711; the fix 845fc48 + this). All
  of it is laid out on the footage's own clock
  (`scenes/tape/tape_sound.gd`), so it's the same every time and always in
  sync.
  - **The mic** (AudioDirector's `TapeMic` bus), in the order a cheap
    camcorder does it:
    1. high-pass 100 Hz;
    2. the preamp: a hard clip that only the hits reach (the slam, the
       burst, the fall, the camera hitting the floor square off; breathing
       and steps pass clean);
    3. low-pass 7 kHz (that also takes the fizz off the clip);
    4. EQ: -6 dB of rumble, -3 dB of mud at 320 Hz, +2 dB of bite at 3.2 kHz;
    5. the AGC: a compressor with a slow attack, so a hit's first crack gets
       through, then it ducks and swells back (12 ms attack, 320 ms
       release);
    6. a ceiling at -0.5 dB.
    - The Thing goes through `TapeMicThing` first: duller and roomier the
      further away it is (its low-pass slides 5.2 kHz -> 800 Hz, reverb
      0.06 -> 0.30), and muffled to 520 Hz while it's behind the door.
    - The hiss and the tape breaking up are on `Tape`, after the mic. `Tape`
      has its own final ceiling (-0.3 dB), so nothing the tape plays can
      leave over full scale.
  - **Real recordings now, not synth** (`tools/cut_tape_audio.py`): his
    breathing, his feet, the camera in his hand, the door, the fall, and the
    Thing's limbs, hands and jaw. They're cut and layered from
    bigsoundbank.com sounds (CC0); every number is in the script and in
    CREDITS.md. `tools/gen_tape_audio.py` still synthesises what no
    recording covers: the tape breaking up, his nails, the scuffs, the room
    tone. Both are deterministic.
    - His breaths play in the order he breathed them, one at a time, never
      stacked. The stacking was a lot of why the synth version sounded fake.
    - The Thing's limbs: one heavy, flammed blow per cluster of four (~5 a
      second at a gallop), not twenty clicks a second. As loud as the
      nearest limb is close, capped at -10 dB so they never bury him.
  - **The Thing is otherwise the game's own creature sounds**, through the
    mic:
    - the scrape of its body, as loud as it's fast and close;
    - its breath, as close as its head is;
    - the taps from the dark at 12 s;
    - pieces of growls and gurgles cut to the moment;
    - its hands slammed down by the lens, and its jaw coming down.
  - **His breathing, by what he's doing:**
    - walking: nervous, in through the nose, out shaky;
    - the taps: a catch, held, let out shaking once;
    - **backing away (14.95-18.07): HELD**, a little air leaking out, a
      catch at each of its twitches;
    - it moves: a gasp, then panting;
    - running: panting, **held through each look back** and let out hard
      after it;
    - the door; the trip; winded on the floor; a gasp at each yank; then
      none.
    - **No words, no screams.**
  - **Dead silence 43.0-44.5:** every voice cut and the whole tape bus muted,
    even the hiss. Then its breath right on the mic, the jaw, a gurgle into
    the lens, cut by the blue screen (silent).
  - **Seeks and stalls:** a jump of more than 0.25 s skips cues and never
    fires a backlog. Manual mode (tests, screenshots) builds the cues but
    plays nothing.
  - **Levels, measured from a full recording** (dBFS, (L+R)/2; true peak
    0.93, 0 samples over full scale):

    | stretch | RMS | peak | |
    |---|---|---|---|
    | the walk 0-12 | -33.8 | -13.0 | his breathing up front |
    | the taps 12-15 | -35.4 | -16.8 | |
    | held 15-18 | -38.0 | -17.9 | the quietest thing before the silence |
    | it moves 18-20 | -27.3 | -11.1 | |
    | the chase 20-29 | -29.4 | -10.2 | |
    | the door 29.4-31.2 | -16.3 | -1.0 | |
    | the chase again 31-38 | -27.8 | -5.6 | |
    | the fall 38-39 | -19.1 | -3.4 | |
    | on the floor 39-43 | -20.7 | -0.9 | |
    | silence 43-44.5 | -91 | | dead |
    | the head 44.5-46 | -19.3 | -1.6 | |

    The hits over the second before them: the slam **+16.6 dB**, the thud
    +5.4, the burst +1.8, the camera on the floor +8.7, the slaps +5.5 /
    +4.2, the jaw **+32.5** (out of dead silence).
  - **F3:** the TAPE line's second line: `audio on/SILENT`, voices in use,
    cues fired, his breath state (`nervous` / `caught` / `HELD` / `panting`
    / `the door` / `trip` / `winded` / `dragged` / `gone`), the last cue,
    how far its head is and how muffled it is.
  - **Tests:**
    - `_smoketest/tape_sound_play.gd`, 9/9 pass. Run it under the movie
      writer: headless has no real mixing, so sounds never end there.
      - It plays the whole tape and checks that the silence and the blue
        are really muted, that the voices never run out (9 of 24 at most),
        and that every breath state happens.
      - On close, the buses are put back.
      - The cues: only leaks and catches while he's holding his breath, no
        screams, a step for every stride (63), and a seek fires nothing.
    - `_smoketest/tape_sound_probe.gd`: 316 cues, none missing a file.
  - **Known, for part 6:** the old `tape_test.gd` is from 0.7 and stops at
    the hidden things part 1 removed. Part 6 rewrites it.
  - **Honest critique:**
    - **I still can't hear any of this.** I tuned it from measurements
      (levels per beat, how much each hit stands out, spectrograms). Your
      ears are the real test.
    - **I chased a fake problem for a whole step.** The "overs" were my
      meter, not the game. A dumb mistake; the meter now reads each channel.
    - **The burst is the weakest hit:** +1.8 dB over the second before,
      because the thud and his panting are right on top of it. It reads as
      part of a pile-up, not its own hit. The fix if it bugs you: duck
      everything for ~150 ms just before 30.85.
    - **The slaps** are only 4-5 dB over the yanks and limbs around them.
      The jaw is the tape's real last hit, so I left them.
    - **Library breathing is still library breathing.** "Breathless man
      after exercise" sped up is not a terrified man. It's much better than
      the synth was, but if it still sounds like a guy who just jogged,
      that's the source, not the mix. A real recording of someone actually
      scared, dropped into `audio/tape/` under the same names, replaces it.
    - **It's dynamic on purpose:** the walk sits ~18 dB under the door. On
      laptop speakers the first 18 s will still be quiet. If it's too quiet
      for you, raise the walking breath in `_breathing()` (now -11).
- [ ] Part 6, tests, frame rate, screenshots.

## Earlier: Build 0.7, THE TAPE (the first version, replaced in 0.8)

One found-footage moment, once in the whole game. Everything's in, tested,
and the screenshots are in **screenshots/tape/**.

### How to get to it
1. Play zone 2 up to and through the hiding lesson (the tarp in the hub,
   Z2-4). **The tape won't play before the lesson.** F3 says why.
2. In the hub, the old background door between the lesson's tarp and the
   work light is now **left ajar**. Go through it: that's **Z2-7**, a small
   side room. It's off the main route, but you walk right past it.
3. Inside: a low beam just inside the door, a cupboard round it, and at the
   far end a wall shelf with a camcorder. **Its little flip-out screen
   glows blue.** Walk up, press **E**.

### What to check
- [ ] **The tape**: full screen, through a worn VHS tape.
  - Top left: `PLAY ▶`.
  - Bottom right: **tonight's real date** and a time a few minutes before
    now, both from your system clock.
  - About 41 s of first person, walking **your own route** forward: the
    stairs down, B1, B3's **FUSE BOX >** sign and the boarded panel, Z2-1's
    **ladder**, Z2-3's radio and clock, the door that creaked, the hub's
    tarp, then the side room.
- [ ] **The camera's handheld**: walking bob, slow sway, a jolt on each
  footstep, the auto-focus hunting, glancing left and right.
- [ ] **The sound**: muffled footsteps, slow breathing right behind the
  camera, tape hiss. The game's own sound goes quiet.
- [ ] **The hidden things.** You walked past all of these and never saw
  them. They're flat sprites standing in a 3D world, and that's on purpose.
  Each one is still and never attacks.

  | when (tarp route) | what | on screen for |
  |---|---|---|
  | 7.3 s | a Thing wedged in a ceiling gap in B3, looking down as the camera walks under | 0.5 s (easy to miss) |
  | 21.4 s | arms hanging over the Z2-3 doorway | 3.3 s |
  | 25.3 s | a figure standing inside the tarp you hid in | 1.8 s |
  | 28.6 s | something dead still at the far end of a corridor, at the edge of the fog | 3.4 s |
  | 32.8 s | **him**: the worker at the shelf, back to the camera | 8.4 s (can't miss it) |

  The hide figure goes in **the spot you actually used**:
  - the B1 stairs, the Z2-1 pipe, the Z2-3 pallet, or the Z2-4 tarp
    (the default, the lesson's spot);
  - see `screenshots/tape/variants/`.
- [ ] **The end.**
  - The camera walks into a 3D version of the room you're standing in.
  - The worker is at the shelf: dark polo, yellow hi-vis stripe, dark
    hair, slightly out of focus.
  - The camera walks up right behind him and holds on the back of his head.
  - The breathing stops (39 s). Blue (40 s). It closes itself (41.2 s).
- [ ] **He matches you.** Play it crouched and he's crouched. Play it facing
  left and his head's turned, half looking round. See the critique below
  for why it isn't a literal left-facing.
- [ ] **Esc or E stops it any time.**
  - The pause menu doesn't open over it.
  - The E you pressed play with doesn't count: let go, then press again.
  - Stop early and you miss the end.
- [ ] **The room's safe while it plays.**
  - The Thing can't come in, even when it's hunting you right outside.
  - Its route, wander, follow and come-through logic all skip this room's
    two doors until you close the tape.
- [ ] **After the tape.**
  - Turn round: nothing behind you. The torch shows nothing.
  - **2 s later the camcorder's red REC light comes on by itself**, with a
    tiny beep. Never explained, no voice line.
  - 1.5 s after that, **the door creaks**, slowly. You've got 3 s.
  - The cupboard round the beam is the spot (about 1.5 s away). Hold your
    breath as it passes.
  - It comes in, looks round the shelf, and **goes back out the way it
    came**.
  - Don't hide and it's after you.
- [ ] **Once only.**
  - It saves as watched. Quit and Continue: the camcorder's a dead prop,
    screen dark, nothing to press.
  - (Before the reload it just won't play again.)
- [ ] **Debug overlays.**
  - **F3**: the camcorder line (ready / PLAYING with the clip, focus and
    what's in frame / watched, the aftermath step, REC, the barred doors,
    your trail and the spots you hid in). The Thing's "next" line says
    "then back out the door (the tape)".
  - **F4**: `THE TAPE: not played / PLAYING / watched; after: ...`.

### What it's made of
- **The room** (`tools/gen_network.py`):
  - Z2-7 is built at the far end of the map, so nothing else moved.
  - It's off Z2-4's ajar door (`z24_z27`), which replaces the hub's
    background door.
  - Its shape is the same as the rooms past the lesson: the beam inside the
    door, a cupboard round it, the shelf at the far end.
- **`scenes/props/camcorder.gd`**: the prop, the gate, the trail (which
  sections you walked through, and when), the spots you hid in, the
  aftermath, the save flag, and the dead prop.
- **`scenes/tape/tape_view.gd`**: the player.
  - A 320x180 SubViewport with its own 3D world, stretched full screen
    through `vhs.gdshader`.
  - The VCR's on-screen display (crisp) and the camcorder's burnt-in stamp
    (it goes through the tape).
  - The sound, and the Esc/E handling.
- **`scenes/tape/vhs.gdshader`**: slight fisheye, tracking wobble (each line
  drifts, a band rolls in and out), head-switch noise along the bottom,
  chroma bleed (YIQ, the colour smeared), washed-out colour, grain and
  dropouts, scanlines, a dark lens rim, a tear and roll at each cut, and the
  VCR's blue.
- **`scenes/tape/ps1.gdshader`**: the PS1 look.
  - Vertices snap to a 160x90 grid, so things wobble.
  - Textures are planar, nearest filtered, alpha-cut.
- **`scenes/tape/tape_world.gd`**: the footage. Simple boxes and quads, built
  in code, using the game's own wall, floor, pipe and door textures (nearest
  filtered).
  - Black, with depth fog that eats everything past about 8.6 m.
  - The only light is a weak spot on the camera, plus a tiny fill. A
    camcorder "iris" dims it on close shots.
  - Four clips, in route order:

    | clip | when |
    |---|---|
    | stairs + B1 | 0-5.2 s |
    | B3 | 5.2-11.4 s |
    | Z2-1 | 11.4-17 s |
    | Z2-3 > Z2-4 > the room you're in | 17-41.2 s |

  - Each cut tears.
  - The camera path is keyed per clip, with the bob, sway, step jolts,
    focus hunting and glances on top.
  - The creatures are the game's own sprites as Sprite3D billboards (Doom
    style).
  - The worker is a low-poly box man in his colours.
- **It costs nothing until you press play.**
  - The scripts are `load()`ed at play, not preloaded.
  - Everything is `queue_free`d when it closes: nodes go 758 → 1046 → 757.

### AI changes the tape needed (and one old bug it found)
- **Room safety**: `TestLevel.bar_room` / `door_barred`. While the tape
  plays, `WedgedThing` won't use this room's doors for anything.
- **`tape_visit`**: wherever the Thing is, it's behind the room's door. It
  creaks for 3 s, then comes through.
- **Fix: after the tape it leaves.**
  - First version: it searched the room (±80 px around the shelf), then
    patrolled it. Z2-7 is a tiny dead end, so it paced back and forth over
    the cupboard until your held breath ran out.
  - Measured: **4 of 8 hidden players caught**, with a player who holds
    their breath only while it's in earshot.
  - Now it looks round the shelf only (±24 px, out of the cupboard's
    earshot) for 6-8 s, then goes back out the door at its hurry pace.
  - Measured again: **0 of 20 caught**. The longest stretch in earshot is
    2.3 s, and a held breath lasts 4 s.
- **Fix (old, everywhere): "it stops outside your hiding spot".**
  - That beat (2-6 s, 65% of passes, at most once per 20 s) fired whenever
    its cooldown ran out within 56 px of you.
  - If the cooldown ran out mid-pass, it stopped right on top of you (27 px
    in the trace), inside the 36 px it can hear you breathing at, for up to
    6 s. A held breath lasts 4 s, so you were caught whatever you did.
  - Now it only stops as it **arrives**, 40-56 px out.
  - This touches hiding everywhere, not just the tape. It only removes an
    unwinnable case.

### Tests (all new ones in `_smoketest/`)
- **`tape_test`: PASS, 23 checks.**
  - The gate: before the lesson, after it, and with the Thing in the room.
  - Play: the view, the lock, the silence, the barred doors, no pause menu.
  - Room safety: the Thing hunts you from the hub for the whole tape. It
    never gets in, caught 0.
  - It runs to the end and closes itself.
  - The hidden things are in order, and build up (0.5 s for the first,
    3.4 s for the end, 8.4 s for him).
  - The 3D scene is freed.
  - The aftermath: REC at 1.90 s, the creak at 3.43, through at +3.0. You
    hide and it searches, caught 0.
  - The save flag; it won't replay.
  - Esc at 3 s stops it, then you don't hide and it's after you.
  - The E you pressed play with doesn't stop it; a new press does.
  - After a reload it's a dead prop.
- **`tape_after_test`: PASS.** 12 aftermaths, hidden in the cupboard,
  holding your breath only while it's in earshot. Caught 0 of 12, it left
  every time, longest in earshot 2.3 s.
- **The bot** (`full_run.gd`, `ZONE2_ONLY=1`) now has a tape step: zone 2,
  the lesson, then the ajar door. What it did:
  - at 132 s: found the tape and **pressed play**;
  - sat through all **41.2 s**;
  - went into the cupboard when the REC light came on;
  - **the aftermath: caught 0**;
  - came back out, through the hub.

  Before the fix, the same run was **caught in that cupboard**.
  - The Thing then hangs around the hub, right outside the only door. The
    bot ducked back into the cupboard 4 more times before it got out. Tense,
    not a softlock: it finished zone 2 at 650 s.
  - It also no longer goes back into the room after a death once the tape's
    done.
- **`zone2_fair`**: has the new room. Z2-7 passes the real-Thing checks: it
  can't see you from the doorway or under the beam, the walk is 2.27 s, and
  you get in before it's through, unseen, and it leaves. **It fails the
  ray-count check by 1 px**, like Z2-3 and Z2-6:
  - A scan of every eye height shows that from the doorway, an eye at
    **56 px or lower** sees under the beam to a crouched player (55 px in
    Z2-3).
  - The Thing's real eye never goes below 57-58 px, and the check
    subtracts a 2 px margin, so it fails or passes on how the breathing bob
    lands that run.
  - This is the same flake as before this round (it's in the art-pass
    suite logs too). Z2-7 copies Z2-6's shape, so it has the same 1 px.
  - Not fixed: the beam is tile-sized, and a real eye can't get there.
- **Full suite**: 42 tests (40 + the two new tape tests) plus the zone 4 bot.
  The first run caught **two regressions I'd caused, in the first tape
  commit**. Both are fixed and their tests pass again:
  - **`temperature`: zone 2's cold stopped fading.** The fade runs across
    zone 2's width, and Z2-7 is a zone 2 room built way out past zone 4. So
    "zone 2" suddenly ran to the end of the map, and the whole real zone 2
    read as fully cold: breath fog all the way through.
    - Now Z2-7 is marked `"off": "Z2-4"` in SECTIONS (`gen_network.py`).
    - The fade ignores off-rooms, and an off-room is as cold as the room
      it's off.
  - **`zone4_art`: the canvas no longer reached the camera's edge.** The map
    is wider now, so the camera could pan about 2 tiles past zone 4's
    painted canvas at D6's far wall (black).
    - Now the camera's right edge outside an off-room is where the map used
      to end (the last room + 22, which is exactly the canvas: 26464 px).
    - Inside Z2-7 it gets that room's own stretch.
    - The test now checks against that edge, not the raw map width.
  - After the fixes I reran the touched tests: zone4_art, zone4_paint,
    temperature, tape, ending, takeover, after, flow. **All pass.**
  - Everything else passed first time: hide, lesson, stalker B/C/D,
    door_follow, softlock, savestates, the zone 4 bot and the rest.
  - The only failure left is `zone2_fair`'s 1 px ray flake (above).

### Frame rate (be honest: no real iGPU here)
There's no GPU in this container. The stand-in is **lavapipe** (Mesa's CPU
software Vulkan, 4 cores), Forward+, 1280x720, vsync off. That's far slower
than any real integrated GPU, so treat these as the worst case and the
ratio.

| | fps | median frame | p99 | draw calls |
|---|---|---|---|---|
| the room, no tape | 20-26 | 36-48 ms | 57-72 ms | 156 |
| **the tape playing** | **17.7** | 56 ms | 78 ms | 258 |
| the room, after | 21-23 | 43-46 ms | 51-85 ms | 154 |

- **What the tape adds**:
  - a 320x180 3D scene, about 100 draw calls;
  - one full-screen pass with about 35 texture taps per pixel while the
    focus is soft.
- **On a real iGPU** (UHD 620 class), my estimate is **1-3 ms a frame**. On
  lavapipe it's +8-20 ms, because every pixel of that full-screen pass is
  done on the CPU. **I couldn't measure a real laptop. Please run it on one.**
- **The hitch when you press play**: 123 ms to build the scene, plus 521 ms
  for the first frame (compiling the shaders). Warm, it's 46 + 207 ms. A
  real driver compiles much faster than LLVM-on-CPU, but expect a short
  stall on the press.
- **Freed after**:
  - objects 4370 → 5021 → 4369, nodes 758 → 1046 → 757;
  - textures +0.4 MB (the tape's sprites stay cached);
  - video memory +4 MB (compiled pipelines, kept on purpose so a second
    play wouldn't stall; but there is no second play).

### Screenshots (`screenshots/tape/`)
- **The footage** (640x360 like the game; `raw/` has the 320x180 frames
  before the tape):
  - `01_play_start`, `02_stairs_down`;
  - `03_hidden1_ceiling_thing`;
  - `04_fuse_box`, `05_ladder`, `06_cut_glitch`, `07_radio`;
  - `08_hidden3_arms_over_the_door`;
  - `09_hidden2_figure_in_the_tarp`;
  - `10_hidden4_end_of_the_corridor`;
  - `11_into_the_room`, **`12_him_from_behind`**, `13_blue`.
- **The 2D game**:
  - `2d_01_the_hub_door_ajar`;
  - `2d_02_the_room_dark_the_screen_glowing` (and the `b` close-up);
  - `2d_03_at_the_shelf`;
  - `2d_04_press_play_the_tape_full_screen`;
  - `2d_05_after_nothing_behind_you`;
  - `2d_06_rec_light_on_by_itself` (and the `b` close-up);
  - `2d_07_the_door_creaks`;
  - `2d_08_f3`.
- **`variants/`**:
  - the hide figure in the B1 stairs, the Z2-1 pipe and the Z2-3 pallet;
  - him facing left; him crouched.
- To rebuild them:
  - footage: `tools/render_tape.gd` (needs a display: xvfb + lavapipe works);
  - 2D: `_smoketest/tape_room_shots.gd`.

### The brutal critique
- **The hide figure is almost always in the tarp.** The lesson makes
  everyone hide in it, so "a hiding spot YOU used" is really "the lesson's
  spot" for nearly every player.
  - It still lands, because you remember being in there.
  - It only switches if you hid somewhere earlier on the route (B1 stairs,
    Z2-1, Z2-3).
  - When it's B1, the figure comes **first** (3.5 s), before the ceiling
    Thing. That breaks the "first is easiest to miss" build-up, because the
    tape follows your route order.
- **"A time a few minutes before now" is the real clock.** There's no
  in-game clock, so the stamp is your system time, 3.5 to 6 minutes ago
  (each clip has its own).
  - Play at lunchtime and the tape says **12:20 PM**. It's honest, and it's
    creepier at night, but daytime players get a weaker version.
- **Facing left isn't literal.** The camera comes in through the door
  behind you. If you face left you face the door, so a literal copy would
  show **his face** to the camera, which kills "the back of his head".
  - So he stays turned to the shelf, torso 14° and head 58° round, cheek
    showing, about to look.
  - It's a compromise. The other honest option was to film him from the
    front, which I think is worse.
- **The flat creatures read wrong on tape.** That's the point. But the arms
  sprite is low-res, and at 320x180 the ceiling Thing is basically a dark
  shape in a hole. That's fine for the "easy to miss" one, but don't expect
  detail.
- **The dead-end room after the tape is mean.** The Thing leaves through
  the only door and then hangs around the hub, right outside. The bot spent
  about 2 minutes going back and forth before it got out.
  - For a player that's a real "trapped" feeling, which might be exactly
    right. But it's the one place in zone 2 where hiding works and then you
    still have to get past it at the door.
- **41.2 s, not 40.** The last 8 s are as asked (the room at 32.6 s, the
  breathing stops at 39, blue at 40). The 1.2 s of blue at the end is the
  VCR sitting there.
- **The iGPU number is an estimate.** See above: lavapipe proves it works
  and frees itself, not how fast it is on a laptop.
- **`zone2_fair` still has the 1 px flake.** It was there before, it's not
  a real hole, and it's now in three rooms instead of one or two. Worth
  lowering the beams a few px someday, so the check has real margin.

## Earlier: Build 0.6, art pass 2 (all 5 parts done)

The systems are untouched; this round is only how it looks. All five parts
are in:
- 0-1: the drop-ins and the fonts;
- 2: zone 4 fills the frame;
- 3: zone 4 real art;
- 4: the ending at 1x;
- 5: the before/after and the critique, right below. **Start there.**

### Part 5: before / after (where to look)
- **screenshots/artpass2/side_by_side/**: one image per shot, before on the
  left and after on the right, both at the game's native 640x360 (no
  scaling). `all.png` stacks all 23.
  - The rooms come first (D1-D6, lit; D3 and D6 twice), then the ending,
    start to finish.
  - "Before" is the state the pass started from (zone 4 from before part 2,
    the Build 0.5 ending). "After" is Build 0.6.
  - `10c_at_rest` is new (no before); `13_title_after` didn't change (no
    after).
  - Rebuild them with `python3 tools/artpass2_compare.py`.
- The raw frames are still in `before/` and `after/`.

### Part 5: the brutal critique (the whole pass)
**What actually got better:**
- **The ending, by a mile.** Before:
  - a 4x smear: at 8x the badge was ten texels of mush, and there was no
    name on it to read;
  - the face was a blur with two red dots.

  Now it's five drawings at 1x:
  - a face with an expression and wet eyes;
  - legs swallowed at the boots;
  - all of him grown into the wall;
  - a badge you can read before it goes.

  The light is flat bands off real normals, not dither. That's the biggest
  win of the round.
- **Zone 4 fills the frame (part 2).** Before, every room was a strip of
  flesh with black over it. Now the walls run up out of the frame.
- **Zone 4 has forms (part 3).** The rings, ribs, valves and vessels read as
  anatomy, not as a red noise texture with lines on it.
- **The fonts (part 1).** Crisp pixel text everywhere; the subtitles stopped
  being blurry.

**What's still shit, worst first:**
1. **It's too fucking dark.** Zone 4's post FX sit over everything I
   painted, the ending included, and roughly halve the contrast:
   - vignette 0.78;
   - grain 0.10;
   - desaturate 0.40.

   In the side-by-sides, half of every "after" is near-black and grainy.
   It's one line (`ZONE_FX[4]` in scenes/ui/post_fx.gd). I flagged it in
   parts 3 and 4 and didn't touch it because it's a global system, not art.
   **Fix this before you judge the art.** Grain ~0.04, desaturate ~0.2,
   vignette ~0.6.
2. **Zone 4 is better, but it's not good.** The rooms read as flesh
   wallpaper with a feature stuck on.
   - Every wall uses the same pillow vocabulary at the same scale.
   - The Throat's rings are pale pillars.
   - The valves are brown tree trunks.
   - The Squeeze barely exists on screen.
   - The Ribs room is the only one that's actually good.
3. **The ending's body shot is the weak drawing in the strongest sequence.**
   - He's a thin column in a 640 px frame.
   - The wall's ribs are thorny branches.
   - His torch arm disappears on his dark polo.
   - At 13 s, with the torch under his chin, it reads as campfire-story
     lighting. That's good, by accident.
4. **The style jumps at the dissolve.** The world is a tiny chunky sprite at
   3x; the close-up is a 300 px illustration at 1x. That's what you asked
   for (native res, more drawings) and it's the right call for readability,
   but it's a jump in style, not a zoom. The dissolve and the black hide it.
   They don't fix it.
5. **It looks generated, because it is.** Everything is numpy:
   - slabs, tubes, domes;
   - the same rim lights;
   - outlines that are too even;
   - ribs that come out as sticks unless I fight them.

   The generators get it to a decent base. A human pixel artist painting
   over the five ending drawings (the albedo PNGs; keep the normal maps)
   would get it to "shipped" in a day or two. I can't do that part as well
   as a person can.
6. **The spill is a flashlight disc on flat surfaces** (the badge shot's
   polo). On flesh the relief breaks it up; on cloth it doesn't.
7. **The badge's last cover frames look pasted on.**
8. **The name is a placeholder (SAM).**

**What I'd do next, in order:**
1. Turn zone 4's post FX down (one line, above).
2. Repaint the ending's body shot: a bigger figure, waist-up, and leave the
   legs to the legs shot.
3. Break up zone 4's pillow scale: a few huge masses, more small detail,
   fewer medium lumps.
4. Name him.


### Part 4: the ending at native res (what to look at)
F3, 7 (or play to the end). The first 6 s, in the game's own view, are
unchanged. From the dissolve on:
- **1x, never zoomed.** The close-up is a 640x360 canvas shown 1:1: one
  texel is one screen pixel, the same density as the game. It doesn't zoom;
  it **cuts** between five drawings framed differently:
  - **Legs (6-9.8 s):**
    - his trouser legs and boots, the floor grown up over them with a wet
      lip and tendrils;
    - blood running down his shins into a pool that spreads (4 frames);
    - the light climbs from his boots to his knees.
  - **Body (9.8-14 s):** all of him (~300 px), grown into the wall.
    - Flesh over his shoulders (his left one in deeper than his right), down
      his sides and over his legs. His head is tilted and sagging.
    - His chest is opened, the ribs splayed out of it, the wall's tissue
      knitting in.
    - The wall's own ribs arch out of it into his flanks, with flesh grown
      back over them.
    - His arm comes out of the flesh over his right shoulder and holds the
      torch on himself; the light climbs to his face.
  - **Face (14-20 s):** his head (~200 px).
    - Asymmetric: his left eye lower, a swollen bruise, a cut. Wet eyes with
      a 2 px highlight.
    - 6 eye frames and 4 jaw frames, cut from the same painting, so there
      are no seams.
    - "its" / "warm down here" are unchanged; blood drips from his mouth.
  - **Body again (20-22.5 s):**
    - his hand shakes and opens finger by finger (6 frames);
    - the torch drops and spins (the light goes everywhere, mostly into the
      dark), clatters, then rolls up against his boot and lies pointing up
      at his chest.
  - **Badge (22.5-25 s):** his chest, the badge ~124 px wide.
    - NIGHT SHIFT / NAME: SAM, readable for 0.6 s;
    - then the flesh closes over it from the corner (5 frames), bulging,
      with blood in it.
- **The light.** A `light()` shader on every sprite:
  - N.L off the normal map, times the light's texture, times its energy,
    stepped into 4 flat bands (0, 0.34, 0.68, 1);
  - no 4x4 dither, no gradients;
  - a hard wet highlight where the specular map says wet, only in the top
    two bands.
  The spill has a hot core and a long dim tail: the core is where it's
  aimed, the tail finds the rest of him in the lowest band, and the relief
  breaks up the rings.
- **No puppet strings.** The arm still jerks (it's not his arm any more), from
  the jerk noise, not from wires.
- **Kept:**
  - the shot list and the timing (the cut at 25.0 s);
  - "its" + "warm down here";
  - the drop (let go at 20.8 s, lands at 21.3 s);
  - the heart stops at 24, the silence, the hard cut to the credits.
- **F3:** the ENDING line now reads `shot <name>  1x 640x360 (1 texel = 1
  px)  light: 4 bands, spot <r> px h <height>`, plus the frames in use.

### Part 4: my calls
- **The name on the badge is SAM, a placeholder.** He's never named in the
  game. The card has to say something for "name readable" to mean anything.
  Tell me the name: it's one constant (`BADGE_NAME` in tools/gen_ending.py).
- **Fewer frames, more drawings.** Breath 5, eyes 6, jaw 4, hand 6, badge 5
  (your counts). A run uses 34 distinct frames.
- **The torch lands pointing up at his chest.** A rolling torch wouldn't stop
  like that; this one does, on purpose (it wants him to see). It's ~0.5 s on
  screen before the cut, then it's the light on the badge.

### Part 4: how it's built
- **`tools/ending_paint.py` (new): the painter.**
  - Each shot is a layer of height and material per pixel, built from slabs,
    tubes, domes, folds and ragged blobs.
  - The albedo is flat per material, in three tones (creases dark, rims
    light). The normal map comes from the height; specular is per material.
  - Writes png + _n + _s + a CanvasTexture .tres.
- **`tools/gen_ending.py` (rewritten).** It builds:
  - the five shots, the arm and the pools;
  - the badge card (a 5x7 pixel font for the name), the drop, the lens glow;
  - `layout.json`: positions, pivots, frame counts, the light targets, where
    the drips start.
  It takes ~20 s and is deterministic.
- **`scenes/ending/warm_ending.gd`: the close-up, rebuilt.**
  - One 640x360 SubViewport, a Node2D per shot (one visible at a time).
  - The band shader on every sprite and on the drips.
  - Two lights: the cone from the lens, and the spill where it lands.
  - The arm is a two-bone IK at body scale; the drop is simulated at body
    scale (gravity 1300 px/s^2).
- **Removed art:** badge, head, pool, splat_0-2, torso and wall (Build 0.5's
  4x parts).

### Brutal notes on part 4
- **The body shot is the weakest drawing.** At ~300 px tall in a 640 frame
  he's a thin column in a wall of flesh. The wall's ribs read more like
  thorny branches than ribs. His torch arm is dark on his dark polo and hard
  to follow until it drops. The face and badge shots are much stronger.
- **The spill draws clean ovals on flat cloth.** On flesh the relief breaks
  the bands up; on the badge shot's polo, which is mostly flat, it doesn't.
- **The wall's lobes catch the bands as pointed leaves** in the body shot.
  I rounded them, but it still shows in the dark tail.
- **The face is too clean.** It reads, it's asymmetric and the eyes are wet,
  but the skin is very even and the hair is a bowl. It's closer to a comic
  than to the flesh round it.
- **The badge's last cover frames look pasted on**: a pink blob over the card
  rather than flesh growing in from the polo.
- **In the game, the post FX darken it and grey it.** Zone 4's grain,
  desaturate and vignette still sit over the close-up. Same advice as part 3:
  turn them down, one line.
- **An engine error prints when you F3-jump into zone 4**
  (`texture_remove_from_decal_atlas: Parameter "t" is null`). It's Godot
  freeing a light texture as the level swaps zones, before the ending exists.
  It doesn't break anything, but it's there.

### Part 3: zone 4 real art (what to look at)
F3, then 1-6. Look at the walls with the torch off first (the forms should
read from the ambient alone), then sweep the beam over them.
- **Big forms first.** Every wall is a set of shapes with a lit side, a core
  shadow, a sliver of reflected light on the shadow edge and a cast shadow
  under it, in flat bands. No noise or dither on big surfaces; small lone
  pixels are cleaned out. The normal map comes from the same shapes, so the
  torch slides over the curve instead of lighting a flat picture.
- **Colour:** dark wine, maroon and bruise purple. Bright pink only where
  tissue is thin and backlit (the valve tips, a few membranes): 0.09% of the
  canvas. The white cotton-blob spots are gone (the test counts them: 0).
- **The Threshold (D1):** the brick room you came in by, and the flesh
  coming over it in pillows. The doorway frame is painted with the tissue
  growing round it; **the door you came through is a lit 8-frame sprite now
  that swallows shut** (flat sheets of tissue closing over it, then a pucker)
  once you're 2 tiles past it. The pipe runs into a lump; the cable sinks.
- **The Throat (D2):** C-shaped cartilage rings, bowing with the tube,
  irregular spacing (64-104 px) and thickness, low contrast, mucosa sagging
  in pillows between them, muscle bundles staggered along the floor band.
  Vessels pass under the rings. **Focal: a fire extinguisher off the shop
  wall**, half swallowed: the wall swells round it, its lips cover its foot,
  its hose turns into a vein.
- **The Ribs (D3):** thick yellowish bone bands, rounded cross-section,
  varying thickness, striated muscle between the close ones, tissue patches
  growing over the bone, vessels in the grooves. **Focal: the rib arch**, a
  huge one across the path, cracked at two thirds with the broken piece
  offset, muscle knitting the crack, a sleeve of tissue swallowing its left
  foot. The swallowed back-wall door is further on.
- **The Valves (D4):** muscle wall, a fat sphincter band at each valve with
  short fibre bundles across it. **The valves are a lit 6-frame sprite**
  (lobes from the ceiling and floor meeting a bit below the middle, puckered
  near the tips, a thin pink edge where they're thin), the frame picked from
  how open the valve is. The ladder's going in at the far end.
- **The Squeeze (D5):** wet rugae folds in lanes with bridges between them,
  one vein; the crisps packet and the can half sunk.
- **The Warm Room (D6):** half the vessels it had, and 4 big trunks (veins
  dark blue-purple, arteries deep crimson), each with one or two fat
  branches, sinking under the tissue and coming back up, a 1 px wet line on
  the lit side only. **Focal: the 37 gauge, sunk** (it was already there:
  the temperature gauges read 4, 11, 19, 28, 37 in order), with three
  vessels converging on the swelling it's sunk in and the fuse box going
  under a vein. Its lip is repainted in the zone's palette; the 37 still
  reads.
- The runtime overlays (the heartbeat swell on the big vessels) are restyled
  to match: the swell is the vessel's own colour, not a red glow, with the
  same one-sided wet line.
- F3's zone 4 ART line now ends `focal: <this room's feature>, door frame
  N/7, valve frames a,b,c,d,e`.

### Part 3: my call, a sunk extinguisher in the Throat, not a gauge
You asked for a sunk gauge as a focal feature. There's already one: the
temperature system puts a gauge in each zone and the last one, in the Warm
Room, reads 37 and is already sunk into the wall. Adding a second gauge in
the Throat would break the 4 / 11 / 19 / 28 / 37 count (you'd read a gauge
that isn't the next number, and the whole point of the count is that it only
goes up). So the 37 gauge is the Warm Room's focal feature, and the Throat
gets a fire extinguisher off the shop wall instead: something you walked
past in zone 1, swallowed. Same idea, no broken system.

### Part 3: how it's built
- tools/flesh_forms.py (new): the forms engine. Every shape is a height
  field in pixels: tubes with a real round cross-section (ribs, rings,
  vessels), pillows (round masses, curved creases between them), the tube
  wall's concave curve. One key light from the upper left; the N·L value is
  cut into 4 bands per material (core shadow, shadow, mid, lit) plus a
  hand-placed highlight; reflected light only on steep rims facing the
  bounce; cast shadows marched along the light through the height field;
  cavity darkening in the creases. Materials: mucosa, cartilage, bone,
  muscle, rugae, vein, artery, deep, bruise, nerve, fat, metal, rubber.
- tools/flesh_rooms.py (new): one painter per room (the anatomy and its
  focal feature), and the swallowed props as small pixel sprites (the
  extinguisher, the door frame, the ladder, the crisps, the fuse box) with
  lips of tissue over their bottoms.
- tools/gen_flesh.py runs them per room, paints the deep tissue with the same
  engine (big cushions, a medium layer, faint sinking veins), writes the
  valve and door sheets and zone4_sprites.json (their sizes), and writes
  each room's big vessels with their kind (vein/artery) for the heartbeat.
- The rooms are painted 1.45x brighter than the body round them: at zone 4's
  ambient they read as hollows and the body as mass.
- zone4_life.gd: the vector-drawn swallowed props, the valve "eyes" and the
  grey fuse box are gone (the canvas has them); the door and the valves are
  Sprite2Ds whose frame follows the system; the mucus strands in the tall
  rooms are shorter (84-108 px, were floor to ceiling).

### Brutal notes on part 3
- **It's still dark, and the screen's grainy.** Zone 4's darkness (~0.34) and
  its post FX (grain 0.10, desaturate 0.40, vignette 0.78) sit on top of the
  pixel art: the grain puts noise back on the surfaces I just took the noise
  off, and the desaturate greys the bone. Those are global systems, so I
  didn't touch them in an art pass. My advice: drop zone 4's grain to ~0.04
  and its desaturate to ~0.2. One line in post_fx.gd (ZONE_FX[4]); say the
  word.
- **The ribs are the brightest thing in the zone.** In the first render lit
  bone read cream, nearly white under the desaturate; I made the bone darker
  and yellower and they read as dirty yellow bone now, but they still pop
  more than anything else in zone 4. It's the focal room, so I left it.
- **The striated muscle between the close ribs reads as horizontal blinds.**
  It's the right anatomy and the wrong read at this size.
- **The Throat's rings read a bit like pale pillars** from the far side of
  the room; they only bow when you're near them.
- **The valves look like pillars of meat** when they're shut. They're a big
  improvement on the 224 px eyes, but the lobes are too uniform: every valve
  is the same sheet.
- **The Valves room's wall is the weakest one**: the muscle cushions are a
  bit too regular and read like a stone wall in places.
- **The Squeeze barely reads** at all: an 80 px slot, mostly the deep tissue,
  and the rugae are dark. It's the tight room on purpose, but there's not
  much to look at.
- The pillows everywhere are a bit samey in size. A few more really big
  masses and fewer medium ones would read better.

### Part 2: zone 4 fills the frame (what to look at)
F3, then 1-6 jumps to each zone 4 room. In each one:
- **The room fills the screen.** The Throat and the Valves are 224 px tall
  (were 64 and 96), the Warm Room 256 (was 176), the Threshold 144 (was 80).
  The Ribs were already 256. The Squeeze stays 80, see below.
- **No rock, no black slab.** Everything that isn't room is deep tissue:
  dark wine folds layered round the hollows (an organ's wall is layered
  round its hollow), bent about so they don't read as contour lines, thin
  near-black creases, bruise purple in broad patches, a few faint vessels
  sinking in and out of it.
- **No rectangles.** Ceilings sag in lobes, corners are rounded, the floor
  line sinks 0-2 px under your feet in places, the cut edge has a wet rolled
  lip, and the back wall goes dark towards the edge in ragged bands instead
  of stopping at a line.
- **The Threshold is the one place with straight lines left**, on purpose:
  its brick and the rock left of it are the real tiles (copied into the
  painting tile for tile), and the flesh grows over them from the right with
  a rolled edge. Walk back to F3's far end and look right: the rock is the
  same rock, no seam.
- **The torch beam is bigger in zone 4**: 200 px and 48 degrees (was 120 and
  40), hot spot widened with it. Point it at a ceiling: it lights the wet lip
  and a few px in, then stops, along the curve. (Before, it stopped at the
  tile grid: a lit stair-step inside the tissue.)
- **No breathing zoom.** The camera used to zoom 1 +- 0.01 with the breath:
  every frame in zone 4 at an in-between zoom, the pixels swimming. Gone; the
  warp shader still breathes the view. (The Tunnel's squeeze and the Warm
  Room's takeover still zoom in: those are systems.)
- F3's zone 4 line now ends with `ART: beam 200px 48 deg, edge occluders 9,
  canvas D2 1344x368 at 20416,0, room 224px tall`.

### Part 2: my call, taller rooms, not a 2x zoom
You gave me the choice. **Taller rooms.** Why:
- A 2x zoom in the narrow rooms makes the Throat 128 px of a 360 px screen:
  still a slot, just a fatter one. It doesn't fill anything.
- 2x means two pixel densities in one zone (1 px = 2 px in some rooms, 1 in
  the others) and a cut every time you cross a room join. Mixed pixel density
  is exactly what you hated about the old ending close-up. I'm not putting it
  in the corridor too.
- A 2x camera sees 320x180 of the world: half the warning distance for the
  Thing in the Squeeze, the arms in the Ribs, the folds ahead. That's a
  gameplay change wearing an art costume.
- Taller rooms are only a ceiling change: floors, x positions, the bot route,
  every trigger, checkpoint and valve stay where they were. The level
  generator's diff touches zone 4's columns and nothing else.

**The Squeeze stays 80 px tall. That's a decision, not a miss.** The folds
pressing down to your head, the crawl under them and the Thing wedging in
behind you all need a tight passage, and the name says it. The deep tissue
round it fills the other three quarters of the screen instead. If you want
it taller anyway, it's one number in tools/gen_network.py; the folds size
themselves off the ceiling.

### Part 2: how it's built
- **One canvas.** tools/gen_flesh.py (new) reads the level's own MAP and
  SECTIONS and paints all of zone 4, rock margins included (6816x368 px), as
  one picture, then cuts it into one slice per room (room_D1..D6), each
  placed at its own spot (room_Dn.json `cx, cy`). The tissue runs on across
  the room joins.
- **The zone 4 tiles are invisible** (collision only). Every solid cell from
  10 columns left of the Threshold on is an invisible tile; the canvas draws
  everything. The 12 columns of rock F3 can see keep their real tiles, and
  the canvas paints the identical tiles (same atlas, same variant per cell)
  under them, so there's no seam either way.
- **The light occluders are traced along the painted edge** (grown 5 px into
  the tissue), simplified, cut into short polylines: zone4_occluders.json,
  9 LightOccluder2Ds. The old square tile occluders shadowed everything past
  the first tile, so the torch lit a 16 px stair-step band inside the
  tissue. Square occluders under organic edges would have given the grid
  away. Now the light follows the curve.
- **Why the deep tissue is painted ~2.5x brighter than it reads**: zone 4's
  darkness multiplies everything by ~0.34, then the vignette. The old deep
  tissue rendered at R 11 median: black. Now R ~15-50: dark, but you can
  see folds.
- The Tunnel's sagging mass and the Squeeze's folds used to sample a corner
  of the old room paintings; they use small tiling linings now (lining_D2,
  lining_D5).
- The parallax fold layers and the torch-only capillary layer are gone (the
  canvas fills that space, and the capillaries read as noise). The old
  generator lives on as tools/flesh_v1.py: gen_ending.py uses its helpers,
  and part 2 borrows its room interiors until part 3 repaints them.
- The camera's ceiling ray was 240 px; the 256 px rooms are taller than that
  and framed off-centre. It's 360 now.

### Part 2: what changes in play (read this)
- **A bigger beam means the light-reactive stuff answers from further
  away.** The folds open, the Thing freezes and the lit checks fire out to
  200 px instead of 120, so zone 4 is easier. I kept the gameplay cone equal
  to the visible beam on purpose: a beam that looks like it's on the Thing
  but doesn't count is a lie, and you'd notice. If the Squeeze plays too
  easy, tune FOLD_CLOSE_SPEED or the Thing, not the beam.
- **The Tunnel's mass falls further**: about 200 px in the 224 px Throat
  (was ~42). Same timing (6 s standing still to crush you), so it comes down
  about 5x faster and you can see it coming from much higher up.

### Brutal notes on part 2
- **The room interiors are still Build 0.5's paintings**, stretched to the
  new sizes: noisy, the old bright palette, the Throat's rings as straight
  vertical stripes. That's part 3. Judge the frame, the deep tissue and the
  edges now, not the wallpaper.
- **The valves are now 224 px tall slits** and look like giant vertical
  eyes. They're vector overlays sized floor to ceiling; part 3 redraws them.
- The deep tissue is better (folds, not mush, not black), but it reads a bit
  like stacked strata in the Squeeze, where it's the whole screen. It needs
  the big-forms-first pass part 3 gives the rooms.
- The Threshold's flesh boundary over the black rock makes a big lumpy
  silhouette in the top right of the frame. I like it (it's swallowing the
  last of the world), but it's a big shape, and it's the first thing you see
  in zone 4.
- The mucus strands still hang top to bottom of each room, so in the tall
  rooms they're 200+ px long. They read, but they're long.

### Part 0: your drop-ins are NOT in the repo (read this first)
You said you'd added them; they aren't anywhere. I checked every branch on
the remote, the session's uploads and the whole filesystem:
- `audio/creature/scream_*.ogg`: **missing**. F4 lists all six as missing
  files (scream_distant_1-3, scream_wall_1-2, scream_warped_1). The code
  already loads exactly those names (ScreamDirector), so pushing the files is
  the whole fix: nothing to wire.
- `art/icon/icon.png` + `icon.ico`: **not your real ones**. The files there are
  the placeholder icons from Build 0.4. project.godot and the Windows export
  already point at those exact paths, so overwrite them and push.
- `SOURCES.txt`: **missing**, so the pixabay IDs can't be moved into
  CREDITS.md yet. CREDITS.md still credits the screams to pixabay / jusatti890
  without IDs. Push it and the move is 2 minutes.
- The fonts: missing too, so I fetched the same two from Fontsource (the
  official Google Fonts builds, OFL 1.1): `fonts/PixelifySans.ttf`,
  `fonts/VT323-Regular.ttf` and their OFL files. If yours differ, overwrite
  them: the paths and the import settings stay.

### Part 1: pixel fonts, everywhere (what to look at)
1. **Boot:** the content card (VT323, 3 lines now, the long one wraps after
   "sounds,"), the brightness screen (VT323).
2. **Title:** "it's warm down here" in Pixelify Sans 22, the menu, controls,
   settings and the new-shift question in Pixelify 11.
3. **In game, the bottom text** (VT323 20, large is 25):
   - W's typos ("dwon") and flickered letters read as clearly as before.
   - T is 1 px wider-spaced and brighter: still reads as perfect typing.
   - The strike-through sits across the middle of the letters.
   - In zone 4, T's letters drift by whole pixels (blend).
4. **The checklist by the till** (VT323, a wider sheet so the long lines fit).
5. **Pause, controls, settings, keys** (Pixelify). **The dim behind them
   works now** (see the bug below).
6. **F3 / F4** (Pixelify 11). **The CCTV labels** (VT323, like a camera OSD).
7. **Credits** (Pixelify 11, the licence wall too).
8. **The tiny words painted on things** (the EXIT sign, the fuse box signs, the
   gauges, the W over the back doors, the FUSES on the swallowed fuse box):
   a hand-drawn 3x5 pixel alphabet (`scenes/ui/tiny_font.gd`). No TTF reads at
   5-8 px.

### How the fonts are set up
- **Nothing can fall back to Open Sans:** the project theme (`ui/theme.tres`,
  set as gui/theme/custom) has Pixelify Sans as its default font, and
  Settings sets `ThemeDB.fallback_font` to it at startup.
- **Both fonts import with antialiasing, hinting and subpixel positioning
  off and no system fallback**, and the project's default font settings say
  the same.
- **Ligatures and fractions are off** in both imports: Pixelify's "fi"
  ligature turned "fits" into "Ats" on the controls screen, and `frac` would
  turn "1/2" into one glyph.
- **The sizes come off the fonts' own grids** (read from the outlines with
  fontTools, then checked in renders):
  - Pixelify Sans draws on a 1000/11-unit grid, so 11 px (1:1) and 22 px
    (2:1) are its only clean sizes. Anything else (10, 12, 20...) rounds some
    font pixels to 2 game pixels and some to 1. Text is 11, headings 22.
  - VT323 lands on whole pixels at 20 (8 px advance, 16 px ascent) and 25 (its
    native size: 10 px advance). The bottom text, checklist, card and
    brightness screen are 20; large text is 25.
- `scenes/ui/game_fonts.gd` (GameFonts) holds the two fonts and the sizes;
  everything goes through it.

### A bug the fonts exposed: the pause, settings and checklist dims never drew
The pause menu, the settings backdrop and the checklist were **0x0 px**.
Calling `set_anchors_preset(FULL_RECT)` inside `_ready` keeps a Control's
current (zero) size: Godot moves the offsets to keep the rect. (Called before
`add_child`, it works, which is why the brightness gamma layer and zone 4's
warp were always fine. I proved both cases in a separate project.) So the
78-86% black behind those menus never showed, and the old smooth font
survived over the bright tile wall. The pixel font didn't, so I found it.
Fixed everywhere with `set_anchors_and_offsets_preset`. `fonts_test` checks
it.

### Brutal notes on part 1
- **Pixelify Sans's B and 5 look like a G and an S at 11 px** ("Build 0.5"
  reads "Guild 0.S" at a glance). That's the typeface: its B is open at the
  middle-left with cut corners, and the render is pixel-exact. It's your
  cover's font, so it stays. Look at the build tag and the settings
  percentages and decide if you can live with it.
- **Pixelify's © is a 2x2 dot at 11 px**, so the licence wall says "(c)".
- **Pixelify's letter spacing is uneven by 1 px here and there:** its
  advances (586 units = 6.45 px) aren't on its own grid, so some pairs are
  6 px apart and some 7. The fix would be baking it to a bitmap font; not
  worth it unless it bugs you.
- **VT323 at 20 is a scale of its native 25:** each glyph is consistent
  (whole-pixel pen positions), but the strokes aren't all the same width.
  At 25 everything's perfect but it's a big subtitle on a 360 px screen. 20
  is the better trade; large text is the true 25.

### Tests (part 1)
- New: `fonts_test` checks:
  - the theme and fallback font;
  - both fonts' import flags (AA, hinting, subpixel, system fallback, liga,
    frac);
  - that every Label / RichTextLabel / menu on the game HUD, pause, controls,
    settings, keys, title, boot and credits draws with one of the two fonts at
    a clean size;
  - that the bottom text and the content card are VT323;
  - that the three backdrops are 640x360.
- Renders: `_smoketest/font_shots.gd` (in game) and `screens_shots.gd` (boot,
  title, credits).

### Tests (part 2)
- New: `zone4_art_test` checks:
  - each room's height (the Squeeze stays 80);
  - the canvas: six slices side by side, no gaps, the level's full height,
    from the rock margin to the end of zone 4;
  - the zone 4 atlas is invisible; every solid cell from the canvas start is
    a collision tile with no square occluder; open cells draw nothing; the
    rock F3 sees keeps its real tiles;
  - the traced occluders close into loops, every place the torch can be
    (hand height standing, crouched, mid-jump, every 32 px of every room) is
    inside them and the deep tissue is outside;
  - the beam is 200 px / 48 deg in zone 4 (and the gameplay cone matches),
    back to 120 / 40 outside;
  - no breathing zoom; the camera's at 1x in every room bar the Tunnel and
    takeover systems; every room's floor and ceiling are on screen;
  - F3 shows the beam and the canvas.
- The whole suite (36 tests + the zone 4 bot) passes. `zone2_fair` failed
  once on its z24_z26 line-of-sight check (1 ray of 54, the spot's eye height
  wobbles 58-69 px) and passed 3 of 3 reruns: flaky, older than this round,
  nothing in zone 2 changed.
- Renders: `_smoketest/zone4_shots.gd` (every zone 4 room, lit and unlit).

### Tests (part 3)
- New: `zone4_paint_test` checks:
  - the old vector drawing is gone (no `_things` layer, no `_draw_valve`);
  - the 5 valves are 6-frame lit sprite sheets (normal maps); shut is frame
    0, open is frame 5, half open is in between, and the live sprite shows
    the frame the system says;
  - the door is an 8-frame lit sprite sheet: frame 0 before, in between
    while it swallows, 7 once it's shut; the live sprite matches;
  - the canvas has no white cotton blobs (no 3x3 near-white patch) and
    bright pink is under 1% of it (0.09%);
  - every heartbeat vessel is a vein or an artery; the Warm Room has 3-4 big
    trunks (4);
  - F3 names the focal feature in D2, D3 and D6 and shows the door and valve
    frames.
- The whole suite (37 tests + the zone 4 bot) passes, the new test included.
- Renders: screenshots/artpass2/after/ (every zone 4 room, lit and unlit,
  via `_smoketest/zone4_shots.gd`). Part 5 puts them next to the befores.

### Tests (part 4)
- `ending_test` rewritten for the 1x close-up. On top of everything it
  checked before (input locked, the beam at his feet, the whole-step push-in,
  "its" with its typo, "warm down here" in one frame, the drop at 20-21.6 s,
  the landing, the silence, the cut at 25 s, never still, F3, the credits),
  it now checks:
  - no Line2D anywhere in the ending (no strings);
  - no 4x4 dither in any shader;
  - every close-up sprite at scale 1 and lit by the `light()` band shader;
  - the canvas is 640x360 and shown 1:1;
  - the shots come in order: legs, body, face, body, badge;
  - each shot is a whole 640x360 drawing;
  - the frame counts (breath 5, eyes 6, jaw 4, hand 6, badge 5);
  - the badge is ~120 px wide (124);
  - the flesh covers it by 24 s (the last frame, 4).
  33 checks, all pass.
- The whole suite (38 tests + the zone 4 bot, 39 lines) passes with the new
  ending. (It finished just after part 4's commit; the result's recorded
  here in part 5.)
- Renders: screenshots/artpass2/after/01-12 (the ending in the real game,
  with the zone's post FX on, via `_smoketest/ending_after.gd`), named like
  the befores; `10c_at_rest` is new.

## Build 0.5: what to test (zone 4, the ending, the credits)

### Fastest way in
New shift, press **F3**, then **1** (the Threshold, zone 4's first room).
Keys **1-6** jump to each zone 4 room and **7** straight to the ending (debug
builds only). Playing zone 4 from the door takes the bot about 2.5 min; a
first-time human, about 4-5.

### What to test (about 15 minutes)
1. **The six rooms** (play them, don't jump):
   - **The Threshold:** the door swallows shut behind you.
   - **The Throat:** the waves push you on. The Tunnel: keep moving or the
     ceiling comes down.
   - **The Ribs:** checkpoint. Arms come up through the floor (light them).
     The Lure bites; you're meant to die to it the first time.
   - **The Valves:** go through when they open on the breath. They never
     shut on you.
   - **The Squeeze:** checkpoint. The Thing comes in behind you. Light ahead
     and the folds open; turn the light on the Thing and it freezes. The
     beam lags more the further in you get.
   - **The Warm Room:** the torch stops being yours, the floor grips your
     feet, and W types "torch", "its not me", "cant".
2. **The ending: let go of everything.** It's 25 s and takes no input.
   - The push-in **cuts** 1x, 2x, 3x (it never slides).
   - The beam climbs him: the feet, the ribs, the face.
   - W types "its" (with a typo), T finishes "warm down here".
   - The torch drops, rolls and lights the badge, the flesh closes over it,
     then silence and a hard cut.
   - **Does the close-up read as the same pixel art as the game?** (Your
     last note.) It's baked to the worker's palette, chunky texels,
     outlined, whole-pixel motion.
3. **The credits:**
   - Try to skip: you can't, the first time (about 2.5 min).
   - Then the licence wall speeds up and any key skips.
   - Fill in `[NAME]` and `[NAMES]` in `CREDITS.md`.
4. **After the credits:**
   - The window's called **"it's warm in here"**.
   - The title has no worker, just his torch on the step, beam into the
     crack. The mouse light's gone.
   - **Continue** puts you in the Squeeze.
   - Quit and relaunch: the window and the title stay like that.
5. **To see it fresh again:** delete
   `%APPDATA%\Godot\app_userdata\its_warm_down_here\settings.cfg` (Windows).
   That also resets your settings. Or delete just its `[progress]` section.

### Known not good enough (read this before you judge it)
See "9. Tests, and what isn't good enough" below.

## Build 0.5: what was built (zone 4, the ending, the credits)

### 0. Audit: what zone 4 was, and what stays
**Rooms (D1-D4, "the red box": flat flesh tiles with a sine wobble):**
- **D1:** you arrive (trip 3), the checkpoint, the mop landmark, the 37° gauge.
- **D2:** a hush, a Lure that bites, hanging from the ceiling.
- **D3:** the climax trigger. The Thing wakes behind you, already hunting,
  1.25x fast; W "we're nearly there".
- **D4:**
  - the door behind you is sealed;
  - the "last stretch" trigger: the Thing stops chasing, and you change
    (slower, the wrong hand);
  - The Tunnel (keep moving or the ceiling flesh comes down on you);
  - T "follow the signs" and the sign "fuse box <";
  - W "there isn't a fuse box", then "there never was";
  - the ending trigger: T "you're alone tonight", cut to black, then Ending C
    (you play the Thing, then the CCTV feed).

**Voice lines in zone 4:** T "it's warm down here" on arrival, W "we're nearly
there", T "follow the signs", W "there isn't a fuse box" / "there never was",
T "you're alone tonight".

**Other systems:** the heat shimmer, sweating walls, the low-pass and the 37°
gauge (temperature).

**One correction:** the "arms rule break" (an arm coming up through a floor
grate) was never in zone 4. It's in A2, zone 3a. As you asked, it moves into
the Ribs.

**What stays (re-homed into the new rooms):**
- the climax (the Thing behind you) -> the Squeeze;
- The Tunnel -> the Throat, re-skinned;
- the floor arm -> the Ribs;
- the Lure bite -> the Ribs;
- "you change" -> the torch takeover;
- the 37° gauge -> the Warm Room, half sunk;
- "fuse box <", "there isn't a fuse box", "there never was" -> the Warm Room,
  just before the end.

**What goes:**
- the flat red tiles and the wobble shader;
- T's arrival line "it's warm down here" (removed now: the title drop is the
  ending's);
- "you're alone tonight" at the end;
- Ending C (the playable Thing and the CCTV coda). Your new ending replaces it.

**Debug jumps:** with F3 on, keys 1-6 jump to the zone 4 rooms and 7 to the
ending. They only exist in debug builds (`OS.is_debug_build()`), so a release
export never has them.

### 1. Art: inside something alive
- **The layout** is six rooms in one continuous body, D1-D6, at the far end of
  the map. The old zone 4 columns stay solid rock, so no other zone moved.
  - D1 the Threshold, 26 tiles: the last brick, flesh creeping in.
  - D2 the Throat, 64 tiles: long and 4 tiles high.
  - D3 the Ribs, 48 tiles: 16 tiles high.
  - D4 the Valves, 40 tiles.
  - D5 the Squeeze, 48 tiles.
  - D6 the Warm Room, 32 tiles: 11 tiles high.
  - Checkpoints: D1, D3, D5.
- **tools/gen_flesh.py** (numpy) paints everything. It's deterministic, so
  rerun it after any change.
  - **One painted back wall per room, each with its own anatomy** (the
    endoscopy look):
    - the Threshold: brick being swallowed from the right, flesh fingers
      crawling along the mortar;
    - the Throat: cartilage rings across a pink mucosa with fine folds;
    - the Ribs: curved rib bones under thin tissue (white-yellow where they
      show), striated muscle between, arteries along the vault;
    - the Valves: smooth muscle with folds radiating from each valve;
    - the Squeeze: meandering stomach rugae with dark crevices;
    - the Warm Room: veins and arteries everywhere, specks of yellow fat.
  - **Vessels** are tapered, branching, and shaded across their width: veins
    blue-purple, arteries red. Their paths are saved as JSON, so the
    heartbeat bulge (part 2) runs along them.
  - **Everything has a normal map and a specular map** (CanvasTexture). The
    specular map's alpha is the shininess, which Godot uses as an exponent:
    too high gives pixel-sized needles, too low a dull smear. It's tuned so
    the wet highlights read on ridges and cartilage.
  - **A capillary layer per room, only visible in torchlight.** It's Light
    Only on the creature light mask, the same trick as the creatures, so the
    beam reveals extra fine detail.
  - **Wet flesh tiles** for the floors, ceilings, sides and deep tissue (a
    second atlas source).
  - **Parallax:** two layers of far dark folds, plus near-foreground flesh
    curtains (ragged, holed, translucent) that drift past faster than the
    world.
- **In zone 4 the torch is cold white and held a little higher,** so the wet
  highlights show and later the blood reads against the warm walls. The zone's
  tint is near-neutral dark now; the walls bring the warmth.
- **Screenshots:** `screenshots/zone4/room_1_D1.png` ... `room_6_D6.png` (plus
  `_b` angles), and `screenshots/zone4/zone4_rooms_part1.png` (all six).
- **Honest look:** at the game's real brightness it's very dark, and the gloss
  is subtle. It reads best on the Throat's cartilage and the Ribs' bones, with
  the beam right on them. The rooms come alive in part 2 (breathing,
  heartbeat bulges, the backlit membranes, recoil).

### 2. Make it live
Everything is in `scenes/zone4/zone4_life.gd`. F3 shows a line for it: breath,
beat count, recoil, folds, waves and push, strands snapped, prints, drag marks.
- **a) Breathing:** a 6 s cycle. A screen-space warp (CanvasLayer 3,
  `zone4_warp.gdshader`) swells the whole view out and back, the camera
  zooms ±1%, and you hear an in-breath and an out-breath.
- **b) Heartbeat:** about once a second.
  - The membranes glow brighter on each beat (additive, on their own layer so
    the darkness doesn't eat them).
  - A bulge travels along every big vessel for 0.7 s after each beat.
  - The beat gets louder room by room (-22 dB at the Threshold, -4 dB in the
    Warm Room).
  - Only the Warm Room thumps the camera.
- **c) Recoil:** where the beam hits a wall, the view flinches away from that
  point fast and eases back slowly.
- **d) Closing in (the Squeeze's folds):** unlit, they sag down at 9 px/s.
  - They never go below 30 px, which is crawl height.
  - Stand under one and it stops at your head (44 px). It never crushes you.
  - Light one and it pulls back at 45 px/s.
  - Each fold is a separate tissue (the Ribs' lining, darker) with a dark
    crease and a wet lip, so it reads as a mass hanging in front of the wall.
- **e) Peristalsis (the Throat):** a wave every 4.5 s rolls towards the deep
  end at 70 px/s and carries you along at up to 22 px/s.
  - Walking against it is slower (299 px in 6 s instead of 330), never stopped.
  - The push doesn't count as you "moving" for The Tunnel, so it can't help
    or kill you there.
- **f) Mucus strands:** 8 verlet ropes across the Throat, Ribs, Squeeze and
  Warm Room. Walk into one and it hooks on you, stretches, and snaps wet at
  26 px.
- **g) Swallowed things,** half-sunk into the walls:
  - pipes going into arteries, cables going into nerves (Threshold, Throat);
  - a door (Ribs), a ladder (Valves), crisps and a can from the shop
    (Squeeze), the fuse box (Warm Room);
  - the 37° gauge, half sunk in the Warm Room with flesh lips over it.
- **Blood (floor only):**
  - Pools sit in the low spots, smears lie along the floor, and drips fall
    from the ceiling folds, land and spread slowly. It's mostly clear or
    pinkish fluid; blood is the darker accent.
  - After you step in a pool, your footprints stay wet and bloody for a few
    steps and fade over 20 s.
  - The Thing leaves drag marks through the pools.
- **h) Sound:**
  - Wet footsteps everywhere in zone 4.
  - Heartbeat, breathing, gurgles and tissue creaks, all positional.
  - New synths for the valves opening and the strands snapping.
  - Zone 4 muffles the world, creature and ambience buses through a 1.9 kHz
    low-pass, so it sounds like you're inside something.
- **i) The door behind you:** at the Threshold, once you're 34 px past it,
  lips of flesh close over the doorway from above and below like a throat
  swallowing (a gulp and a creak), leaving a puckered seam.
- **Also:**
  - The Tunnel is re-skinned in the Throat's own lining (normal-mapped, so the
    torch drags highlights over it), with cartilage ridges and blue veins, and
    it swells on the body's heartbeat.
  - The foreground pipes and girders from the other zones are now sagging wet
    tendons in zone 4.
- **The valves** (part 3's rule, built now): three sphincters in the Valves
  room.
  - They open on the breathing, staggered by a third of a cycle each.
  - Each is open (passable) 3.3 s, then shut at most 2.7 s.
  - Stand in one and it won't shut on you.
- **Test:** `_smoketest/zone4_life_test.gd` (in the suite), 0 failures. It
  checks:
  - the folds' minimum is 30.0 and they stop at 44 over a standing player;
  - the torch opens a fold (43 to 80);
  - crawling through all three closed folds unlit takes 24 s;
  - the valves pass the open/shut rule, never close on you, and the room
    takes 13 s to walk;
  - the push never goes over 22 px/s;
  - 3 of 8 strands snapped on the way;
  - the door swallowed.
- **Screenshots:** `screenshots/zone4/sys_1_door_swallowing.png`,
  `sys_1_door_shut`, `sys_2_throat_tunnel`, `sys_3_ribs_beat`, `sys_4_valves`,
  `sys_5_squeeze_folds` and `sys_6_warm_room_floor`. The room shots
  (`room_*.png`) are re-rendered with the tendons.
- **Moved:** the A2 floor arm is gone from zone 3a. The arms' rule break
  happens in the Ribs now (two floor arms there).

### 3. Layout: six rooms, checkpoints at 1, 3, 5
**Widened for pacing.** At the first widths the bot reached the ending in
86 s. That's nowhere near your 4-6 min, so every room past the Threshold got
longer and got more in it:

| room | tiles (was) | what's in it |
|---|---|---|
| D1 the Threshold | 26 | arrival, checkpoint, the door swallows shut behind you |
| D2 the Throat | 84 (64) | peristalsis waves; The Tunnel (keep moving) over 36 tiles; 2 strands |
| D3 the Ribs | 76 (48) | checkpoint; 3 floor arms (the rule break: up through the floor); the Lure that bites |
| D4 the Valves | 66 (40) | 5 sphincters on the breath (staggered), the swallowed ladder |
| D5 the Squeeze | 84 (48) | checkpoint; the climax (the Thing behind you); 5 folds that close unlit |
| D6 the Warm Room | 46 (32) | "fuse box <", "there isn't a fuse box", the half-sunk 37°, the ending |

**The Squeeze, fixed properly (three real bugs, not tuning):**
- **The Thing was asleep at the Squeeze's entrance** before the climax: you
  walked right past it (7 px), then it "came in from behind". It sleeps in
  the rock past the Warm Room now, out of sight, until the climax brings it
  in.
- **The folds blocked the Thing.** It decided it couldn't reach you and
  wandered off, so the folds protected you, which is backwards. The folds are
  on their own physics layer now (`LAYER_FLESH`): they stop you, and the
  Thing squeezes under them.
- **Every death in the Squeeze made it 25% faster** (the climax re-ran
  `chase_speed *= 1.25` each time). That's a death spiral. It's set from the
  Thing's base speed now.

**The Squeeze's rule:**
- Inside the body the Thing feels you through the walls: it doesn't lose you
  there (`relentless`, off again at the last-stretch trigger).
- Its lunge reaches 1.4x further there, so walking away isn't enough. You
  have to turn the light on it (it freezes for 1 s, then it's immune for
  2.5 s, the rule you already know).
- Light ahead and the folds open; look back and they start closing. That's
  the choice.
- It runs at 1.2x its usual pace there (was 1.25x).

**Measured (bot through the Squeeze, same start, varying how it plays):**

| how it plays | Thing deaths | glances back |
|---|---|---|
| perfect reaction | 0 | 3 |
| 0.35 s reaction | 0 | 2 |
| 0.6 s reaction | 0 | 2 |
| 0.8 s reaction | 0 | 2 |
| never looks back | 3 (then ghosted) | 0 |

Tuning sweep: at 1.25x speed, a 0.35 s reaction died 3 times out of 3. At
1.15x with a 1.4x lunge, never looking back survived. 1.2x with 1.4x is the
line where ignoring it kills you and paying attention gets you out.

**Pacing (the bot, which knows the way and never hesitates):**
- D1 to the ending trigger: **122 s**, with one death (the Lure's bite, the
  "you WILL die the first time" decision).
- Per room: Threshold 7 s, Throat 22 s, Ribs 40 s (with the death), Valves
  22 s, Squeeze 18 s, Warm Room 13 s.
- Then the ending, about 25 s.
- **Honest estimate for a first-time human: about 3.5-4.5 min.** That's
  walking slower and looking around (about 1.5x the bot), plus 1-2 more
  deaths (arms, the Squeeze). It's the low end of your range. Part 4's grip
  in the Warm Room slows the last room down too.

**Reachability:**
- `reach_test`: the graph audit now targets the Warm Room's ending. Trip 3 is
  6 rooms from D1 with no traps.
- `zone4_life_test` walks every room end to end with the torch off (the worst
  case: every fold shut, the valves cycling) and reaches the ending: D1 7 s,
  D2 20 s, D3 22 s, D4 21 s (longest wait at a valve 1.5 s), D5 44 s
  (crawling), D6 13 s.

**The bot** has the new trip 3 route (D1 to D6). In the Squeeze it lights
the fold ahead and turns round when the Thing is within 90 px (with an
optional reaction delay, `Z4_REACT`; `Z4_NOGLANCE` never looks back).

**Screenshots:** `screenshots/zone4/room_*.png` and `sys_*.png`, re-rendered at
the new widths.

### 4. The torch takeover
**The Squeeze (D5): the beam lags.** It goes where you aimed a moment ago,
0.05 s at the door, growing to 0.3 s at the far end (the far end is where
the Thing is on you, so you feel it when it counts).
- How it works: a delay line on the aim (`torch.gd _taken`).
- Measured: the beam swings halfway 0.15 s after the mouse near the door,
  0.35 s at the far end.

**The Warm Room (D6): it stops being yours.** From the door to the ending
trigger, the takeover goes 0% to 100%:
- **The mouse counts for less.** Measured: 95% at the door, 49% halfway,
  15% near the end (0% at the trigger, where the ending takes the arm).
- **The beam drifts to the walls on its own.** It picks a spot (above,
  behind, the floor) every 1-2.4 s, gets there slowly, and twitches like a
  puppet on the way (jerks up to 0.35 rad, sharper the more it has you).
- **The walls stop flinching.** The recoil from the light fades out by 60%,
  and the walls close in instead: the warp bulges the edges inwards and the
  view tightens up to 1.2x, on the heartbeat.
- **The floor grips his feet.** Walk speed drops to 40% at the end. Every
  step gets a wet sucking sound, with a mucus snap more and more often. It
  slows you; it never stops you.
- **W fights it**, at 20%, 50% and 80%: "torch", "its not me", "cant".
  They're "struggle" lines: always a typo, every letter about 2x slower,
  random stalls, as if the hand won't do it.

**F3:** the ZONE 4 line ends with `TORCH: lag 0.30 s  takeover 83%  grip 50%`.

**Tests:** `takeover_test` (22 checks, all pass): the lag at both ends of
D5, the mouse influence at three points, the drift with the mouse held
still, recoil off near the end and on at the door, the warp and zoom, grip
and real walk speed (36 to 19 px/s from a standstill), the F3 line, the
three W lines in order, struggle typing (40/40 typo'd, 40/40 slow), and
everything back to normal in D4. The bot still gets to the ending (129 s;
the Warm Room takes 20 s now, was 13 s). The dark walk still passes.

**Screenshots:** `screenshots/zone4/sys_7_takeover_half.png` (halfway, the
mouse aims right, the beam's on the ceiling, "its not me") and
`sys_8_takeover_gone.png` (near the end, the beam on the wall behind him).
You can't see the lag in a still; play it.

### 5. The ending: "it takes the torch" (25 s, then a hard cut)
Starts at the ending trigger in the Warm Room (F3, key 7, jumps there).
`scenes/ending/warm_ending.gd`, started by `descent.gd`.

| time | what happens |
|---|---|
| 0 s | He stops. Your input does nothing (tested: holding right for 1 s, he moves 0 px). Whatever was being said is cleared. Heartbeat and breathing, loud. |
| 0-6 s | The torch arm moves on its own: keyed up, to the wall behind him, dragged down it, to his feet, with puppet jerks (a spring that gets yanked every 0.14-0.5 s) and a tremor. The camera pushes in by **cuts, 1x → 2x → 3x**, never a slide (pixel art at in-between zooms smears). At 5-6 s it dissolves into the close-up. |
| 6-14 s | The beam climbs him from his boots up: the floor's grown over them, his trousers, his shirt torn open at the sides, his ribs fanned out and locked into the wall's ribs, the badge half sunk in his chest, which breathes with the wall (8 frames). Blood drips from his opened sides and the rib tips the whole time. |
| 14 s | **Cut to 5x on his face.** Alive: the eyes move (10 frames: at the light, away, wide, at you, rolled up, blinks), the jaw works (6 frames), blood from his mouth. W types "its" slowly, gets it wrong ("ita"), fixes it; T finishes "warm down here" in one frame. |
| 20-22 s | His hand shakes; the fingers open one by one (5 frames); the torch drops, clatters (3 bounces, a splash, a splat), rolls, and comes to rest against his boot, pointing up at him. |
| 22 s | **Cut to 8x on the badge**: the flesh closes over his name (5 frames) in the torch's light. |
| 24 s | The heart stops. Everything goes silent, even the hum. |
| 25 s | **Hard cut to the credits.** |

**F3:** `ENDING: 16.3 s (the face)  zoom 5x  beam -65°  eyes 2 jaw 1 hand 2 badge 0 breath 7  torch held  beats 21  frames used 31`.

### 6. The close-up: pixel art, the same pixels as the game, just closer
*(Replaced in art pass 2, part 4: five drawings at 1x, cuts, banded light.
See the top. Kept here as the history.)*

**Changed after your note:** the first pass was smooth, high-res,
normal-mapped painting, which clashed with the game. Now:
- **The art is baked down to pixel art.** `tools/gen_ending.py` still builds
  every part at stage size (shapes, relief, gore), then bakes it:
  - 1 texel = 4 px;
  - hard alpha;
  - every colour snapped to a ~70-colour palette built from **the worker's
    own sprite** (his skin, hair, teal polo, hi-vis, badge, trousers) plus
    **zone 4's flesh** and the blood reds;
  - a dark 1-texel outline on solid parts, like the worker has;
  - a pass that removes lone-pixel noise on the big surfaces.
- **It's drawn on its own low-res canvas.** A 160x90 SubViewport, nearest
  filtering, shown at exactly 4x (then 128x72 at 5x, 80x45 at 8x), so the
  lighting and the blood drips land on the same chunky pixels as the art.
  The light is banded and dithered per texel (a 4x4 ordered pattern), like
  pixel-art lighting.
- **It moves in whole pixels.** The camera pans a texel at a time. Head
  twitches, the breath rise and eye jitter are 1 texel. Drips are 1-2
  texels. The strings are 1 texel wide.
- **Lit only by his torch.** Three lights:
  - the beam: a wedge from the lens;
  - the spill: a broad disc where the beam lands, but lit from the lens
    position, so the wet relief still rakes;
  - a red bounce.
  All of them go through the normal and specular maps, with the ambient
  near black. Blood has its own darker, more saturated reds than the flesh,
  and higher gloss. The torch light is cold white.
- **Hand-keyed frames: 38 used in one run** (the test counts them):
  eyes 10, jaw 6, hand 8, torso breathing 8, badge 6.
- **The torch arm is a Skeleton2D** (upper arm, forearm and hand bones, IK
  to the wrist) with puppet jitter and three strings up into the dark.
- **Blood is GPUParticles2D:** drips from his sides, the rib tips, his
  mouth (14-24 s) and the hand, plus a one-shot splash when the torch lands.
  The pools grow; there are splat decals, and a new one where the torch
  hits.
- **Nothing is still:** the test samples every 0.5 s from 6 to 24 s and
  something has always changed (0 still windows of 35).

**Recording:** `screenshots/ending/` (in the repo root, next to the other
screenshot folders):
- `ending.mp4`: the whole thing, 30 fps, from the trigger to the credits;
- `contact.png`: one frame a second;
- `01_he_stops.png` ... `12_swallowed.png`: thirteen stills at the beats
  (the feet, the climb, the ribs, the face, "its", "warm down here", the drop,
  `10b_the_floor`, the badge, swallowed).
- The raw frames aren't kept (750 PNGs). `_smoketest/ending_frames.gd` dumps
  them again.

**Tests:** `ending_test` (25 checks, all pass):
- input ignored;
- the beam at his feet by 6 s;
- whole-number zooms only (world 1/2/3x, close-up 4/5/8x);
- the close-up up by 6 s;
- mouth drips;
- nothing else said;
- W's "its" with a typo, then T's "warm down here" in one frame;
- the drop at 20.8 s and the landing;
- the badge closed by 24 s;
- silence and no heartbeat after 24 s;
- the cut at 25 s, into the credits;
- ≥30 frames;
- never still;
- F3.

`temperature_test` and `voice_script_test` were updated for the split line.

### 7. The credits
`scenes/title/credits.gd`, read from `CREDITS.md`, so there's one list.
- **Look:** lowercase, slowly scrolling up (14 px/s) over black, the hum
  underneath, the game's font.
- **Order:**
  1. the game, "a game by [name]";
  2. made with godot;
  3. sound (bigsoundbank, cc0; pixabay screams by jusatti890; everything
     else made by the game);
  4. fonts (open sans, OFL);
  5. art (the game's own tools);
  6. playtesters [names];
  7. thank you;
  8. **Godot's licence in full**;
  9. then **every library inside the engine** with its copyright lines and
     licence, and every licence's text (`Engine.get_copyright_info()` and
     `get_license_info()`, case kept, because it's a legal notice).
- **Unskippable the first time, with one exception.** No key does anything
  until the credits proper (and Godot's own licence) have gone by: 2.5
  minutes, measured. The engine's library licences after them are ~53,000 px
  of text, which would be over an hour at credits speed. So once the credits
  proper are done it speeds up to 300 px/s (about 3 minutes to the end), and
  from there any key skips. After the first viewing, any key
  skips straight away (`Settings.credits_seen`, saved).
- **Shipped:** `licenses/OFL.txt`, `licenses/GODOT.txt` and
  `licenses/THIRDPARTY.txt` (export filter `licenses/*`). Fill in `[NAME]`
  and `[NAMES]` in `CREDITS.md`; the credits pick them up.

**Asset audit** (`python3 tools/audit_credits.py`):
- **Sounds:** 36 files in `audio/`, all 36 credited (bigsoundbank, cc0).
  The ending uses `creature_wheeze`, now credited too.
- **Fonts:** no font files. The game uses Godot's built-in Open Sans
  SemiBold, credited, with the OFL shipped.
- **Art:** all generated by `tools/` (`tools/art/*.py`, `gen_tiles`,
  `gen_flesh`, `gen_ending`, `gen_network`). No third-party art.
- **Untraceable / missing, you need to sort these:**
  - **The pixabay screams aren't in the repo:** `scream_distant_1-3`,
    `scream_wall_1-2`, `scream_warped_1` (and `scream_close_1`, which is
    never used). The game skips them if they're missing (no crash; F4 lists
    them as missing). Drop them into `audio/creature/` and they play. Their
    pixabay page links aren't written down anywhere.
  - **Which bigsoundbank sound each file came from isn't recorded.** It's
    cc0, so legally fine, but you can't point at the source page.
  - **`art/icon/icon.png` and `icon.ico` are placeholders** from Identity 1;
    the real ones were never added.

**Test:** `credits_test` (16 checks, all pass): CREDITS.md, lowercase, every
section, Godot's licence, all the engine's components and licences, the
scroll speed, the hum, the shipped licences, locked the first time, fast and
skippable after the credits proper, back to the title, the window title.

### 8. After the credits: it's warm in here
- **"finished" is saved** when the ending cuts to the credits
  (`user://settings.cfg [progress]`, not the save, so a new shift doesn't
  undo it).
- **The window's called "it's warm in here" for good.** It changes as you
  leave the credits and on every launch after (`Settings.apply_window_title`,
  `DisplayServer.window_set_title`).
- **The title changes:** no worker any more, and the mouse light's gone. Just
  his torch, left on the step, still on, its beam pointing down into the
  crack, stuttering now and then like a dying battery.
- **Continue** loads zone 4 room 5's checkpoint (the Squeeze). The save is
  kept through the ending.
- **New shift** still starts from the beginning. You stay "finished".
- **The content card** (boot): "contains blood, gore, loud sounds, screams and
  flashing light. play with headphones, in the dark."

**Test:** `after_test` (17 checks, all pass), end to end in the real game:
checkpoint saved in D5 → ending → credits → finished on disk → title →
window title → no worker, the torch on the step aimed into the crack, no mouse
light → continue lands in D5 (x 24088) → new shift starts at the beginning,
still finished. It puts your settings back afterwards.

**Screenshot:** `screenshots/ending/13_title_after.png`.

### 9. Tests, and what isn't good enough
**The bot plays zone 4 and past the end** (`full_run.gd`, `START=z4
THROUGH=1`, in the suite as `z4_bot`). It plays every room, then doesn't
touch anything through the ending, watches the credits (tries to skip them
first), leaves, checks the title, presses continue, then new shift:

| how it plays | D1 | D2 | D3 | D4 | D5 | D6 | ending at | deaths | then |
|---|---|---|---|---|---|---|---|---|---|
| perfect reaction | 0 s | 7 s | 29 s | 69 s | 91 s | 109 s | 129 s | 1 (the Lure, meant to) | all 11 checks pass |
| 0.6 s reaction | 0 s | 7 s | 29 s | 69 s | 91 s | 109 s | 129 s | 1 (the Lure) | all pass |
| never looks back | 0 s | 7 s | 29 s | 69 s | 91 s | 175 s | 196 s | 4 (the Lure, then the Thing 3x in the Squeeze, then ghosted) | all pass |

So: no softlocks. Ignoring the Thing in the Squeeze kills you, and turning
round on it gets you out (part 3's rule, still true).

**The rules, rechecked** (all in the suite, all pass):
- `zone4_life_test`: the valves never shut on you and are open 3.3 s each
  cycle; the folds never go below crawl height and stop at your head; the
  torch opens them; the dark walk reaches the end.
- `reach_test`: the ending is reachable from D1.
- `takeover_test`: 22 checks.
- `ending_test`: 25 checks.
- `credits_test`: 16 checks.
- `after_test`: 17 checks.
- **Full suite: 35/35** after the hiding fix. Known flaky under heavy load:
  `zone2_fair`'s line-of-sight ray count (1 of 54 rays got through once with
  5 Godots running at once, then passed on its own).

**Fixed this part:**
- **The drop was a black screen.** The camera stayed on his face while the
  torch fell out of the frame. At 20 s it now cuts wide (4x), so you see the
  hand open, and the camera locks onto the lens and goes down with it a
  texel at a time to the floor.
- **The lens glow was never visible.** CanvasModulate darkens even unshaded
  sprites, so the glow was at ~5% the whole time. Now it cancels the ambient
  tint, and the falling torch is a bright tumbling point with its beam
  sweeping.
- **The badge shot was dark.** The torch was still bouncing when the camera
  cut to the badge, so its light wasn't on it. Now it falls faster and is at
  rest before the cut (22.5 s), and at rest its light is a tight, bright pool
  on the badge. You get 0.5 s to read it before the flesh closes (5 frames,
  done by 23.8 s).
- **A real hiding bug (old, not from this round).** The Thing "heard" you
  holding your breath if it stood exactly on your spot: a held breath has a
  radius of 0, and the check was `distance <= radius`, so 0 <= 0 counted.
  `hide_test` failed about 3 runs in 7 on it. A held breath is silent now,
  always, and `hide_test` has a check for exactly that case (6/6 runs pass).
- **The licence wall after the credits** took 7.5 min. It's 300 px/s now
  (~3 min), and skippable by then anyway.

**What isn't good enough (honest):**
- **The close-up art.** It's pixel art now, as you asked, but at 4-5x it's
  still the weakest thing in the build.
  - **The face reads as a face, but mask-like:** symmetrical, a bit too
    smooth for the rest of the game, and the dithering makes it noisy.
  - **The climb (6-12 s) is too dark and too abstract.** The legs read as
    two dark bars. The polo and hi-vis read as a lit grey box, not a torn
    shirt over open ribs. If you only look at stills, this is where it
    falls apart.
  - **The badge at 8x is chunky.** The badge is 12x8 texels, so the name is
    a suggestion, not text. If you want the name readable it needs its own
    shot at a lower zoom with a bigger, hand-drawn badge.
  - A human pixel artist would beat every one of these. The pipeline
    (palette, outline, texel-snapped motion) is set up so hand-drawn frames
    can drop straight into `art/ending/` with the same names and sizes.
- **The Squeeze is still the only real fight in zone 4.** The other rooms
  are atmosphere plus one rule each. That's on purpose for the pacing, but
  the Valves are easy.
- **The title after the ending:** the torch on the step is a few pixels at
  title scale. The beam is the thing you notice, not the torch.
- **Sound:** the pixabay screams still aren't in the repo (see 7). The
  ending's sounds are synthesised, apart from `creature_wheeze`, and the
  torch clatter is the weakest.
- **Bot vs human time:** the bot does zone 4 in ~2 min. A first-time human:
  about 4-5 min, then 25 s of ending and 2.5 min of credits.

**Screenshots:** `screenshots/ending/` (the stills, `contact.png`,
`ending.mp4`, `13_title_after.png`), and `screenshots/zone4/` from parts 1-4.

## Earlier: Build 0.4a, the water is fair

### What to test (about 10 minutes)
1. **The teaching.** Walk onto the Edge (zone 3b, past C1's door), stay on
   the dry stone and watch the water.
   - A rat swims out across the Pool.
   - Far out: a wet click, then a ring crosses the water and takes the rat.
   - W: "don't move. don't fucking move".
2. **The rhythm.** Wade in. Every ring comes with a wet click (and bubbles)
   1 s before, from where it is.
   - The rings come every ~3.4 s, steady.
   - They're bright on the black water now, and the surface sits above the
     bottom text instead of under it.
   - Stop when a ring's near you; go when it's passed.
3. **Get found on purpose.** Keep walking through a ring.
   - It **surfaces** ~150 px away, on the far side from your nearest shelf: a
     big splash, a low growl, its back breaking the water and turning to you.
   - You're **not dead**. Get onto a shelf (or out) and it circles, then gives
     up.
   - Get caught moving again within 10 s, or stand in the water until it
     reaches you: then it grabs you.
4. **The Pump Room lever.** Pulling brings it into the room.
   - Pull between rings and let go when a click comes.
   - If it finds you hauling, it surfaces on the far side from the ledge by
     the door, so the way out is clear.
5. **The Channel** (after the lever).
   - It's chest deep, but there's a dry pump housing in the middle (steps up
     either side, room to stand), so it's never more than ~5 s of wading.
   - It comes up behind you. The rhythm quickens here, but only once you've
     stood through 6 rings.
6. **Die anywhere in the water.** You come back at the nearest checkpoint:
   - the Edge;
   - Pool shelf 2;
   - Pool shelf 3;
   - the Pump Room ledge;
   - the Channel's dry spot;
   - the Far Side.

   It comes back at least 250 px away from you.

### Measured (the bot through the water 10 times, before and after)
**The bot:** reacts 0.35 s late (every decision made on what it knew 0.35 s
ago). It only sees a ring once it's on screen and bright enough to read, and
it misses 1 ring in 10 until the ring is within 70 px. It hears the tell
(the old quiet tick: 60% of the time; the new click: 90%).
- It stops when a ring it can see is 0.6-1.2 s away (varied each time), and
  at a close click until the ring shows.
- Found, it heads for the nearest dry spot.

The same bot and the same 10 seeds both times; the "before" runs used a
frozen copy of the last commit.

| | deaths per run | average | crossings | found (detected) |
|---|---|---|---|---|
| **before** | 12, 12, 12, 12, 12, 12, 12, 12, 12, 12 (gave up at 12) | **12+** | **0 of 10** | 12-16 per run, every one fatal |
| **after** | 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 | **0** | **10 of 10**, 51-71 s | 1 in all 10 runs (survived) |
| after, sloppier human (0.5 s, misses 3 rings in 10) | 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 | **0** | 10 of 10, 45-79 s | 0-2 per run, survived every one |

**What killed it before (120 deaths):**
- **102 × ping timing.** 119 of 120 times the creature had heard the wading,
  swum right under the player, and pinged from 3-45 px away. The ring landed
  in 0.03-0.37 s: nobody can react to that.
- **17 × drift.** 10-19 px/s of slowing down counted as "moving" (the
  threshold was 8 px/s).
- **1 × the lever.**
- Every detection was death 1.2 s later, and every death sent you back to the
  Edge.
- Five runs never got past the middle of the Pool; five reached the Pump
  Room. None drained the Channel.

**After:** the rings come every ~3.4 s (7-18 stood through per crossing), the
creature prowls 140-320 px from you, and it surfaces when it finds you. The
deaths are gone because no ring can land faster than a person can stop, not
because there's nothing coming.
- While I tuned it, the sloppy player still died 4 times, then 1. Those
  deaths were two real bugs: it surfaced between you and the only ledge (the
  Pump Room), and it couldn't see dry steps above your feet (the Channel's
  end). Both are fixed and tested.

**Tell me if it's now too safe.** A careful bot never dies, and a sloppy one
gets found but always escapes. Real panicking people do worse than bots,
and being found is a proper scare. But if your playtest feels safe, these
are the knobs (scenes/creatures/water_creature.gd):
- `GAP_DRIFT` (3.4 s): the rhythm;
- `STANDOFF` (140): how close it prowls;
- `ALERT_APPROACH` (10 px/s): how fast it comes once it's found you;
- `ALERT_TIME` (10 s): the window in which a second find means a grab.

### The fairness rules, as built (all tested in water_creature_test)
- **A tell for every ping:** a wet click from where it is, plus bubbles,
  exactly 1 s before the ring. It holds still from the click to the ring, so
  the ring comes from where the click was.
- **Rings are always visible on the surface, not beam-only.**
  - A bright crest with a soft halo and a second crest behind it.
  - Full brightness until the last 15% of their spread (they used to fade from
    the moment they started).
  - In the water the camera's floor drops 56 px, so the surface (where the
    rings travel) sits above the bottom text, not under it.
- **≥0.6 s of warning:** it never clicks within 120 px of you (on a shelf in
  its water too, since you could step off). Even walking towards it for the
  whole second, a ring then needs ≥0.66 s to reach you. Measured: the least
  was 0.73 s.
- **Only real walking counts:** the threshold is now 20 px/s (wading is
  38-41), so drift doesn't count, and the torch never did.
  - **One deliberate exception:** hauling on the Pump Room lever still counts.
    It's your whole body and it's loud, and without it the lever beat has no
    risk at all. Say if you want it to be free: it's one line.
- **Never two rings within 1.5 s.** The rhythm is steady (±0.25 s): drifting
  3.4 s, suspicious 2.8 s, alerted 3.0 s.
  - It only quickens (2.2 s) in the Channel, and only after you've stood
    through 6 rings.
  - The old random 3-7 s gaps and the "pressure" speed-up are gone.
- **First detection isn't death.**
  - It surfaces 150 px away with a big splash, a low growl, and its back
    breaking the water and turning your way. Then it closes in slowly
    (10 px/s).
  - Found again within 10 s, or still in the water when it reaches you: it
    grabs you.
  - Get onto a shelf or out, and it circles and gives up.
  - It always surfaces on the far side from your nearest way out.
- **A safe spot every ≤8 s of wading** (measured: the longest gap is 5.4 s).
  The Pool's shelves and the Pump Room ledge were already close enough.
  **The Channel had nothing** (384 px of chest-deep water), so it now has a
  dry pump housing in the middle with steps up and a pocket of air above it.
- **Wading is 75% of walking speed waist deep and 70% chest deep** (it was
  60% and 40%).
- **Checkpoints** (there were two, at the Edge and the Far Side): now also
  Pool shelves 2 and 3, the Pump Room ledge and the Channel's dry spot. The
  most a death cost in any run after the fix was 14 s.
- **Taught without text** (the teaching beat):
  - You're on the dry Edge; a rat swims out.
  - The first click, the first ring, W "don't move. don't fucking move".
  - The ring reaches the rat while it's swimming: a wake rushes at it and it's
    pulled under.
  - The old floating-box swirl is gone; the box still bumps.

## Earlier: Build 0.4, identity + front end

### What to test, in order (about 15 minutes)
1. **First launch.** Delete `%APPDATA%/its_warm_down_here` (or use a fresh
   machine), then run the game.
   - The content card shows for 4 s (any key skips it).
   - Then the brightness screen: turn it down until the left crack is barely
     there, and press enter.
2. **Title.**
   - Move the mouse: the torch lands on the rock.
   - Hover the menu: each item warms and ticks.
   - Leave it alone for 60 s: three slow taps from below, once only.
   - Check there's no music, and nothing of the Thing.
3. **settings** from the title:
   - drop creature to 0% (creatures go silent, steps and doors don't);
   - set text size to large;
   - rebind use to F;
   - open brightness again;
   - press esc to go back.
4. **new shift.**
   - The bottom text is bigger.
   - Walk up to the NIGHT SHIFT CHECKLIST: it says F for use.
   - Go down to zone 1: breath puffs every ~3 s; run, and they come bigger and
     quicker. Look up at the frosted pipe and the **4°** gauge.
5. **esc.**
   - The pause menu: resume / restart from checkpoint / controls / settings /
     quit to title.
   - Pause while a Cable has you, or while you hold your breath in a locker:
     nothing moves, and the hold carries on when you resume.
6. **quit to title -> continue.**
   - You're at the last checkpoint.
   - Lines already said don't come back.
   - Open doors, the locked basement door and the drained Channel stay as
     they were.
7. **new shift** on the title with a save: it asks "start a new shift? your
   last one will be lost." Choose no.
8. **Further down** (F5/F9 savestates help):
   - zone 2: the fog thins out across it, and drips fall off the pipes (11°);
   - first step into the water: "why's the water warm";
   - stand at the water's edge: T "come get warm";
   - walk back towards the shop for a while: T "it's nicer down here";
   - zone 4: the air shimmers along the floors and ceilings, the walls sweat,
     the hum goes dull, and the gauge reads 37°. Then T: "it's warm down here".
9. **credits** from the title: they scroll, and any key goes back.

### 0. Precheck
The zone 2 fairness fix (Round 1, Build 0.1) is in:
- the three spots behind low beams, each 2.3-2.8 s from its door and out of
  sight of it;
- the tight doors (2.6 s), the Thing blind while folded or bent double, door
  adrenaline, and the one-time slow creak.
Its test (zone2_fair_test) passes, so no rerun of the bot was needed. The
Round 1 bot numbers are under "Earlier: Build 0.1".

### 1. Rename: "it's warm down here"
- **The game is "it's warm down here"** (always lowercase): the project name
  (so the window title), the README, CONTROLS.md, and the end cards.
- **Saves and settings** live in `user://` = `its_warm_down_here`
  (%APPDATA%/its_warm_down_here on Windows). Old beta savestates were in the
  old folder: they're gone.
- **The NIGHT SHIFT CHECKLIST by the till keeps its name** (it's the job).
- **Icons:** art/icon/icon.png is the project icon; art/icon/icon.ico goes in
  the Windows export preset. **Yours weren't in the repo**, so there are
  placeholders at those exact paths (black rock, a glowing crack, the worker
  at the lip). Drop yours in with the same names to replace them.
- **export_presets.cfg** (new): Windows Desktop, `build/its_warm_down_here.exe`
  with the icon, the .pck embedded, and the licences shipped (licenses/*,
  CREDITS.md).
- **Version:** `v0.4` in the bottom-left of the pause menu and the title
  screen. The in-game build tag still says "Build 0.4".

### 2. Boot
- **Content card** on black, 4 s, any key or click skips: "contains loud
  sounds, screams and flashing light. / play with headphones, in the dark."
  Lowercase, the game font.
- **Brightness screen, first launch only:**
  - two crack symbols on black, the left one dark and the right one darker;
  - "turn it down until the left one is barely visible.";
  - left / right or drag the slider, enter for done.
- **The slider is a gamma curve on the final image:** a layer over everything,
  the game, the UI and the menus. It's saved to `user://settings.cfg`, and
  settings -> brightness opens this screen again.
- **Verified: brightness doesn't reveal anything.** brightness_test renders each
  creature in the dark, torch off, at 1.0 and at max, with and without its Light
  Only parts drawn:
  - spider, ceiling arm, leg, lure and the Thing: **0 px** at 1.0 and **0 px**
    at max, so nothing is revealed;
  - the control, the same parts in the torch beam: 92-1964 px.
  - Light Only parts outside a light aren't drawn at all, and a gamma curve
    keeps black black.
- **One thing you should know:** the Thing's dark *silhouette* does show in the
  dark, at any brightness. That's the night pass from the night-pass round
  ("darkness hides detail, not existence"), not the slider. Brightness lifts it
  exactly as much as the walls around it. If you now want it fully beam-only,
  say so: it's a one-line change.
- **Audio categories (for the settings' volumes):** Effects / Ambience /
  Creature buses under Master.
  - Every positional sound goes to its category's world bus (same reverb as
    before).
  - Far calls and through-the-wall sounds go to Creature.
  - The hum, drips and drone go to Ambience.
  - Anything that used to go straight to Master now goes to Effects.

### 3. Title screen (live, in the engine)
- **The game's own tiles:** black rock, a jagged crack running down into the
  dark, and warm light bleeding up out of it:
  - a flickering light deep in the crack, its shadows cast by the rock;
  - a warm fan of light at the lip;
  - a soft additive glow over the crack.
- **Embers** drift up out of it and cool as they rise.
- **The worker** stands small at the lip with his back to us, head tipped,
  looking down.
- **The mouse is the torch:** you're behind him holding it, and its light lands
  on the rock where you point. It trails the mouse a little.
- **Bottom left:** "it's warm down here" in the game font, then a blinking block
  cursor. **v0.4** is bottom right.
- **Menu:** continue / new shift / settings / controls / credits / quit.
  - Plain lowercase text, no boxes.
  - The selected item warms (grey to ember orange) and a quiet tick plays when
    it moves.
  - Keys: up / down, enter. The mouse works too.
  - continue is greyed out with no save.
- **Sound:** the hum and far drips only (the drips are positional, off down
  there). No music.
- **Never the Thing:** there are no creature nodes in the title at all
  (title_test checks this).
- **Once per launch:** after 60 s with no input, three slow taps from
  somewhere below.
- **Credits** scroll from CREDITS.md (part 7). The settings menu is the same
  one as the pause menu's (part 5).

### 4. Save / continue
- **One slot, written at every checkpoint.** It goes to
  `user://save.json` (%APPDATA%/its_warm_down_here/save.json on Windows).
  - Every checkpoint now goes through `GameState.set_checkpoint`.
  - The save waits for a quiet moment: never mid-door-fade, mid-death or held.
- **What it keeps, beyond what the beta savestates already kept** (levers,
  doors, triggers, used-up Lures / glimpses / the leg, the lesson, the shop and
  trips, the voice's spoken lines, the Thing):
  - the doors that lock behind you (the basement door: locked, for good,
    slams);
  - the return routes used;
  - the screams used;
  - the flooded section's beats;
  - the drained Channel (already kept);
  - the voice's reactive count and hiding memory;
  - the run's counts.
- **"continue"** puts you at the last checkpoint the way a death does
  (creatures back where they start) and skips the opening line.
- **"new shift" with a save** asks "start a new shift? your last one will be
  lost." (yes / no, and no is selected first).
- If a save is from a build with a different level layout, it's refused and you
  get a new shift.
- **Test** (savegame_test): progress, a real checkpoint trigger, quit to title,
  continue. Every node matches the save, as do the locks, routes, screams,
  drained water, beats and lines. For 8 s after continuing, no line is said
  twice and no new scream plays.

### 5. Settings + pause
- **Settings** (title and pause; the same plain text look), saved to
  `user://settings.cfg` as you change them:
  - volume: master / effects / ambience / creature (the part 2 buses);
  - fullscreen, vsync;
  - brightness (opens the brightness screen again);
  - text size for the bottom text: normal / large (1.4x);
  - screen shake on / off;
  - keys.
  - **No text speed setting.**
- **Keys:** pick an action and press the new key or mouse button.
  - It replaces the first binding; the second key (the arrows) stays.
  - A key another action had gets swapped, so nothing is ever left unbound.
  - Changes go to the InputMap and settings.cfg, so the controls panel and the
    NIGHT SHIFT CHECKLIST follow. Reset to defaults is there too.
- **Pause (esc):** resume / restart from checkpoint / controls / settings /
  quit to title.
- **Everything stops while paused,** including the things that used to keep
  running in real time:
  - every gameplay timer (35 of them: door slams, death fades, the voice's
    waits, the lever doors);
  - the game clock;
  - the voice's queue clock.
  - **A Cable's hold and holding your breath stay frozen** while paused, so
    pausing can never skip a hold (pause_settings_test: 4 s paused = 0.00 s
    of hold).
- F3 shows the save (`SAVE: autosaved Nx, last at ...`) and a SETTINGS line.

### 6. Temperature (atmosphere only: no UI, never explained)
- **The top (shop + zone 1): cold.**
  - Breath fog every ~3 s. After running it's bigger and quicker (every
    ~1.6 s for 4 s).
  - **None while you hold your breath**, while hidden, or under the water.
  - The puffs draw over the zone's darkness, like the water's rings, so the
    dark doesn't swallow them.
  - Frost on the first pipes. The level had **no pipes in zone 1** and one in
    zone 2, so I added pipe runs under the ceilings in B1-B3 and Z2-1..3
    (decor only, no collision).
  - Zone 1's darkness went from warm grey to cold grey-blue; the shop was
    already blue.
- **Zone 2: neutral.** Condensation drops swell under the pipes and fall (a
  drip sound if you're close). The breath fog fades out across the zone
  (1.0 at its left edge, 0.5 in the middle, 0 at the right).
- **Zone 3 / the water:**
  - The water already steamed (the flood round): kept as is.
  - The first time you step in, W: "why's the water warm".
- **Zone 4:**
  - Heat shimmer: a screen-bending shader in strips along every zone 4 floor,
    ceiling and end wall, strongest at the surface.
  - Sweat beads run down the walls; they glisten in the torch.
  - A warmer tint.
  - A low-pass on the whole Ambience bus.
- **Gauges** read **4, 11, 19, 28, 37** in the order you reach them:
  - B1 (zone 1);
  - Z2-1 (zone 2);
  - A1 (zone 3's first room);
  - F3 (the end of the flooded section);
  - D1 (zone 4).

  Nothing comments on the 37.
- **T's bait, zone 3 on:**
  - "come get warm" when you stand at the water's edge for 3 s;
  - "it's nicer down here" when you walk back towards the shop for 6 s.
- **The title drop is now T's** (it was W's).
  - It's still the zone 4 arrival line, and the only line that says "it's warm
    down here".
  - The bait lines never say it. temperature_test checks there's exactly one
    line with those words.
- F3 has a TEMPERATURE line: cold / cool / neutral / warm, the breath
  interval, the nearest gauge, and the zone 4 effects.

### 7. Credits
- Lowercase text scrolling slowly over black, with the hum underneath.
  Opened from the title; any key goes back.
- **Read from CREDITS.md** (shipped with the export). "a game by [NAME]" is a
  placeholder: put your name in CREDITS.md.
- **Licences:**
  - The game font is **Open Sans SemiBold, Godot's built-in default font**
    (confirmed from the engine). It's OFL 1.1, so `licenses/OFL.txt` ships.
  - Godot's MIT licence (`licenses/GODOT.txt`) and every library inside the
    engine (`licenses/THIRDPARTY.txt`) ship too.
  - All three files are generated from the engine by tools/write_licenses.gd,
    and the export preset includes `licenses/*`.
- **Audit** (tools/audit_credits.py): **36 of 36** sound files have a licence
  entry, and there are no font files in the project.
- **What I can't trace:**
  - **Which BigSoundBank sound each recording came from.** The licence (CC0)
    is as you told me, but the source pages aren't written down anywhere. If
    you have them, add the links to CREDITS.md.
  - **The Pixabay screams** (scream_distant_1-3, scream_wall_1-2,
    scream_warped_1) **still aren't in the repo**, so I can't check them. Their
    licence is the Pixabay Content License, **not CC0**. It's free to use with
    no credit needed, and they're credited anyway.
  - Four recordings are in the files but unused (creature_breath_fast,
    creature_wheeze, wail_deep_slow, wail_through_wall). They're credited
    anyway.

### Tests
- **New tests:** boot, brightness (renders), title, savegame, pause_settings,
  temperature, credits, and **flow**.
- **flow_test** runs the whole loop by key presses, like a player: boot ->
  content card -> brightness -> title -> new shift -> zone 1 (autosave at its
  checkpoint) -> esc -> settings (master -10%) -> esc -> esc (resume) -> esc ->
  quit to title -> continue. Then:
  - you're at the checkpoint, in zone 1;
  - every keyed node, line, lock, route, scream and beat matches the save;
  - the settings survived.

  **It passes.**
- The full old suite passes too.

### Windows export with the icon
1. Godot 4.4.1: Editor -> Manage Export Templates -> Download and Install
   (4.4.1 stable).
2. Put your icons at `art/icon/icon.png` (the project icon) and
   `art/icon/icon.ico` (the exe). Give the .ico several sizes, 16-256 px; the
   placeholder has 16/32/48/64/128/256.
3. Project -> Export: the **Windows Desktop** preset is already there
   (export_presets.cfg).
   - Its icon is `res://art/icon/icon.ico`, with "Modify Resources" on.
     **Correction (Build 0.7): this used to say you don't need rcedit. Wrong.**
     Godot 4.4.1 still runs rcedit for the icon and version info. Without it
     the export finishes "with warnings" and the exe keeps the Godot icon. Get
     rcedit-x64.exe (github.com/electron/rcedit releases) and set Editor
     Settings -> Export -> Windows -> rcedit to it. See "Windows exe" at the
     top for how the 0.7 exe was made without it.
   - The .pck is embedded. The licences, CREDITS.md and CONTROLS.md are
     packed; the tests and tools are left out.
4. Export Project -> `build/its_warm_down_here.exe` -> untick "Export With
   Debug" for a release build.
5. **If the icon doesn't show in Explorer,** that's Windows' icon cache: copy
   the exe to a new folder or rename it, and it'll refresh.
6. From the command line:
   `godot --headless --path night-shift --export-release "Windows Desktop" build/its_warm_down_here.exe`

### Changed on purpose (tell me if you want it back)
- **The title drop is T now** (it was W, from the revamp). You wrote "T's
  zone 4 line", so I did that.
- **The torch on the title is a spot of light where you point**, not the
  in-game cone from his hand. He has his back to us, so we're the one holding
  it.
- **Pausing now freezes things that used to keep going:** all 35 gameplay
  timers (door slams, death fades, the voice's queue). Before this, a
  `create_timer` kept ticking while paused.
- **A continue puts creatures back like a respawn**, not where they were when
  the checkpoint was saved.

## Earlier: Build 0.3a hotfix

### 1. The softlock (blocker): timed doors, levers, the drain

**Your bug:** C4's timed door (zone 3b) opened for 7 s, then shut, but its
lever stayed pulled, and a pulled lever can't be pulled again. After that the
door could never open: trapped on the lever side, or after a death in front
of it.

**The rules now, for every timed door, lever and drain:**
- a) **When a timed door shuts, its levers reset** (they clunk back) and can
  be pulled again.
- b) **A timed door never shuts while you're in the doorway or within 24 px**
  of it. The Channel never refills (there's no refill at all).
- c) **The far side of a timed door has its own red release handle** (hold E,
  0.6 s). No side of a door is a dead end.
- d) **Once you've gone through** (40 px past it, on the far side) **it stays
  open for good.** The drained Channel stays drained for good: through
  deaths and through savestates (a savestate made after draining used to
  bring the Channel back full with its lever already pulled: another trap,
  fixed).
- **The inventory:**
  - C4's timed door: the only one. Its lever is at C4 on the left and the new
    handle is on its right.
  - Z2-5's lever opens Z2-6's passage door: it stays open, no timer.
  - The Pump Room lever drains the Channel: permanent.
- **Esc -> Restart from checkpoint** was already on the pause menu, and still
  is.
- **New test (reach_test):**
  - it walks C4's door through every case: shut and re-pull, standing in the
    doorway, shut with you on the far side (the handle), and through then
    back;
  - it walks the drained Channel both ways, plus a death and a savestate;
  - it audits the whole level: from every room of every trip, the way on (the
    next stairs up, or the ending) is reachable, with timed doors shut and
    one-time things (the boards, the passage door, the drain) counted as used
    only if you had to use them to be there. **No traps found.**

**How to get to the timed door (zone 3b, C4):**
1. Play the shift, take the stairs down, zone 1, the boards, zone 2 (the
   passage door lever is in the Cable room, Z2-5). Up the stairs at the end
   of Z2-6 (trip 1).
2. In the shop, go back down. On the basement landing (B1) take the "deeper"
   door: zone 3a (A1-A5). Up the stairs at the end of A5 (trip 2).
3. Back down again, the deeper door again: **zone 3b**:
   - C1, then the flooded section (the Pump Room lever drains the Channel);
   - the Far Side, C2, C3, then **C4**. The lever is on the left; the timed
     door is past it (the light dies when you pull it).
4. **F5 a savestate in C4 before you pull it**, then try to break it:
   - pull it and wait on the lever side till it shuts, then pull it again;
   - stand in the doorway;
   - get shut out on the far side and use the red handle;
   - go through and come back.
5. Through the door, up the stairs at the end of C4 (trip 3) and down again
   for zone 4.

### 2. The basement door locks behind you

- **Every time you go back down** (trips 2, 3 and 4 down; not the very
  first time):
  - a few steps down the stairs, the door at the top SLAMS shut behind you
    (a loud slam, the camera jolts);
  - the lock clicks;
  - the handle rattles hard from the other side for ~2.5 s;
  - then silence. Never explained.
- **Try it:** climb back up and you stop just short of the top. The handle
  won't turn: a short rattle, nothing said.
- **The trips back up come out somewhere else:**
  - trip 1 (end of zone 2): a service hatch in the storeroom floor;
  - trip 2 (end of zone 3a): a ladder ending behind the counter;
  - trip 3 (end of zone 3b): the chest freezer, the lid up.
  The basement door is open again, and the stairs down are the only way on.
  (W "you left the door open" on the first one lands differently now.)
- **The last time down (for zone 4) it locks for good:** two lock clicks.
- **No new softlock:** once it slams, your checkpoint moves to the bottom of
  the stairs, so a death or a restart never puts you in the shop with the
  door locked.
- **You said "the last time (going down for zone 3)"**, but the last trip
  down is the one for zone 4 (trip 3, after zone 3b). Locking it for good any
  earlier would trap you in the shop, so I lock it for good on the zone 4
  trip.
- **Test (shop_trips_test):**
  - every trip back up comes out of its route, the door is open, and it
    slams and locks a few steps down;
  - climbing back up stops and rattles with no voice line;
  - the stairs still lead down to the landing and the deeper door;
  - locked for good the last time; no slam the very first time.

### 3. Keybinds

- **Generated from the real InputMap** (scenes/ui/controls.gd): change a
  binding and every list follows. Esc was hardcoded; it's an action now
  ("pause"), so it's on the list too.
- **The NIGHT SHIFT CHECKLIST**: a laminated sheet pinned on the wall just
  left of the till. Walk up to it and press E to read it full-screen (the
  game pauses): a red header, a tick box per control ("torch: left click",
  "hide: e", "hold your breath: shift"...), in the game's font. E or Esc puts
  it back.
- **The pause menu (Esc) has Controls** (with notes: "run: shift (loud)"...).
  Esc goes back to the menu, Esc again resumes.
- **CONTROLS.md** (for the itch.io page) is written by the same code: run
  `godot --headless --path . -s res://tools/write_controls.gd` after changing
  a key and it rewrites itself. The test fails if it's out of date.
- The ladder behind the counter (part 2) moved one tile, to be really behind
  the counter (it was by the shelves).

### 4. Screams, a new line, decals

**The files aren't in the repo.** audio/creature/ has no scream_*.ogg, and
there's no art/decals/ folder (not on this branch or main). I couldn't reach
your machine. **Push them (or drop them in the repo)** and they just work:
the code looks for exactly these paths.

- **Screams** (scenes/levels/scream_director.gd), used RARELY:
  - **at most 3 in a whole playthrough**, never the same one twice;
  - **never while you're in the water** (anywhere in the flooded section);
  - at least 2 minutes apart, and never with the Thing near (it isn't it).
  - **scream_distant_1-3:** a one-off in a long empty stretch of zones 2-3
    (45+ s since anything happened), positional, 700-1000 px away on the
    Distant bus.
  - **scream_wall_1-2** (once each): you're hidden in a spot in zones 2-3
    for 3+ s, and it comes from just the other side of the room's wall
    (muffled).
  - **scream_warped_1:** once, in zone 4. One of the 3 is kept back for it
    (zones 2-3 stop at 2).
  - **scream_close_1** is not used.
  - A missing file is skipped. F4 shows `SCREAMS: n/3 used (...)`, when the
    next is allowed, and which files are missing.
- **New line, T: "that's just the pipes"**: 3-5 s after the first distant
  scream, through the global cooldown like any line (if the voice is busy it
  waits up to 12 s, then drops it).
- **Decals available (not placed, your call):** once you push them, Godot
  imports anything in art/decals/ when the project opens. Nothing places
  them.
  - "HELP RUN SOS" written in blood: art/decals/ (not in the repo yet)
  - a blood splatter sheet: art/decals/ (not in the repo yet)
- **Test (scream_test)** with silent stand-ins for the files:
  - the distant one in an empty stretch, then T "that's just the pipes";
  - nothing for 2 minutes after;
  - never in the water;
  - the wall one from outside the room;
  - zones 2-3 stop at 2; the warped one in zone 4; 3 in all;
  - no repeats; scream_close_1 never.

## Earlier: Build 0.3, the flooded section

Savestate tip: F5 on the Edge (F1) before you go in.

Zone 3b (the second trip down) now goes C1 -> the flooded section -> C2.
Light doesn't go through the water, and something lives under it. It's
never seen.

1. **The Edge (F1):**
   - a dry landing and a checkpoint;
   - a FUSE BOX sign pointing into the water;
   - a stairwell stepping down into black water.
   As you reach the stairwell, the first ping comes from far across the
   Pool: a ring crosses all of it, a floating box bumps as it's hit, and
   something swirls towards the box. W "don't move when it calls". A few
   seconds later the door behind you creaks: the Thing is coming through.
2. **The water:**
   - **Depths:**
     - ankle: normal;
     - waist: 60% speed, no sprint, no crouch;
     - chest: 40% speed, the torch held up (it can't point into the water).
     - Stamina is frozen in waist and chest water.
   - **Look:**
     - black, nothing visible below the surface, your legs gone at the
       waterline;
     - a shimmer where the torch hits it, faint steam in the beam (it's
       warm);
     - wakes at your legs.
   - **Sound:**
     - walking: quiet sloshing; faster: loud splashes, and creatures hear
       them; standing still: silence;
     - the ambience bed drops lower and darker, with echoing drips and the
       odd deep gulp from under the water.
3. **The rule:** a tick, then a ping (a low wet click from under the water)
   and a pale ring spreading across the surface. **If you're moving when the
   ring reaches you, it knows exactly where you are. Stand still and it goes
   through you.**
   - The ankle-deep shelves are the only safe pauses: there it can't find or
     reach you.
4. **What it does:**
   - drifts; comes to look if it hears splashing (pinging faster);
   - **hunts** if a ring catches you moving: rapid wet clicks, a fast wake
     towards you;
   - strikes only if its last ring caught you moving: rings converge, the
     surface bulges, you're pulled under (the view dips into the black), cut
     to black, 2 s of silence, the checkpoint;
   - stay still through 3 rings and it loses you;
   - get up on a shelf and it circles at the edge, then drifts off.
   - The longer you're in the water and the closer it is, the faster the
     rings come.
   - Now and then something brushes past your legs (harmless).
5. **The Pool:**
   - the first stretch is calm, with wide gaps between pings;
   - mid-pool the torch flickers and the pings speed up.
6. **The Pump Room (the door on the last shelf):** the lever is just above
   the waterline. **Hold E for 3 s.**
   - Pulling is loud: it comes hunting, into the Pump Room.
   - Pulling counts as moving: let go and freeze when a ring is coming. The
     pull is kept.
   - It drains the Channel.
7. **The Channel (F4):** chest deep, slow, narrow. The pings come from behind
   you, closer and closer. T "you're nearly there" gets struck through, and
   W "don't stop" appears underneath.
8. **The Far Side (F5):** dry steps up, a checkpoint. Silence. One last ping
   behind you... then the Thing's taps, somewhere ahead.
9. **The Thing won't go into water deeper than your ankles.** It stops at the
   edge, paces and watches. Come back out on its side and it's waiting.
10. **Deaths here aren't a clean reset:** a floating box has moved, or the
    vest, or the crisp packet. Second death in the water: W "you moved".
11. **Never explained:** a drifting crisp packet, a hi-vis vest snagged on a
    pipe, and a torch on the bottom whose glow dims over ten minutes.
12. **F3:**
    - `WATER:` its state, where it is, the time to the next ping, how far
      the nearest ring is from you, what the last ring found, and your depth
      and speed against the threshold (MOVING / still);
    - a marker for it under the water (F3 only).
    **F4:** `THE WATER:` time in it, rings survived, caught moving, deaths
    here, the pressure, and what moved after the last death.

**Bot report: the flooded section only** (START=z3b FLOOD_ONLY=1, from C1
to C2):

- **The careful bot, 12 seeds:** it reads every ring and the tick, freezes
  0.45 s before each ring, and moves between them.
  - Deaths in the water: **0 in 12 runs.**
  - Crossing (Edge to Far Side): **68-74 s, average 72 s**, about 60 s of it
    in the water.
  - The lever: 6-10 pulls (bursts between rings). It set off a hunt 2-4
    times a run, and the bot froze and lost it every time.
  - Rings: ~36 survived a run; caught moving 0-1 times a run (it froze
    through those and lost it).
  - Stuck: never.
- **The sloppy bot, 8 seeds:** a stand-in for a person. It reacts only
  0.2 s before a ring, misses the tick 40% of the time and doesn't notice
  1 ring in 5.
  - Deaths: **1, 1, 5, 7, 7, 10, 15, 22** (about 8.5 a run).
  - Crossings: **83-747 s**.
  - Where they happened (68 in all): 37 in the Pool, 18 in the Channel, 13
    at the lever.
- **What that says:** the rule is fair and learnable (the careful bot never
  dies). It's harsh on sloppy play, because every death sends you back to
  the Edge, even after you've pulled the lever. See Decisions.


## Earlier: Build 0.2, the bottom text revamp

**Don't read the script first.** Play it cold and see if you work out the two
voices on your own: that's the whole idea. Then come back to this list.

1. **Two voices, never named:**
   - **W (the worker):** types like a person. Uneven speed, the odd pause
     mid-line, and about 1 line in 4 has a typo that gets backspaced and
     fixed.
   - **T (the Thing, imitating the worker):** types perfectly. An even 55 ms
     a letter, a hair wider (+1 px a letter) and a touch brighter, and now
     and then a single letter flickers wrong for one frame.
   - T's lines are always lies. It should be subtle: you notice it on the
     second or third lie, not the first.
2. **Presentation:**
   - lowercase, the pixel font, near the bottom;
   - a faint hiss while it types, no beeps, a soft key tap on backspaces;
   - a full stop in the script is a beat in W's typing, never shown.
3. **The interruption** (zone 3, hidden with it still in the room): T starts
   "you can come out now". About a second in, mid-word, it's wiped in a
   rattle of backspaces and W types "don't".
4. **The strikethrough** (Round 2's Channel, coming in 0.3): T "you're nearly
   there" gets a line drawn through it, left to right, and W "don't stop"
   appears underneath. The render strip shows it now.
5. **Zone 4:**
   - "it's warm down here" is the title drop: 2 s of silence first, a 6 s
     hold.
   - "we're nearly there" (the first "we") starts the blend: W's typing
     evens out and stops making typos, T's letters start to drift.
   - The last sign gets T "follow the signs", then W "there isn't a fuse
     box", "there never was", and the last line before the ending is T
     "you're alone tonight".
6. **The script:** every trigger is as you described it. The old lines are
   gone, including "stay low", "don't stand under it", "the switch is loud",
   "you're doing so well" and every duplicate "it can see you".
   - "there's a fuse box downstairs" now plays at the boarded panel (it used
     to play in the shop).
   - The voice no longer teaches the Cable ("light" is gone).
7. **Reactive lines,** at most 4 a playthrough:
   - "you've been here a while": still 40 s
   - "why are you running": running half the time
   - "stop checking": the CCTV 4+ times
   - "you like it under there": under shelves twice
   - "not that one": died to a Lure, said at the next real light
   - T "again": died twice in the same spot
8. **F3:**
   - `VOICE: last [W/T] "..."`, the cooldown, the queue and the blend;
   - `armed:` lists the lines whose triggers are live right now.

Render strip: `voice_strip.png` and `voice_clip.mp4` (sent with this build).

## Earlier: Build 0.1, Round 1 (zone 2 fairness)

Start a new run, or F9 a savestate from before the hiding lesson. F3 shows
the new bits (see the end of this list).

1. **The three doors out of the lesson room (Z2-4) each have a hiding spot on
   the far side, round a low beam:**
   - through to Z2-3 (the radio room): a pallet, ~2.6 s walk to the left
   - through to Z2-5 (the Cable room): a tarp, ~2.8 s walk to the right
   - through to Z2-6 (the room with the passage door): a cupboard, ~2.3 s
     walk to the right. The passage door moved 4 tiles right to make room,
     and Z2-6 is a taller room now.
   - The beam is just inside each door, 48 px off the floor. You walk under
     it standing.
2. **"Door, break line of sight, hide" works:** get chased in the lesson
   room, go through one of those doors, sprint round the beam, get in the
   spot.
   - These three doors are **tight**: it has to fold right down to get
     under the beam, so it comes out of them **2.6 s** after you (other
     doors: 1-1.5 s). That's just enough to sprint to the spot and be in
     before it's through.
   - It comes out, can't see you, searches round the door and walks off.
     If it wanders past your spot, hold your breath when it's close.
3. **It can't see:**
   - while it's folded in a doorway (the 0.9 s it takes to unfold);
   - while it's bent double under one of those beams (face to the floor).
   It still hears.
4. **Hiding rule change (my call, check it):** a hide only counts as "it saw
   you go in" if it SAW you, was staring at you (the scream moment), or was
   right on your heels (within 64 px). Before, hearing you from anywhere
   while it chased you counted, so it "saw" you dive into a spot through a
   wall. It still comes to where it heard you, and still hears you breathe.
5. **Door adrenaline:** a door costs no stamina (it never did), and coming
   out of one gives you +15% stamina, at most once every 10 s. Run, door,
   run.
6. **The first door it follows you through after the lesson creaks open
   slowly:** a 2 s groaning creak (instead of 0.5 s) before it comes out.
   Once. After that, normal.
7. **F3:**
   - `door adrenaline (+15%): ready / in N s` on the stamina line;
   - `first door after the lesson, 2 s creak: lesson not done yet / armed / used`;
   - tight doors are marked in the SECTION doors list
     (`(tight: it's 2.6 s behind you)`).
   - F4: `DOOR ADRENALINE: N rush(es) this run`.

**Bot report: 12 runs of zone 2 only** (seeds 11, 29, 47, 83, 101-108;
starting at the top of zone 2, stopping when it climbs out of Z2-6). After a
door with the Thing behind it, the bot sprints for a spot out of sight of
that door, like a player who's learned the trick.

| seed | zone 2 catches | escape-door chases | hid in the new spot | safe 20 s later | new-spot hides: it came close and went past / never came close / caught in them |
|---|---|---|---|---|---|
| 11 | 3 | 6 | 6 | 6 | 11: 3 / 8 / 0 |
| 29 | 4 | 11 | 11 | 9 | 13: 3 / 7 / 3 |
| 47 | 4 | 3 | 3 | 3 | 3: 0 / 2 / 1 |
| 83 | 0 | 0 | - | - | 0 |
| 101 | 4 | 4 | 4 | 4 | 6: 4 / 2 / 0 |
| 102 | 4 | 10 | 10 | 10 | 11: 3 / 8 / 0 |
| 103 | 0 | 1 | 1 | 1 | 1: 0 / 1 / 0 |
| 104 | 4 | 3 | 3 | 3 | 5: 1 / 4 / 0 |
| 105 | 0 | 0 | - | - | 0 |
| 106 | 0 | 0 | - | - | 0 |
| 107 | 4 | 9 | 9 | 7 | 17: 7 / 6 / 4 |
| 108 | 2 | 8 | 8 | 8 | 17: 7 / 10 / 0 |

- **The door fix works.** 55 chases through the three escape doors with the
  Thing behind. The bot made it into the new spot all 55 times, unseen, and
  was safe 20 s later 51 times (93%).
  - The 4 that went wrong: it searched round the spot long enough that the
    bot's 4 s of breath ran out.
  - Two of those were an edge case: the Thing was already squeezing into
    that door when the bot ran through it, so it came out ~1 s behind.
- **The new spots: 84 hides.** 28 it came close and walked past, 48 it never
  came close, 8 caught in them (4 the cases above, 4 long hides in a room it
  kept patrolling).
- **Zone 2 catches: 29 in 12 runs (2.4 a run). Your target was at most 1 in
  12: NOT met.** Where they happen:
  - **18 in the lesson room itself (Z2-4):** 12 hidden in its tarp, 6 in the
    open. It's the hub (the route crosses it four times) and its only spot is
    the lesson tarp, 32 px from a door and in sight of all three.
  - 4 after an escape-door chase (above).
  - 4 hidden for a long time in a room it kept patrolling (it hears you
    breathe on some pass).
  - 3 in the open in Z2-6, no door involved.
- **A catch with no hiding spot reachable before it came through:** 11, all
  in Z2-4, when it followed the bot back INTO the lesson room. None through
  the three escape doors.

The next fix is in the lesson room, not the doors (my suggestion is under
Decisions to check).


## Earlier: Stalker rework, Phase D (scarier) + the bot report

Headphones for this one.

1. **It sees you:** a short sting, its scream (the creature call, close and
   clear now, not distant), and its head snaps round to you. Every time a
   chase starts.
2. **During a chase:**
   - All ambience drops out: the hum, drips, distant calls and the drone.
   - A heartbeat comes in and builds, faster and louder the longer it's on
     you and the closer it gets.
   - Your own breathing gets ragged on top (or the sprint panting, if you're
     out of breath).
3. **You lose it** (out of its sight and hidden or still in the dark):
   - The heartbeat stops dead and there's total silence for 3-4.5 s. Not even
     its feet.
   - Then its footsteps again, somewhere close, still searching.
4. **Zone 4:** it isn't down there until the climax brings it in from behind
   you. Die in the climax and the climax runs again (it doesn't stay loose in
   zone 4, which has no hiding spots).
5. **Esc -> Restart from checkpoint** in zone 4 does the same.

**Bot report, 8 runs on the final code** (seeds 11, 29, 47, 83, 101-104):

| seed | time | chased | caught by it | spot hides: saved / it never came close / caught hidden | it followed you through a door | ghosted |
|---|---|---|---|---|---|---|
| 11 | 9.7 min | 8 | 3 | 6: 3 / 3 / 0 | 12 | - |
| 29 | 14.7 min | 16 | 8 | 7: 2 / 2 / 3 | 22 | z2, z3a |
| 47 | 7.9 min | 7 | 2 | 3: 1 / 1 / 1 | 9 | - |
| 83 | 5.9 min | 2 | 0 | 3: 2 / 1 / 0 | 1 | - |
| 101 | 14.2 min | 11 | 6 | 10: 3 / 5 / 2 | 14 | z2 |
| 102 | 11.2 min | 12 | 6 | 6: 1 / 4 / 1 | 12 | - |
| 103 | 6.9 min | 6 | 2 | 4: 2 / 2 / 0 | 4 | - |
| 104 | 6.6 min | 4 | 2 | 3: 1 / 1 / 1 | 2 | - |

- **Chased 8.3 times per run** on average (2-16). 6 of 8 runs hit your 4-5+
  target; 83 and 104 got through quickly with few encounters.
- **It caught the bot in 29 of 66 chases (44%)**, 3.6 deaths a run. Zone 4
  is 1 death a run: the third Lure's bite, not the Thing (the climax is
  survived now).
- **Hiding: 42 spot hides.**
  - 15 saved it: it came within 46 px and walked on.
  - 19 it never came close.
  - **8 caught hidden**, mostly the bot hiding with it in sight, or breathing
    as it lingered.
- **It followed the bot through a door 9.5 times per run** (1-22). Of
  those, the bot hid on the other side before it came out 10 times in all.
- **Hard spots:** zone 2 after the lesson (it ghosted z2 in 2 runs, 3-4
  deaths each) and A3. In zone 2 the bot often flees through a door with
  the Thing close; it comes out 1-1.5 s later, the bot's sprint is spent,
  and zone 2 has few spots near doors since we cut them.

## Earlier: Stalker rework, Phase C (doors and ladders)

F3: the Thing's NEXT shows "ducking into a door", "climbing the ladder (up)",
"Behind the door (following you)".

1. **It follows you through any door** if it's hunting you OR it heard you
   use the door (within ~260 px).
   - Close (within ~150 px): it comes out of your door 1-1.5 s after you. You
     hear the creak, see the door swing open, and it ducks through, head
     first.
   - Further away: it walks to the door and comes through when it gets
     there. Nothing teleports.
   - Heard but not hunting: it comes through searching ("heard you go
     through a door"), not straight at you.
2. **It uses doors on its own while patrolling.** You'll hear doors creak
   open and bang shut in other rooms, muffled through the rock, and it can
   turn up anywhere. In your room the door sounds are clear.
3. **It climbs ladders,** slower than you (22 px/s, you 40). The staff room
   (Z2-2) and the A3 alcove (A4) aren't safe from it any more. Its blades
   hook over the rungs.
4. **Heavy doors don't stop it:** a shut one between you (the C4 timed door
   after it's closed) it forces open with a crack and comes through.
5. **Only the climax's final door (D3 -> D4) stops it.**
6. **It doesn't camp places it can't reach.** If you're past a crouch gap or
   A2's water step with no way round, it may spot you and rush the edge,
   then give up after ~4 s and go elsewhere. For 20 s after that it ignores
   you while you're still out of reach.

## Earlier: Stalker rework, Phase B (relentless AI)

F3 on: the Thing's NEXT line says what it's doing ("heading for your area (1
door on the way)", "heard a switch: going there", "LUNGE wind-up (sprint!)",
"searching the area, moving on in x s", "comes looking for you in x s").

1. **It's loose after the hiding lesson (Z2-4), for the rest of the game.**
   - After the lesson it starts in the room the lesson's Thing left into, and
     it's never asleep again: not after a death, not between trips (going up,
     it waits down in the next zone, awake).
   - Zone 2 is now dangerous after the lesson. The old eye/silhouette
     glimpses retire once it's loose.
2. **It comes looking for you every 20-40 s**, to your general area (not your
   spot), through doors if you're in another room: it walks to the door,
   ducks in, and ducks out of the other side ~1 s later.
   - It can't use crouch gaps, A2's water step, or a heavy door that's shut,
     so those are real escapes.
3. **No pacing gate:** it never turns away from you on purpose any more, and
   its moments don't hold back the other creatures either.
4. **It checks every noise:** a switch, the boards, a door you use (now a
   noise too). It walks over ("heard a switch: going there") and searches.
   Your own footsteps, running, climbing or a gasp give YOU away: it comes
   straight at you.
5. **You can hear it from far away:** its taps and the drag carry ~1100 px.
   In your room they're clear; from the next room, muffled (low, dull,
   through the rock). Close your eyes and point at it.
6. **The torch gives you away:** torch on in its line of sight (up to 420 px)
   and it sees you at once. Torch off, keep still, and it doesn't see you,
   even close.
7. **Chases:** it runs at 75 px/s, in tunnels and rooms alike. You walk 55,
   sprint 100 for ~6 s, then you're out of breath: a jog at 68 (slower than
   it), heavy panting (it can hear that if you stop close by), until your
   stamina's back to half.
8. **The lunge:** within ~30 px in a chase it rears back with its blades up
   (a short wind-up), then throws itself at you. Sprint away during the
   wind-up and it misses. Stand there or walk and it gets you.
9. **Losing it:** break its line of sight (a door, a crouch gap, distance
   past 420 px) AND hide or keep still in the dark. Then it searches where
   it lost you for 8-12 s and moves on. Keeping still in plain sight while
   it's hunting you does NOT work.
10. **Hiding rules are the same** (it saw you go in = it pulls you out).

## Earlier: Stalker rework, Phase A (size + always visible)

Phases B (relentless AI), C (doors and ladders) and D (scarier) come next.
Its behaviour hasn't changed yet: only its size and how you see it.

1. **Size:** next to you it's ~70 px tall, about 1.6x you, still thin and
   spindly with the long legs, the blade arms and the one eye.
   - In the 64 px tunnels (B1, B3, Z2-3, A1, C1) it's hunched to ~56 px,
     bent forward with its head hanging in front.
   - In rooms it stands up straight. F3's last line shows its gap; its height
     follows it.
2. **Always visible:** torch off, it's a full black silhouette with a cold
   rim and the pale eye, at ANY distance (the old 60 px rule is gone).
   - The torch shows the skin and the detail.
   - Ceiling Arms, spiders and the leg are still torch-only.
3. **Ducking through doorways:** watch it come out of a door after you (get
   it chasing you in A3, go through a door, wait ~3 s; the timing changes in
   Phase C).
   - It comes out folded small, head low and forward out of the black, then
     the head comes up and the body unfolds after it, then it walks.
   - The hiding lesson's Thing (Z2-4) comes out of its door the same way.
4. **Crouched and still in a 64 px tunnel, it can still walk right over you**
   (its legs are longer now so the pelvis clears a crouched head).

## Earlier: the Cable softlock fix + no softlocks anywhere

F3 on. The Cable line shows, while it has you: escape %, time held (max 8),
distance to the gap, drag speed.

1. **Let a Cable grab you** (Z2-5: pull the passage lever and stand there).
   - The grab: you stumble towards it, the torch jerks, sparks, a short sting.
   - A dark ragged gap sits low in the wall under its fixing (it was always
     there; now you know what it's for).
2. **Do nothing:** it drags you towards the gap. Close to it, the Thing's taps
   come from inside. In ~5.5 s you're in it: the usual death, back to the
   checkpoint.
   - The first time a Cable grabs you in a run, if you're not free after
     1.2 s, the voice says "light". Once.
3. **Mash E:** every press yanks your leg (a lean and a kick, a small shake).
   - Fast mashing frees you in ~2.5 s. There's no bar: the coils visibly
     loosen and your leg pulls further out.
   - Stop pressing and it slowly drains (F3).
4. **Torch on it:** ~1 s frees you. **Aim at your own feet:** that counts (the
   test checks it). Torch + mashing: ~0.7 s.
5. **Esc = pause menu:** Resume, or Restart from checkpoint.
   - Restart works from anything: held by a Cable, mid-door, on a ladder, in
     the CCTV, hidden. ~0.8 s of black and you're at your checkpoint, free.
   - Esc while the CCTV is up closes the CCTV instead.
6. **Other fixes from the audit** (things that could hold you or break
   later):
   - The CCTV screen closes itself after 10 s.
   - Dying (or restarting) half way through a door, the stairs up or the
     "deeper" door: the death stays black and everything works after.
     Before, dying in the "deeper" door's fade could have sealed it for
     good.
   - A Lure bite that's started always lands, even if the pacing gate shut
     mid-lunge.
   - Loading a savestate from the pause menu unpauses.

## Earlier: beta savestates (test these alongside the fixes below)

For beta testers only. Turn them off for a release by setting
`ENABLED := false` at the top of `autoload/save_states.gd`.

1. **F5 saves, F9 loads, F6 picks the slot (1-5).**
   - A small "[beta] ..." message bottom right says what happened, e.g.
     "saved slot 2: A3 (zone 3, trip 1)".
   - F3 shows the keys, the slot, and what was last loaded.
2. **Save somewhere messy and load it.** For example: in A3 with the Thing
   patrolling near you, hidden in the shelf.
   - Loading reloads the scene and puts you back in the spot, hidden, with the
     Thing where it was (awake, same anger).
   - Done stuff stays done: power cut, shop jobs, panel boards, the passage
     lever and its door, one-shot lines and triggers, used-up Lures, the leg,
     the glimpses, the hiding lesson, the trip's shop and landing changes.
   - The opening "you're alone tonight" doesn't replay.
3. **Save mid-chase:** it comes back hunting you. **Save in zone 2 before
   Z2-4:** the lesson still plays when you walk in.
4. **Refused while the screen's busy:** fading through a door or up the
   stairs, dying, held by a Cable. The message says why.
5. **Testers' bug reports:** a slot is a readable JSON file in
   `user://savestates/`.
   - On Windows that's `%APPDATA%/Godot/app_userdata/<project>/savestates/`.
   - Ask testers to attach `slot_N.json`. Drop it in your own folder and press
     F9 to stand exactly where they were.
   - Saves from an older map won't load (it says so instead of loading
     wrong).
6. **Not kept**, these restart clean like after a death:
   - Ceiling Arms, Cables, spiders mid-move, anything mid-animation
   - the C4 timed door: it comes back shut with its lever reset, so pull it
     again

## Test this first: the fixes before Phase 5

F3 (Thing, creatures, HIDDEN, HIDING LESSON lines) and F4 (pacing) on.

1. **Zone 2 pacing.** F4's ENCOUNTER GATE line now says what it gates:
   "glimpses only (eye, silhouette, leg); teaching encounters always fire".
   - The teaching arm (Z2-1) and the Cables at the lever (Z2-5) always fire
     when you reach them, even right after another encounter.
   - The eye (Z2-3) and the silhouette (Z2-4) wait 25-70 s after the last
     encounter.
   - The leg lives in C1, which is zone 3, so it's on zone 3's 30 s gate.
2. **The Thing follows you through doors.** In A3 or C3, get it hunting you
   (hold your torch on it), then go through a back-wall door.
   - 2-4 s later the door behind you creaks open (you see it ajar for a
     moment), then its taps, and it steps out still hunting.
   - F3 meanwhile: "Behind the door (following you)", "coming through the door
     after you in x s".
   - Still standing in the doorway when it comes out = caught. Move, or hide.
   - Lose it on the other side: it searches that room, then patrols there.
   - Go straight back through while it's behind the door: it turns round and
     follows you back.
   - It doesn't follow through the climax's far door (D3 -> D4), out of a door
     locked on your side, or up a ladder.
   - Hide before it comes out: it didn't see you go in. Hide while it's
     watching you: it pulls you out.
3. **The hiding lesson**: Z2-4, the first time you walk in from Z2-3.
   - The tarp is right by you. ~6 s of taps and the drag behind the far (right)
     door, everything else silent, and the voice says "hide".
   - The door creaks open and it walks across slowly. It's once per run, so
     replay to try all three:
     - (a) hide, hold Shift as it comes over: it walks right over you and
       leaves through the left door
     - (b) don't hide: it notices you (sting, head snap) and chases you. Run
       out a door and it gives up there and goes back the way it came.
     - (c) hide but keep breathing: it stops over you and sniffs until you hold
       your breath
   - It never kills you. F3 has a HIDING LESSON line saying what it's doing.
4. **Hiding spots moved.**
   - Zones 1-2 (5): the shop freezer, under B1's stairs, the Z2-1 drain pipe
     (by the teaching arm), the Z2-4 tarp (the lesson), the Z2-5 cage (by the
     Cables).
   - Zone 3 (7):
     - A2: a pipe on the far side of the water (the Thing's side)
     - A3: the shelf, plus a cage by the far door
     - A5: a tarp by the door
     - C2: a tarp under the arm
     - C3: pallets near the door, the cupboard
   - Zone 4: none.
   - In the Thing's rooms you should never be more than ~150 px from one.
5. **Also fixed:** it no longer takes its 1.5-4.5 s listening pause right on
   top of a spot it didn't see you get into. It walks on over you. (The bot
   found this; details below.)
6. **PROGRESS.md:** Known bugs and Decisions to check are down to open
   questions.

## Previous checklist: Round 2, Phase 4 (hiding) + the new dark rule

F3 on: a HIDDEN line (spot kind, HOLDING BREATH x/4 s, SAW YOU GO IN yes/no,
how far your breathing carries) and the Thing's NEXT says "stopped outside your
hiding spot" / "coming to pull you out".

**The dark (your rule, done before this phase):**
1. **Torch off in zone 3: you can't see the Thing at all**, until it's within
   60 px.
   - Its silhouette fades in: barely there at 60, a clear shape at 20.
   - F3 draws a faint white circle at 60 px round it.
2. **The eye still glints from far away** when your torch points within ~30
   degrees of it (out to 340 px). Torch on it: full detail as before.
3. **Ceiling Arms, spiders and the leg in the vent are torch-only again.** Lure
   and Cables are unchanged. All the new animation stays.

**Hiding:**
4. **Where:** moved since, see the checklist above.
5. **Hold E right next to one to get in, E again to get out.** There's no
   glow, just the small interact hint when you're touching it.
6. **Inside:** the torch goes off and won't come on, and the view changes:
   - under shelves or pallets: the camera drops to the floor and the shelf
     blacks out the top, so its legs go past at eye level
   - a tarp: black but for the gap down the middle
   - a cage: the mesh, close up
   - under the stairs: slanted treads
   - a pipe: a round mouth
   - a cupboard: slats
   - the freezer: one crack under the lid
7. **Breathing:** you hear yourself breathe, slow when calm, faster and louder
   as tension rises.
   - It carries 8 px calm, up to ~36 px scared.
   - If the Thing's within that, it hears you.
8. **Hold Shift to hold your breath** when it's right there.
   - Max 4 s, then you gasp: loud, and it hears it across the room.
   - Let go early and you exhale quietly, but the 4 s doesn't reset. It
     refills as you breathe, and you need ~1 s of breathing before you can
     hold again.
   - Try tapping Shift to cheat it (you can't).
9. **If it didn't see you go in:**
   - it might stop outside (about 50 px off, out of breathing range) for 2-6 s,
     sniffing, head turned your way, then move on
   - when it walks over your spot, hold your breath
10. **If it saw you go in** (it was hunting you, could see you, or had just
    noticed you): it walks up and pulls you out. That's a death. Hiding isn't
    a panic button: break its line first, then hide.
11. **Did it feel tense or fiddly?** Is 4 s of held breath too short/long? Do
    the views read?

## Previous checklist: Round 2, Phase 3 (the level is a network now)

F3 on helps: its SECTION line says where you are and where each door goes.

1. **Back-wall doors:** stand in front of one, a small W appears, press W.
   - A quick fade, a creak, a clunk, and you're at the door it leads to.
   - Doors that won't open rattle.
2. **The basement landing (B1) is the hub.** It has two doors:
   - a wooden one to the crisps store
   - a boarded, chained one that rattles: that's the way deeper
3. **Zone 1:** B2, the crisps store (stacked to the ceiling, a safe room) ->
   B3, the boiler corridor:
   - crouch through the low bit
   - walk down into the dip and back up out of it (new: you can walk up
     one-tile steps)
   - the boarded panel at the end
4. **Zone 2:**
   - Z2-1 is the tunnel mouth, with the teaching arm. Climb the ladder (W)
     to the staff room: kettle, mugs, the rota.
   - Then Z2-3 (the long low tunnel, the eye) -> Z2-4 (the junction, the
     silhouette).
   - Z2-6: the passage door is SHUT. Back to Z2-4, into the pump room (Z2-5):
     pull the lever (the Cables wake), see the cut-open cage.
   - Back to Z2-6 and up the stairs. **Does the backtrack feel natural or
     annoying?**
5. **Return trips:** after the shop, the stairs bring you back to B1, and B1 has
   changed.
   - The chair has turned (trip 1), is gone (trip 2), there are two (trip 3).
   - The bucket moves.
   - The boarded door now stands ajar: W takes you to the next zone. The
     door you come out of won't open behind you.
6. **Zone 3a:** A1 -> A2 (wet dip, floor arm) -> A3, the Thing's room. Up its
   ladder is A4, the sleeping alcove: a sleeping bag, a torch like yours,
   batteries. Then A5, the choice.
7. **Zone 3b:** C1 (the leg) -> C2 (monitor, the real arm) -> C3 (the Thing) ->
   C4 (timed door).
8. **Zone 4:** D1 -> D2 (the third Lure, with its tell) -> D3: the climax, and
   it comes through the door BEHIND you. Run for the far door -> D4, the
   squeeze, the end.
9. **Every room should look different:** ceiling heights, a crouch bit, a dip,
   two ladders, doorways into dark rooms and grates in the back wall, and one
   or two landmarks each (a trolley, a boiler, a cone, a radio, a stopped
   clock, a boot, a pallet, a shop mannequin facing the wall, lockers).
10. **Foreground:** pipes, girders and cables slide past in front of you,
    faster than the room, and partly hide things.
11. **How long did it take you?** The bot takes 7.7-8.1 min flat out (it knows
    the way and never stops to look), so I'd guess 11-14 min for a person.

## Previous checklist: Round 2, Phase 2 (tuning)

F4 on for all of this.
1. **False alarms are rare now:** one every 25-60 s of quiet (was 6-13).
   - They're quieter.
   - Never the same sound twice in a row (the far-off calls never repeat
     back to back either).
   - Does each one make you stop, instead of fading into noise?
2. **The encounter gate.** F4's `ENCOUNTER GATE` line says shut (with seconds
   left) or open.
   - Zones 1-2: after every real encounter, the next scripted one (arm, eye,
     silhouette, Cable, Lure, the leg) waits a random 40-110 s.
   - Zone 3: at least 30 s, and the Thing's own moments count.
   - Walk past an arm's vent while the gate is shut: it stays in. Come back
     once it's open: it comes out.
3. **Zone 3, the Thing respects the gap too.** While the gate is shut:
   - its director nudge towards you waits (F3 NEXT says "held by the pacing
     gate")
   - it wanders away from you instead of into you
   - Once the gate opens, it can come for you again.
4. **The third Lure (zone 4) has a tell.** About 3 s before you reach it, the
   cord jerks and the light flickers once, red. Then it bites (so you still die
   there once, but you could see it coming).
5. **The checkpoint before the third Lure** is now ~10 s of walking before it
   (was ~30 s).
6. **Silence before the Thing (zone 3+).** The moment it notices you, everything
   ambient drops out for 3-5 s: the hum, the drips, the false alarms, the drone.
   - All you hear is it coming. Then the sound creeps back.
   - F4 shows "paused (silence, x s)".

## Previous checklist: Round 2, Phase 1 (debug tools)

Start a new game, get down to zone 3 (or anywhere with creatures), then:

**F3: the Thing overlay (top left)**
1. `THING:` says what it's doing in plain words: Asleep / Patrolling / Noticed
   you / Chasing / Searching / Frozen (lit) / Enraged (chasing after being lit
   twice or more).
2. `KNOWS WHERE YOU ARE:` is coloured:
   - **green** NO
   - **yellow** LAST SEEN `<s>` ago at `<x, y>` (it lost track, or it's
     searching)
   - **red** YES
3. `WHY:` says what gave you away:
   - heard footsteps / heard running / heard switch / heard the boards /
     heard you on the stairs
   - saw torch / light held on it / walked into you / none
   - While it chases, WHY follows what it's tracking you by right now.
4. `CAN SEE YOU` / `CAN HEAR YOU` / `DISTANCE`. Walk, run, crouch and stand
   still near it and watch CAN HEAR flip.
5. `NEXT:` tells you what it's about to do:
   - "listening, moving on in 2.3 s"
   - "director nudging patrol towards you in 34 s"
   - "charging in 0.4 s"
   - "giving up in 2.1 s"
   - "searching your hiding spot, giving up in 3.0 s"
   - "lurching free in 0.6 s"
6. One grey line for the nearest Ceiling Arm (idle / scratching / reaching /
   retracting), Cable (disguised / slithering / grabbing / retreating) and Lure
   (waiting / revealed), with distances.
7. **World gizmos while F3 is on:**
   - **cyan circle** round the Thing: how far it can hear you as you're moving
     right now. It shrinks to nothing when you crouch still, and gets big when
     you run.
   - **yellow circle** at its eye: how far it can see you (torch on = 420; in
     the dark only while it hunts = 48).
   - **red line** from its eye to you while it can see you.
   - **orange X** "last known" where it last had you.
8. **Check that the overlay never lies.** If it says NO and the Thing comes
   straight at you, or says CAN HEAR: no and it notices your footsteps, tell
   me the moment.

**F4: the pacing overlay (top right)**
9. `TENSION` (with a bar, green -> yellow -> red), `SINCE LAST ENCOUNTER`,
   `NEXT FALSE ALARM` (a countdown, or why it's paused: safe room / silence /
   just after an encounter / the Thing within 320 px / the shop), `ZONE`.

**Also new since your last build: creatures visible in the dark + the Thing
re-animated** (your "torch system isn't great" ask, committed just before this
phase):
10. **Torch OFF in zone 3: you can see the Thing.** It's a black silhouette with
    cold edges and a pale eye. Torch on it: the real skin, ribs and gut fade in.
    Same for the Ceiling Arms, spiders and the leg in the vent.
11. **Watch the Thing move:**
    - The legs keep their length (the knees fold up in low tunnels) and step in
      two alternating groups, placing each foot.
    - It stops: the body settles with weight, then it LISTENS with its head
      tilted, usually your way.
    - It hears you: a jolt upright, then it coils and rears back, blades lifting
      (the wind-up), then it charges.
    - Hunting, the head hangs dead still in the air while the body bobs under
      it.
    - Lit, it strains on the spot in stop-motion jerks, then lurches out of the
      freeze.
    - Searching, it sniffs in quick jerks.
    - Do the blades swing and drag? Does anything look like rubber?

## Previous checklist: Phase 5, one full playthrough with headphones

Headphones on, lights off, volume where a whisper is audible. Play start to
finish in one go. My bot took 11.5-13.3 min walking flat out; you'll take
longer, which is fine. The times in brackets are roughly when the bot got
there, so you can tell if something's missing.

**The shop (0:00-1:30)**
1. Fridge hum, tube buzz, the shop feels safe. Do the three jobs.
2. The power cut: flicker, clunk, the hum dies. Silence should feel LOUD.
3. Torch under the counter. Turn it on and look at the beam:
   - a hot centre, a soft dirty spill round it, a darker ring, smudges in it
   - dust drifting in the light
   - it lags your mouse very slightly and shakes a little
   - every 5-14 s it browns out for a blink (more often deeper down)
   - Does it feel weak and cheap, like a torch you'd find under a counter? Good.

**The basement and zone 2 (1:30-5:50)**
4. Spiders on the stairs scatter when lit (1:30).
5. The boards come off, one at a time, loud.
6. The teaching arm (2:30): you hear scratching in a vent first. In the dark
   it reaches down until its hand hangs right over your head. Look up: a
   BLACK hand, long fingers, wet glints where your light hits it.
   - It freezes in the beam for a heartbeat, then whips back into the duct.
   - This one can't hurt you.
7. Real scares come about once a minute here (every 59-62 s for the bot), with
   fake ones in between: a tap right behind you, knocking in the pipes, a vent
   rattle, a sign flickering, something calling far away. Each fake one should
   make you stop for a second, then nothing. Tell me if they get annoying.
8. Silence before every scripted scare: the hum drops out for a few seconds and
   the torch stutters. Does the silence make you expect something?
9. The eye down the tunnel (3:30): point the torch ahead, a warm pixel answers
   far away and pulls back. The silhouette crossing a lit room (4:30).
10. The safe rooms (worklight on): tension drops, ambience softens. Relief?

**Zone 3 (6:00-9:40): the Thing**
11. You hear it before you see it: wet breathing, legs tapping.
12. When it's close and you can't see it, the screen edges pulse like a heartbeat.
13. Torch off, crouch, stay still: it walks right over you. That's the scariest
    moment in the game. You can flash the light on its back for a second
    as it goes; hold it longer and it notices.
14. If it notices: the head snaps to you, a sting, it comes fast. Light it:
    it freezes, then lurches. Run, then go dark and still.
15. The floor grate arm in 3a, the real arm in 3b (this one grabs). The 3b arm
    sits in the Thing's patrol: don't hide under it.
16. The Lure: three of them, one honest. The timed door + the Cable that grabs
    your ankle (hold the light on its head to get free).

**Zone 4 and the ending (9:40-12:00)**
17. The third Lure bites. You WILL die the first time (see Decisions). Death =
    instant black, the sting, then two full seconds of nothing at all.
18. The climax: it wakes hunting behind you. Freeze it with the light once,
    then run through the squeeze. The ending.

**Tell me:** where you got bored, where you jumped, whether any fake scare made
you laugh instead, and how long it took you.

## Previous checklist: Phase 4 (the Thing's movement, death, visual tension)

Headphones on. Zone 3a is where the Thing lives.

1. **Taller and thinner.** In an open room it stands free: 150 px, 3.4x you.
   In normal tunnels it's crammed in, bent forward: shoulders pressed up
   into the ceiling, and its head hanging DOWN in front of its chest with
   the eye at chest height, looking at you.
2. **Dust:** as it scrapes along a low ceiling, dust falls. You can see the
   dust even when you can't see the Thing.
3. **Legs:**
   - knuckles at every joint, angled like something broken
   - each leg steps on its own timing, with a hesitation
   - now and then a foot tests the floor first: tap... tap... then it commits
4. **Still is still.**
   - Patrolling, when it stops, it STOPS: no sway, only the ribcage breathing.
   - Then one or two legs twitch, suddenly, for no reason.
5. **It notices you:**
   - the head snaps round to you in two frames, no easing
   - the body follows slower
   - when it hunts, the legs go fast and messy and the body bobs, but the
     head stays dead still, locked on you
6. **Lit:**
   - everything freezes except the tips of its legs and blades trembling
     (the head doesn't turn any more)
   - out of the freeze it lurches: a jolt forward and a scramble of legs
7. **The screen pulses:** when it's close and NOT in your light, the edges of
   the screen pulse faintly, like a heartbeat. Light it and the pulse stops.
8. **The torch flickers:**
   - briefly, inside the silence just before every scripted encounter
   - from zone 3 on, also now and then for no reason at all (a false alarm)
9. **Death:** caught = an instant cut to black and the caught sting, then two
   full seconds of nothing at all. Every sound stops: creatures, hum, drone.
   Then you're back.
10. **The eye glint** is a bit brighter: a pixel with a faint cross and a halo,
    so it survives the vignette at the screen edge.

## Previous checklist: the other creatures, redesigned

Headphones on, torch in hand. Look at each one properly (and then try not to).

1. **Spiders** (bottom of the basement stairs, and in vents):
   - eight legs and a gait
   - they move in bursts and stop dead, and a leg twitches
   - now and then one lowers itself on a thread and climbs back up
   - lit, they run in jerky dash-stop-dash bursts
2. **The teaching arm** (zone 2, the small room after the boards), and the
   real one (zone 3b):
   - Too many crooked joints, corpse-pale, with a long thin hand.
   - Watch it come out: one joint jackknifes open with a click, a pause,
     another... then the last few joints and the hand come all at once.
   - Fully out, its fingertips drag across the floor and tap one after
     another.
   - Light it: it snaps back up violently, much faster than it came down.
   - The floor-grate one (zone 3a) does the same, upwards.
3. **The Cables** (the lever room in zone 2, and zone 3b):
   - Hanging, they're identical to the real ones (only the tell).
   - Moving, they come along the floor in S-curves with the front end reared
     up like a snake's head, swaying.
   - The head is the cut end: the rubber split back, copper strands opening
     and closing, sparks, arcs jumping between the strands.
   - If one gets you, it coils round your ankle and the rest goes taut and
     trembles.
4. **The Lure** (zone 3a, twice; zone 4 once): shine the torch UP the cord.
   - A pale, bloated thing upside-down on the ceiling, holding on with six
     long jointed limbs.
   - An eyeless head hangs from it: a long skull with pits where the eyes
     should be, split by a vertical mouth of needle teeth.
   - The tube hangs from a fleshy, segmented stalk growing out of its jaw,
     and it rises and falls as the thing breathes.
   - Pick the wrong light (zone 3a): the stalk snaps taut, the jaw splits
     open on a red throat, then it scuttles off along the ceiling into the
     dark, dragging the tube after it.
   - Zone 4: the head drops on its neck and bites.
5. **The leg in the vent** (zone 3b):
   - At first it looks like a spider that twitches wrong, with one leg too long.
   - Hold the light on it: a long knuckled leg in the Thing's colours jerks out,
     taps the air, and pulls back slowly.
6. **The Tunnel** (zone 4): stand still and look up.
   - The flesh coming down has swollen lobes that pulse on a double heartbeat,
     veins, pale ridges like gums along its edge, and mucus strands that
     stretch and drip as it lowers.

## Phase 3 checklist (pacing), if you haven't done it yet

Headphones on. Play it straight through from the start and don't rush: the point
of this phase is the long, empty stretches.

1. **Length:** the underground is ~5x longer than before. Does the walking ever
   feel like a walking sim, or does the dread carry it?
2. **Order and spacing of real encounters:**
   - zone 1: spiders by the basement stairs
   - zone 2: the teaching arm, then the eye far down the tight tunnel, then the
     silhouette crossing a work light, then the lever and the Cables
   - each about 60 s of walking apart
3. **Silence before each one:** the hum, drips and drone all drop out for 4-8 s
   right before every scripted encounter. Do you start dreading the silence
   itself?
4. **False alarms** (there are 4x more of these than real scares):
   - a creature calling far away (muffled, off to one side)
   - a tap right behind you
   - knocking in the pipes
   - something scrabbling in a vent
   - a FUSE BOX sign flickering under a dying tube
   They come more often as tension builds. Too many? Too few?
5. **Tension** (on screen and in the drone): the longer nothing happens, the
   more the grain and vignette tighten and the deeper the drone gets. A scare
   spikes it, then it settles. The Thing nearby pushes it up.
6. **Safe rooms**, one per zone (zone 1, zone 2, zone 3a behind the crawl-under
   collapse, zone 4): a working light, the hum softens, no false alarms, tension
   drains. Do they feel like relief?
7. **The teaching arm** (zone 2, in a small room after the boards): it reaches
   down and feels around but CAN'T grab you. Light it and it snaps back. The real
   one is in zone 3b and does grab.
8. **The leg in the vent** moved to zone 3b, just after you arrive there.
9. **Stairs fix:** let go of S just before the bottom of a staircase. You can now
   walk off. Before, you got stuck hovering there.

## Phase 2 checklist (the Thing is a threat), if you haven't done it yet

Headphones on. Press **F3** for the debug overlay: it shows the Thing's state and
WHY it noticed you ("heard", "light", "noise", "touch").

**The basement (your layout fix):**
1. After the power cut, go through the storeroom and take the stairs down (S).
   You're now in the gas station's basement. The FUSE BOX sign at the bottom
   points right ("just follow the signs").
   - It's a concrete cellar: shelves of stock, the mop ("that wasn't there before"),
     the red door, a dead strip light, spiders in the vent by the stairs.
   - At the far right end the tunnels are **boarded up**: hold E, 3 boards, loud.
   - The panel isn't in the storeroom any more.

**Zone 2 (the Thing is only ever SEEN here):**
2. **The eye:** right after the boards, point the torch straight down the tight
   tunnel. Far away, ONE warm pixel looks back ("it can see you"). Keep the light
   on it or walk towards it: it's gone. Did you even see it?
3. **The leg:** further in, the "spider" in the vent that doesn't run.
4. **The silhouette:** walk into the open room. High on the far right there's a
   working light (relief). A black shape crosses in front of it into the passage.
   Go there: nothing.
5. Nothing hunts you in zone 2. The Thing is asleep until zone 3.

**Zone 3a (after your first trip back up and down again):** it lives in the tall
room after the crouch gap. The crouch gap is safe: it can't fit through.
6. **Hide:** torch off, crouch, DON'T MOVE, right in its path. It walks over you:
   the breathing, the taps, its legs around you. Then it carries on.
   Any movement under it and it notices. Standing up: it notices.
7. **Hearing:** it hears you by how you move.
   - crouch-walk: 2 tiles
   - walk: 6 tiles
   - run: ~14 tiles
   - standing still: almost touching
   - crouched still: nothing at all
8. **Noticed:**
   - it freezes for 0.8 s
   - the sting plays
   - the screen jolts
   - its head SNAPS round to you
   - then it comes, faster than you walk and slower than you run (in normal
     corridors)
9. **Light:**
   - Unaware: the torch on it makes it hold still. Keep it on it 1.5 s and it
     notices you.
   - Hunting: the light freezes it 1 s, then it lurches and keeps coming through
     the light for ~2.5 s.
10. **Lose it:** run until you're well clear (~13 tiles in a corridor, more in
    open rooms), torch off, crouch still.
    - After 3 s it gives up.
    - It goes to where it lost you and sniffs about for 6 s, maybe right over
      you. Then it wanders off.
11. **The director:** stay out of its way and every 1-2 minutes it drifts towards
    roughly where you are. Never exactly.
12. **Height still matters:** in tight tunnels it's slow and there's no room to
    hide under it. In open rooms it's faster than you can run.

**The look:** does it read like your concept now?
- tall head-stalk with one eye
- spiked shoulders
- ribs and gut
- long blade arms
- the leg skirt

In normal corridors it's crammed in, head bent against the ceiling.

## Phase 1 checklist (real audio), if you haven't done it yet

Headphones ON. That's not optional: the drone sits at 45-52 Hz and laptop
speakers won't play it at all.

1. **Shop (Act 0):** there should be no tunnel hum in the shop. The fridge still has
   its own synth hum, and the tubes still buzz.
2. **Down the stairs:** the tunnel bed (`hum.ogg`) fades in quietly. Drips come from
   around you, 8 different ones, never the same one twice in a row. Does the bed
   feel like a bed, or does it drown things out?
3. **Footsteps:** quieter than before. Running should still be clearly louder
   than walking, and crouching almost silent.
4. **The Wedged Thing (tunnel past the stairs):** stand still in the dark and let
   it come.
   - The drag loop (`creature_drag.ogg`) should be clearly positional: left or right.
   - Inside ~200 px the **breathing** fades in. Shine the torch on it and the
     breathing fades out. Torch off and it comes back.
   - A quiet **gurgle** every 4-10 s while it moves.
   - When it wakes or hears you: the **notice sting** (`wail_notice_sting.ogg`).
   - When it gets close, the hum and drips drop out. The **drone** rises the closer
     it is.
5. **Ceiling Arm:** the scratching in the duct before it drops is
   `creature_scrape_soft.ogg` now.
6. **Distant sounds:** from zone 2 on, roughly every 35-80 s, a far-away moan,
   wail, growl or call, muffled and with a long tail, off to the left or right.
   Do they sound FAR, or just quiet?
7. **Caught:** the caught sting is `caught.ogg`.
8. **Climax (zone 4, "we're nearly there"):** the drone cuts to silence for 3 s
   just before the Thing appears behind you.

**Tell me:** anything too loud or too quiet. The level knobs are listed in "Mix knobs" below.

**Mix knobs** (one line each):
- tunnel bed: `ZONE_HUM_DB` in `scenes/levels/test_level.gd`
- footsteps: `_footstep()` in `scenes/player/player.gd`
- drone min/max: `DRONE_MIN_DB` / `DRONE_MAX_DB` in `autoload/audio_director.gd`
- breathing: `breath_db` in `wedged_thing.gd::_update_audio`
- distant calls: `play_distant(..., -8.0)` in `test_level.gd`

## Older checklist (everything before the "make it scary" phases)
Open `night-shift/project.godot` in Godot 4.4+, F5, headphones on.

1. **Look:** 640x360, finer art, the 44 px worker. Is zoom 1 too wide? (see
   Decisions to check: one line to change)
2. **Act 0:** start in the lit shop with no torch. Do the 3 jobs (hold E at the
   crisp box, the spill, the fridge). The lights stutter after 2. The power dies
   after 3. Do the lights, fridge hum and forecourt die, with only EXIT left lit?
3. **CCTV:** hold E at the monitor on the counter. Check once ("see"), close, check
   again. Is the man at the left edge of CAM1? Then walk to that corner: he must
   not be there.
4. **Torch pickup:** "torch is under the counter". Hold E at the till end, then
   click to toggle. Try the breaker in the storeroom.
5. **Panel:** 3 boards, torch forced at the floor while you pull.
6. **Spiders:** at the bottom of the stairs, light the ceiling vent. Tiny things
   scatter ("they're only spiders").
7. **Ceiling Arms:** aim left from the bottom of the stairs and wait. An arm
   reaches down; light it and it snaps back. The real one is in the passage
   before the crouch gap: walk under it in the dark and it grabs you.
8. **Wedged Thing:** unchanged rules. Check it still feels the same at the new
   scale: slow in the tight tunnel, fast in the open room, can't pass the
   crouch gap (hold Ctrl).
9. **Lever + Cables:** in the open room, pull the lever on the left (hold E,
   torch forced down, loud). The door in the passage grinds open. Stay by the
   lever: the low cable to its left (droops slightly more) slithers over and grabs
   your leg. Hold the beam on it to make it let go.
10. **Upstairs, down here:** go left from the bottom of the stairs into the dead
   end. The mop and bucket are next to the crisps shelf ("that wasn't there before").
11. **The spider that isn't:** in the tight tunnel, hold the beam on the vent.
   One "spider" doesn't run.
12. **Sound:** none of it has been heard by a human yet. Fluorescent buzz,
   fridge hum, clunk, scrape, taps, drips, hiss.

## How to run the art generator
`python3 tools/gen_tiles.py` (standard library only) rewrites everything in
`art/`. The code lives in `tools/art/`. Godot reimports on focus.

## How I verified things (all phases)

Godot 4.4.1 (official build, SHA-512 checked) runs in this container:
- `--headless --editor --quit` imports the project and reports script/scene errors
- a throwaway headless playtest script drives inputs through the whole route
- renders under Xvfb + software Vulkan, so I can look at real frames

None of this replaces playing it. No real mouse or keyboard was used, and the
container has no sound card, so **no sound has ever been heard**.

## Phases

### Milestone 1 base (earlier)
Torch, visibility rule, is_lit, boarded panel, stairs, tunnel, Wedged Thing,
narrator, synthesised audio. See README.md.

### Phase 1: look of the scene (commit "phase 1")
- Camera at integer 2x zoom, framed on the room's floor-to-ceiling midpoint
- Solid tiles split into floor / ceiling / side wall / rock, each a distinct shade
- Torch cone fades fully to transparent. A floor spill light sits in front of the player
- Fixed light leaking between tiles (back-face culled full-tile occluders)

### Phase 2: procedural pixel art
- `tools/gen_tiles.py` (standard library only) writes every PNG from one
  12-colour palette: a 10-step dark teal/grey ramp plus 2 dirty accents
  (ochre, rust).
- Everything is noise + grime + cracks, quantised with 4x4 Bayer dithering.
  Each texture also gets a normal map from brightness and a CanvasTexture `.tres`.
- Tiles: rock, concrete wall, brick wall, concrete floor, ceiling, side wall.
  Each comes in 3 variants (plain / cracked / grimy) and the level picks one per cell.
- Props: metal shelf, ceiling vent, wall pipe, cable, boarded panel (hole + plank),
  dead fluorescent tube.
- In Godot: the TileSet is built from `art/tiles/tiles.tres`. The shelf is now a
  Sprite2D. The panel draws the hole and plank textures, and fallen planks are sprites.
  The sign and door are recoloured to the palette.
- Removed the old in-code tile painter and `shelf.gd`.

### Phase 3: dress the scene
- New prop scenes: `vent.tscn`, `tube.tscn`, `pipe.tscn` (Sprite2D, repeating
  region), and `cable.tscn` + `cable.gd` (Line2D with a parabolic sag, cable texture tiled).
- `DECOR` list in `test_level.gd` places them. Ceiling and floor heights come from
  the map, so entries just name a cell inside the room. The storeroom gets dead strip
  lights, 2 vents, a pipe and a cable. The tunnel gets pipe runs, cables, dead tubes,
  a vent right over your head in the tight tunnel, high stuff in the open room you
  only find by looking up, and a vent and tube at the dead end.
- Cables are plain scenery (environment layer, always visible). No creature logic.
- Fixed the known Phase 1 bug: `camera_lead` 28 -> 48, so with the mouse at the
  screen edge the camera leans far enough to show the 120 px beam tip.

### Milestone 1 status: complete
Everything on the doc's milestone 1 checklist is in and working headless:
low-res setup, walk/run/crouch, torch + shadows + toggle, visibility rule,
is_lit with raycasts, boarded panel, tunnel, placeholder Wedged Thing,
narrator + typewriter, positional audio. The doc's own next step is
"play it with the lights off and get a mate to play it". That one's yours.

### Milestone 2 (my definition, see Decisions to check)
The doc defines no milestone 2, so I took the next content in the doc's own
order: Zone 1 spiders -> Act 0 shop + power cut -> CCTV figure -> Ceiling Arms.

#### M2.1: little spiders
- `scenes/creatures/spider.tscn/.gd`: Area2D on the creature layer with a
  Light Only material. A few pixels, crawls along the ceiling.
- Rule: lit -> runs away from the torch. If it runs out of room it disappears into a crack
  for 4-9 s. Harmless.
- First scatter in the game -> "they're only spiders" (new line in the JSON).
- Placed with `DECOR` "spiders" entries: 3 above the bottom of the stairs (with a new
  vent), 2 in the tight tunnel, 3 in the open room, 2 at the dead end.
- Verified headless: lighting a spider -> it flees, then hides, and the line plays.

#### M2.2: Act 0, the shop and the power cut
- New shop room left of the storeroom, joined by a doorway. Everything else moved
  26 columns right; `DECOR` was shifted to match.
- Start: lights on (bright, flat, greenish ambient), no torch. `Torch.available`
  is false until you pick it up.
- Jobs (hold E, `ShopTask`): stack the crisps (the box by the shelf), mop the spill,
  check the fridge. "the crisps go on the left" plays near the shelf.
- After 2 jobs: one stutter of the lights, "the lights do that sometimes".
- After 3 jobs (+5 s), or 150 s regardless: the power cut. Tubes flicker and die,
  the fridge hum and fluorescent buzz stop, the forecourt window goes dark, and the
  ambient snaps to dark blue. The battery EXIT sign stays lit.
- Then "torch is under the counter": hold E at the counter. The breaker in the
  storeroom clunks and does nothing ("the breaker won't help"). The boarded panel
  and the "fuse box downstairs" trigger only arm after the cut.
- New: `act0.gd` (director), `powered_prop.gd` (lights / hum / texture swap on
  power), `shop_task.gd`, plus scenes: shop_light, fridge, shop_window, counter
  (with CCTV monitor sprite), mop_bucket, breaker.
- New art in gen_tiles.py: fridge, counter + till, CCTV monitor, mop + bucket,
  window (on/off), breaker, crisp box. New sounds: fluorescent buzz loop, clunk.
- The storeroom is now zone 1 (repeatable doorway triggers `7` / `8`), so its
  long-dead lights stay dark even while the shop is lit.
- Fixed: after the ending reloads the scene, the level showed the old zone's
  darkness. Main now re-applies the zone after resetting.
- Verified headless: full route from the first job to the tunnel. Renders: shop
  lit, shop after the cut, EXIT sign.

#### M2.3: CCTV and the figure
- Hold E at the monitor on the counter (repeatable `ShopTask` "cctv") to open a
  full-screen view of 4 feeds: CAM1 shop floor, CAM2 till, CAM3 forecourt (through
  the window), CAM4 storeroom (the boarded panel).
- Each feed is a SubViewport sharing the game's World2D with a fixed Camera2D,
  through a grainy B/W shader (`cctv.gdshader`): gain, grain, scanlines, vignette.
  The feeds show the real shop live: lights, power cut, you.
- `CCTVFigure`: grey man-shaped silhouette on **visibility layer 2**. Main sets
  the root viewport to cull that layer, so he is never drawn in the shop, only on
  the feeds.
- Escalation in this slice: check 1 = empty shop, then "see" when you close it.
  Check 2+ = him in the far corner of CAM1, half out of frame. He only moves
  between checks.
- Closing: E (after releasing), Esc, A/D or click. The player is locked while viewing.
- "check the cameras" plays near the counter.
- Verified with renders: feeds show the live world, the figure is on camera on
  check 2, and he's absent from the real shop.

#### M2.4: Ceiling Arms
- `scenes/creatures/ceiling_arm.tscn/.gd`: lives in a vent. Long pale arm, 8
  joints, swaying, steering towards you, twitching fingers. Light Only on the
  creature layer.
- Rule: player near and arm in the dark -> scratching in the duct (1.3 s), then it
  reaches down. A grab at the tip = caught (same death/respawn as the Thing). Lit while
  scratching or reaching -> fast retract, then 3 s in the vent.
- "don't stand under it" on its first scratch.
- Teaching arm left of the stairs, over ground you never need to cross. The real
  one is in the passage before the crouch gap, on the chase route.
- `reset_creatures()` now resets every creature with a `reset()` method.
- Fixed: tile collision isn't in the physics space for a frame or two. The arm now
  retries its floor raycast, and the dormant Thing keeps re-measuring the tunnel,
  so it no longer reports a 128 px gap in a 48 px tunnel.
- Verified headless: grabbed in the dark (~2 s), retracts when lit.

### Visual pass (your request while I worked): resolution, art, player
- **640x360 internal resolution**, integer scaling (window 1280x720), camera
  zoom 1 (the 2x zoom is gone).
- **Subtler tiles:** small, low-contrast noise on 2-3 step ramps. No grime across
  the middle of walls. Grime only where it collects: new LOW/HIGH edge tiles where
  the wall meets the floor or ceiling, plus a dithered `grime` decal under the shelf,
  fridge, counter and mop. Cracks are one shade darker, not black.
- **Floor is clearly darker than the wall**, with a crisp lighter top edge so the
  floor line reads.
- **New player sprite, ~44 px:** hair, simple face (eye, brow, nose, mouth, ear),
  work polo with collar, a small dulled hi-vis stripe, name badge, belt, trousers,
  shoes, and the far arm. Frames: 2 idle (breathing), 4 walk, 2 crouch (still / creeping),
  in `art/player/player.png` (8 frames of 32x48). The torch arm is drawn in code
  (sleeve, forearm, hand, torch) so it points at the mouse whichever way he faces.
- **Door** is now generated art with a frame, wired glass pane, push bar, handle,
  lock and kick plate. The EXIT sign sits above it.
- Re-checked at the new resolution (renders + headless):
  - torch beam, spill and occluder shadows line up
  - bottom text is bigger and higher (font 14)
  - CCTV feeds are 320x180 each, filling the screen 2x2, with the same framing
  - debug overlay is wider
- **To fit a 44 px player I had to make the rooms taller** (see Decisions to check):
  - shop/storeroom 5 -> 7 tiles, tunnel 3 -> 4, tight tunnel 2 -> 3 (48 px)
  - open room 8 -> 11, crouch gap 1 -> 2 tiles (32 px), panel opening 2 -> 3 tiles
  - collider 28 -> 42 (crouch 14 -> 24)
  - the Thing's height-based numbers scaled by the same 1.5x
    (`normal_gap` 84, `min_squeeze` 40, `max_gap` 176), so its slow-in-tight /
    fast-in-open behaviour and the crouch-gap escape work as before
  - horizontal layout, speeds, timings and every rule are unchanged
- Verified headless: the full route from Act 0 to the ending, and death/respawn.

#### M2.5: switches and a heavy door (progression)
- `lever_switch.tscn/.gd`: a heavy lever on a junction box. Hold E 1.6 s with two
  hands, so the torch is forced at the floor. It has the doc's switch costs:
  - **noise:** a clunk with a 320 px radius, so the Thing comes
  - **electricity:** emits the new `GameState.switch_flipped(origin)`, which the Cables use
  - Lines: "the switch is loud" (in reach), "they heard that" (2 s after).
- `heavy_door.tscn/.gd`: fills the tunnel floor-to-ceiling and blocks movement and
  light. Powered, it grinds up into the ceiling and stays open.
- Placed by `DECOR` "switch"/"door" with a shared id: a lever on the left of the
  open room opens a door in the passage before the crouch gap. You now have to
  work a loud switch in the room where the Thing is fastest.
- New art (lever off/on, heavy door) and a looping electrical crackle sound.
- Verified headless: the door blocks the passage, the lever opens it, the full route
  reaches the ending.

#### M2.6: the Cables
- `cable_creature.tscn`: an inherited scene of the real `cable.tscn` (same art,
  same environment layer, always visible), with `cable_creature.gd`
  (extends WallCable).
- Rule: drawn to electricity. On `switch_flipped` within 420 px it drops off its
  fixing and slithers along the floor towards the switch, then towards you.
  Electrical crackle loop, plus a flickering spark light at the tip
  (environment mask, so it never reveals creatures).
- Grab: the tip at your feet wraps your leg. You can't walk and get dragged
  towards its fixing at 16 px/s, but you can still aim. **Hold the beam on it
  for 1 s to make it let go**; it retreats back onto the wall. It gives up after 14 s.
- Tell: 3 px more droop than real cables, and it twitches if lit for 2 s while hanging.
- Placed left of the lever, among real cables. First encounter is safe if you move
  on; dawdle at the switch and it gets you.
- An invisible Area2D on the creature layer lets the torch's is_lit see it. The
  player got a small `held` / `pull_speed` state (reset on respawn).
- Verified headless: lever -> slither -> grab -> lit 1 s -> released -> back
  on the wall. The full route still reaches the ending.

#### M2.7: things from upstairs
- The shop's mop and bucket appear in the tunnel's dead end beside the identical
  crisps shelf (where the Thing sleeps). The mop is also still upstairs. Never explained.
- "that wasn't there before" via a new `DECOR` "line" trigger. `DECOR` also gained "mop".
- Verified headless: two mops in the level, and the line plays.

#### M2.8: the spider that isn't
- `leg_tip.tscn/.gd`: in the tight-tunnel vent, among real spiders, a speck that
  looks like one. Hold the beam on it for 0.6 s: it doesn't scatter. It slides out
  as a long jointed leg (the Wedged Thing's colour), then pulls back slowly into
  the vent and is gone for good.
- The voice repeats "they're only spiders" (`only_spiders_lie`), now a lie. It's
  the one sanctioned repeat in the doc.
- Verified headless: wait -> reveal -> slow retract -> removed.

### Art revamp + scare pass
**Scare (only what the spec asks for):**
- **Post effects** (`scenes/ui/post_fx.*`, a CanvasLayer under the UI): film grain
  (stronger in shadows), vignette and desaturation, eased per zone. Chromatic
  aberration exists but stays 0 until zone 3 ("very slight, later zones").
- **Darker grading** per the doc's palette table: the shop after the cut is
  near-black blue with the red EXIT, the storeroom warm grey, the tunnels cold
  blue-grey. Still readable, never pure black. Torch energy 1.2 -> 1.45 for contrast.
- **The eye glint:** point the torch at the Wedged Thing's eye from up to 340 px
  (nearly 3x the beam's reach) with line of sight, and one warm pixel answers back,
  drawn unshaded so it shows in the dark. Works while it sleeps ("the eye far down
  a tunnel"). Torch-coloured, not red: the ending-A seed.
- **Silence before key moments:** the tunnel hum and drips drop out when an
  active Thing is within 240 px, then creep back.

**Art (generator rewritten as `tools/art/`: core, palette, tiles, props, player):**
- Real RGB with the doc's per-zone ramps: shop = fluorescent greens and dirty
  yellows, storeroom = concrete greys with dirty yellow, tunnels = cold blue-grey
  mortar and brick browns. Normal maps come from real height maps (raised brick
  faces, recessed mortar and grout, tie holes), not just brightness.
- Tiles (17 columns x 3 variants):
  - back walls: ceramic shop tiles, formwork concrete with tie holes, bevelled brick
  - floors: lino-over-slab, concrete, wet tunnel concrete with puddle glints
  - concrete and brick ceilings and sides, rock with stones
  - LOW and HIGH edge versions: rising damp, a dirty-yellow tide line, salt bloom
    on brick, soot and nicotine
- Floors and ceilings follow the room's material (map char `:` = shop).
- Every prop redrawn. New ones from the spec: coffee machine (on the counter),
  stock boxes (storeroom), junction boxes (tunnel walls). New `DECOR` type "sprite".
- **Player:** posed skeleton with IK legs, 3-tone shading, selective dark outline,
  hair, face, polo, stripe, badge, belt, trousers, shoes. 16 frames: idle 4,
  walk 6, crouch 2, crouch-walk 4.
- **Wedged Thing:** 8 legs (was 6), tapered with knobbed knees and needle tips, a
  shaded ribcage body with ribs and spine, an elongated skull with a dark socket
  around the warm eye. Behaviour untouched.
- **Ceiling Arm:** tapered, knuckled, long two-jointed curling fingers.
  **Spiders:** body, abdomen, eight legs.
- Fixed: the CCTV monitor moved to make room for the coffee machine and its
  zone overlapped the torch pickup. The player now uses the *nearest* usable
  interactable, not the first.
- Verified: renders of every area; headless full route, death/respawn, Cable
  grab/escape, leg-tip payoff.

### The full design doc: creatures redesigned, zones 3-4, return trips, ending
**Creatures (scary redesigns, behaviour rules unchanged):**
- **Wedged Thing**, rebuilt from your concept art: original design, not traced, as
  the doc asks.
  - Body: charcoal skin with bone catching the light, a gaunt breathing ribcage, a stringy gut.
  - Limbs: a skirt of six curved sickle legs from the pelvis, two blade-arms with
    scythes hooked into the ceiling, two shoulder spurs.
  - Head: a long neck-stalk to an elongated skull with ONE warm eye whose pupil
    follows you, and a mouth-slit that opens with teeth when it's enraged.
  - Movement: the head snaps sideways now and then, and turns slowly towards the
    light while frozen.
- **Ceiling Arms:**
  - Knuckled, too many joints.
  - A long hand whose four nailed fingers tap and feel when fully out.
  - **Floor-grate version** (doc: "holes above and below") that reaches up
    for your shins.
- **Cables:** spark particles (doc), and the tip frays into copper strands that
  open and close, sniffing for you.
- **Lure (new):**
  - The look: a flickering tube on a stalk that grows from an eyeless thing
    gripping the ceiling, its head one vertical mouth of needle teeth. Its light
    is environment-only (it never reveals itself); only your torch shows the body.
  - Tell: the cord sways.
  - All 3 appearances: vanish (zone 3a corridor), choice (next to an honest
    light), bite (zone 4).

**Zones 3 and 4 (new art + level):**
- New tiles:
  - zone 3: wet rubble stone with black seep and lichen, flooded floor
  - zone 4: lumpy veined flesh
- The changes are gradual (organic blobs, not a line), as the doc wants.
- Zone 4 tiles sit on separate layers with a **breathing vertex shader**.
- New props: floor grate, open till drawer, pump nozzle hanging from a stone
  ceiling, the red door (zone 2, then again in 3b where it shouldn't be), valve
  wheel, standing water.
- A **CCTV monitor in a tunnel** showing the live shop with no one in it at all
  (its camera culls the man's layer).
- Grading and audio: zone 3 dark green-grey with a big echo, zone 4 muted
  browns/sick red with a low drone. Chromatic aberration switches on in zone 3.
- Footsteps get a TileSet "surface" custom data layer (lino / concrete / wet / water / flesh).

**Return trips (Descent director):**
- Zone 2 ends in an up-stair, and so do the middle and end of zone 3. Climbing one
  takes you to the top of the storeroom stairs.
- Each trip the shop is slightly different:
  1. door ajar ("you left the door open"), crisps back in the box
  2. the mop is gone (it's downstairs) and the spill is back
  3. the fridge hums and glows with no power
- The CCTV man follows the doc's escalation: corner -> by the crisps -> by the
  counter where you stand -> the storeroom feed next to the open panel, facing it
  -> facing the camera.
- The main stairs get longer every trip (they loop you back a flight, quietly).
  At the bottom they open onto the NEXT section, not where you were. "how many
  stairs were there".

**Zone 4 and the ending (C, "full send"):**
- "it's warm down here", Lure 3 bites.
- The Tunnel: stand still and a mass of flesh sags from the ceiling, the camera
  creeps in, the thrum rises; if it comes all the way down it crushes you.
- The climax: the Thing comes from behind ("we're nearly there", "it's closer
  than last time").
- The last stretch:
  - it simply stops chasing you
  - you get slower, and your torch hand goes grey with too many fingers
- The last sign points back at you ("there isn't a fuse box" ... "there never was").
- The dead end: "you're alone tonight", the first line as the last. Black.
- Ending scene:
  - You ARE the Wedged Thing, your eye a torch cone.
  - A new worker in the same uniform runs from you, shining his torch back:
    "it can see you". Standing still, the tunnel squeezes you on.
  - Catch him: black, then the Act 0 CCTV feed. A new worker at the till, a
    leg poking out of the storeroom vent. "night shift". Back to the start.

**Other doc items:**
- Timed door + lights-out lever (zone 3b), boards pushed from the inside (zone 3a).
- "look up sometimes", "mind the step", "nobody comes in after two",
  "it can see you" on the first eye glint, the zone 3 lies ("you're alone" with
  the Thing right there, "it can see you" with nothing there), "don't go back".
- Bottom-text jitter in later zones.

**Fixed along the way:**
- A duplicate variable in the timed door.
- A stale stairs latch after teleports, which slammed you sideways. Climbing now
  also caps sideways speed.
- A narrator stuck "busy" after a scene change, which would have silenced the
  ending's line.

**Verified:** a scripted run of the whole descent: 3 trips, stairs taking 11.5 s /
16.3 s / 21.1 s down, every arrival, zone 4, the last stretch, the ending scene and
the return to the start. Plus the older regressions (route, death, Cable, leg tip)
and renders of every new area.

### "Make it scary" Phase 1: real audio
- **AudioDirector:**
  - Every sound name is a LIST of variants. Each play picks one at random,
    never the same one twice running.
  - Names with no files keep the old synth sound as a fallback.
- **Recordings** (`audio/engine/`, `audio/creature/`):

  | Sound name | File(s) | Used for |
  |---|---|---|
  | `hum` (loops) | `hum.ogg` | tunnel bed |
  | `drip` | `drip_1..8` | random drips |
  | `tap` | `tap_1..6` | leg / finger / cable taps |
  | `caught` | `caught.ogg` | caught sting |
  | `scrape` (loops) | `creature_drag.ogg` | Thing body |
  | `thing_breath` (loops) | `creature_breath_loop.ogg` | Thing breathing |
  | `scrape_soft` (loops) | `creature_scrape_soft.ogg` | Arm in the duct |
  | `notice` | `wail_notice_sting.ogg` | notice sting |
  | `gurgle` | `creature_gurgle_1..3` | Thing body while moving |
  | `moan_distant`, `wail_distant`, `growl` (1..3), `call` | matching files | distant one-shots |

  The four loops are flagged `loop=true` in their `.import` files, and set again
  in code as a safety net.
- **Buses:**
  - "World": as before.
  - New "Distant": 700 Hz lowpass + a big wet reverb. `play_distant()` puts the
    sound 260-420 px off to one side, so it's directional but far.
- **The Thing:**
  - Breath loop: fades in under 200 px when not lit, out when lit or far.
  - Gurgle: every 4-10 s while moving.
  - Notice sting: when it wakes, or switches from stalking to hunting on a
    noise (10 s cooldown). Phase 2 gives "noticed" its own state.
- **Drone:**
  - Synthesised 45 + 52 Hz beating sines, with a quiet 90 Hz octave.
  - Level follows `AudioDirector.tension`, from -42 dB at 0 to -10 dB at 1.
    It cuts out fast and swells back slowly.
  - `hush_drone(s)` silences it, for now only before the zone 4 climax.
  - **Tension is a stand-in until Phase 3:** 0.12 underground, rising as the
    Thing gets within 600 px.
- **Distant one-shots:** every 35-80 s from zone 2 (Phase 3 ties this to tension).
- **Mix changes:**
  - footsteps 5-7 dB quieter
  - drips slightly louder (the recordings are quieter than the synth was)
  - tunnel bed levels re-set for the real file
  - squeeze thrum louder (same reason as the drips)
  - fridge keeps a synth hum (`fridge_hum`), so the tunnel hum isn't coming out of a fridge
- **Verified:**
  - All 13 names load their variants (OGG, loops on), and the synth fallbacks
    still exist.
  - 400 drip plays: 0 immediate repeats.
  - The drone swells and hushes at the expected rates.
  - Recorded 16 s of the tunnel with Godot's movie writer and measured it.
    The drone, breathing and drag come in as the Thing approaches, the bed drops
    out under 240 px, and peaks stay around -10 dBFS (no clipping).
  - Full regression suite unchanged: route, death, Cable, leg tip, arm, and the
    whole descent to the ending.
- **Known:**
  - `creature_breath_loop.ogg` and `creature_scrape_soft.ogg` fade to silence at
    the end but start loud, so each time they loop the sound kicks back in
    suddenly (the hum and drag loop cleanly). Fix in the files with a short
    fade-in, or tell me to crossfade in code.
  - The unused files are copied in for later phases: `creature_breath_fast`,
    `creature_taps_1..3`, `creature_wheeze`, `wail_deep_slow`,
    `wail_through_wall`.

### "Make it scary" Phase 2: the Wedged Thing is a threat
**The basement (your instruction):** the tunnel entrance is now in the gas
station's basement.
- Storeroom: the stairs down are open; the boarded panel is gone from there.
- Basement (zone 1): a concrete cellar at the bottom of the stairs. Stock,
  shelves, the mop, the red door, a dead strip light.
- The boarded-up way into the tunnels is at its far end. Through it is zone 2.
- Triggers:
  - "follow the signs" plus a checkpoint at the bottom of the stairs
  - zone 2 plus a checkpoint just past the boards
- The CCTV storeroom feed is re-aimed at the top of the basement stairs. The
  man's "next to the open panel" stage now stands there, facing them.

**Behaviour** (`scenes/creatures/wedged_thing.gd`, rewritten):
- **States:** DORMANT -> PATROL -> NOTICED -> CHASE -> (FROZEN) -> SEARCH ->
  PATROL.
- **The old senses are gone:** the always-knows-within-90-px sense, the constant
  stalking and the ENRAGED state.
- **DORMANT until zone 3:** zone 2 never wakes it.
- **PATROL:**
  - Wanders between random points in the stretch it can reach (it finds that
    stretch itself, stopping at walls and gaps it can't fit).
  - Pauses 1.5-4.5 s at each point.
  - Doesn't know where you are.
- **Hearing** (`Player.hearing_radius()`, also used for footstep noise events):
  - crouch 32 px, walk 96, run 220
  - standing still 18, crouched and still 0
  - measured along the floor
- **Other ways it notices:** noise events (boards, levers), and the torch on it
  (or pointed at it from up to 230 px) for 1.5 s. While lit and unaware it holds
  still.
- **NOTICED:** 0.8 s freeze, the sting (with a hush in the drone), the head snaps
  round in one frame, and a small screen shake.
- **CHASE:**
  - Speed: 75 px/s x the gap rule.
  - It tracks you while it can hear you or see you (48 px in the dark, 420 px with
    your torch on).
  - Lit: FROZEN 1 s, then it lurches (1.7x for 0.45 s) and can't be frozen for
    2.5 s. Each freeze makes it 6% faster, up to 4 freezes.
- **Losing it:** 3 s without hearing or seeing you -> SEARCH. It goes to where it
  lost you and sniffs about for 6 s (by sound only), then back to PATROL.
- **Director:** every 60-120 s of patrolling, its next point is 120-300 px from
  where you are.
- **Catching:** while patrolling or searching only its torso counts, so you can
  be underneath it. While hunting it reaches down to the floor. Touching it
  while it's unaware just makes it notice you.
- **Zone 4 climax:** `relocate(..., chase=true)`: it wakes already hunting.
- **The ending:** still you-as-the-Thing (puppet mode).

**The look** (redrawn to your concept image, original drawing):
- A front-on silhouette:
  - one tall head-stalk with a single eye and a seam of a mouth that splits
    open with teeth when it hunts
  - spiked bony shoulders
  - a broad ribcage tapering to a waist far too thin
  - a hollow gut with something coiled in it
  - two long arms splayed out, ending in hooked blades by the floor
  - a skirt of TEN curved, irregular legs from a lumpy hip ring (4 darker
    ones behind)
- It's 132 px tall when free (3x you). In tunnels it's crammed in: shorter,
  slightly narrower, legs splayed wider, the head bent against the ceiling,
  shoulder spikes scraping it.
- Limbs are tapering quad strips with a rim light on the side facing the torch.
- The palette is brighter than "charcoal" on paper: through the real torch it was
  invisible past ~90 px. Now it reads as a pale half-lit shape at the edge of the
  beam.
- **Animation:**
  - each leg steps on its own timing, with a beat of hesitation while unaware
    and fast, messy steps while hunting
  - tips tremble while frozen
  - the head sways slowly while patrolling, snaps round when it notices you,
    and stays locked on you while it hunts
  - arms swing; the body bobs and leans while hunting
  - it lurches out of a freeze
- More of this comes in Phase 4.

**Zone 2 glimpses** (`scenes/creatures/thing_glimpse.gd`): harmless puppets using
the same body.
- **"eye":** at the far end of the tight tunnel. It glints back at your torch from
  up to 340 px. After 1.2 s of being seen, or when you come within 170 px, it
  pulls back and is gone.
- **"cross":** a black silhouette (Light Only, drawn black, against a worklight
  that touches the creature layer). It crosses the open room into the passage
  when you walk in.
- A working light in the open room (relief, and the backdrop for that).

**Fixed along the way:**
- **Worklights downstairs died in the Act 0 power cut.** So the zone 3b
  "lights out" lever had nothing to switch off. They're on their own supply now.
- **"Pushed from inside" panels** (zone 3a) start broken open: one board
  hanging off a bent nail, the rest splintered on your side. Before, that panel
  was 3 boards right at the exit of the Thing's room. Ripping them meant certain
  death at 135 px/s.

**Verified:**
- **A new behaviour test (18 checks, all pass):**
  - dormant at start
  - notices at 31 / 94 / 208 px for crouch / walk / run
  - the 0.80 s notice freeze
  - chase at 68 px/s in a 64 px corridor (walk 55, run 100)
  - a 1.00 s light freeze, then it keeps coming through the light
  - lost after 3.0 s, searched, and gave up without finding me while I was
    crouched right where it searched
  - a brief light doesn't make it notice, a held one does
  - noise makes it notice and head for the sound
  - walks over a crouched, still player
  - finds a standing one
  - the director nudge
  - patrols on its own
- **Regression suite:**
  - the scripted playtest walks the whole new route (basement, panel, zone 2, the
    lever, the end) with the Thing dormant throughout
  - death and respawn
  - Cable
  - leg tip
  - arm
  - the full descent (3 trips, zone 4, the ending)
- **Renders:**
  - the Thing in an open room, in corridors and in tight tunnels, under a
    floodlight and through the real torch
  - the eye glint down the tunnel
  - the silhouette crossing and then gone
  - a scripted notice / chase / freeze / lurch sequence
  - the ending

### "Make it scary" Phase 3: pacing
**Length:**
- 10 generated "quiet stretches" went into the map, in two passes. The map is
  372 -> 1623 columns: the underground is ~5x the old route.
- What they're made of:
  - flat floors with the ceiling rising and falling (3-8 tiles)
  - tall chambers and the odd crawl-under gap
  - pipes, sagging cables, junction boxes, dead strip lights and vents
  - stock boxes in the basement, water in zone 3
  - FUSE BOX signs every ~70 columns (wrong ones from zone 3)
- The stone -> flesh blend in zone 4 continues through its stretches.
- The tool that did this is a one-off script; the MAP / DECOR in
  `test_level.gd` are still the source of truth, and the new decor is marked
  `# ---- quiet stretch`.

**Encounter order** (the one you asked for):
- spiders -> teaching arm -> the eye -> the silhouette -> the lever and Cables
  -> zone 3, where the Thing hunts
- Moved to make room:
  - the leg in the vent: zone 2 -> zone 3b
  - the real Ceiling Arm: zone 2 passage -> zone 3b
  - the silhouette and its work light: open room -> a junction of its own
  - the teaching arm: basement -> zone 2
- Removed: a second spider group right after the lever (back-to-back with the
  Cable).

**Pacing node** (`scenes/levels/pacing.gd`, a child of the level):
- **Tension 0..1:**
  - builds over ~2 min without a real encounter, spikes for ~8 s after one
  - the awake Thing within 520 px pushes it up
  - the torch off or a deeper zone adds a little
  - in a safe room it drops to 0.05
  - it drives the drone (Phase 1), the film grain (+0.06) and the vignette
    (+0.20)
- **False alarms:**
  - one every 6-13 s at tension 0, down to 60% of that at tension 1
  - never in a safe room, during a silence, within 6 s of a real encounter, or
    with the Thing within 320 px
  - types are weighted per zone: far-away creature calls (the Phase 1 one-shots
    now live here), a tap behind you, pipe knocks (new synth sound), a vent
    rattle (`creature_taps_1..3`, at the nearest vent), and a FUSE BOX sign
    flicker (a dying light sputters on it for half a second)
- **Silence:** "hush" decor fires `Pacing.hush(4-8 s)` just before every
  scripted encounter. The hum bed, drips, false alarms and the drone all drop
  out.
- **Safe rooms:** zones 1, 2, 3 (in 3a, behind the collapse the Thing can't
  get through) and 4. Each has a working light, the bed 6 dB softer, no false
  alarms, and tension draining away.
- **The pacing log:** `GameState.mark_encounter(kind)` is called by spiders
  (first scatter per group), arms (reaching), Cables (moving), the leg, the
  glimpses, the Thing (noticing you, first time lit), Lures and the Tunnel.
  The same creature counts once per scare. `GameState.false_alarms` counts the
  rest. Phase 5 uses both.

**Other:**
- **Teaching arm:** `CeilingArm.harmless`. It reaches and feels around, but
  can't grab.
- **Stairs:** you could get stuck hovering one pixel above the bottom of a
  staircase if you let go of S early. Walking off now works near the bottom.

**Verified:**
- **New pacing test:** walks the shift, the basement and zone 2 at full walking
  speed, never stopping.
  - Real encounters at 0 / 61 / 62 / 59 / 61 s apart: spiders, teaching arm,
    eye, silhouette, Cables.
  - 22 false alarms against 5 real encounters (4.4x) in 254 s underground.
- **Descent test:** all 3 trips, every arrival, zone 4, the last stretch and
  the ending all work on the new map.
- **Regressions:** death and respawn (zone 3a), Cable grab/release, the leg
  (now 3b), the real arm (grabs, and retracts when you light its hand).
- **New check:** the teaching arm reaches all the way down over you and never
  grabs.
- **Renders:** the new stretches, all four safe rooms, a sign flicker.
- **No decor ended up inside rock.**
- **Cost:** the level loads in ~1.1 s instead of ~0.6 s; frame time is the same.

### The other creatures, redesigned (scary phase 4, creatures)
All behaviour rules are unchanged; this is how they look and move.
- **`CreatureDraw`** (`scenes/creatures/creature_draw.gd`): shared drawing for
  tapering limbs rim-lit on the torch side, knuckles, shaded lumps, beziers. It's
  the same technique that made the Wedged Thing read in the beam.
- **Ceiling Arms:**
  - 4-14 bones of irregular length, each bending the other way (a broken
    insect leg), scaled so the hand still reaches the floor.
  - Knuckles at every joint, extra bumps on long bones, veins.
  - A narrow hand, five 3-joint fingers 1.0-1.35x too long, dark nails.
  - Unfolding:
    - each bone takes 0.18-0.4 s, swinging open from folded with an
      overshoot, then a click and a 0.12-0.55 s pause
    - the last 3 bones take ~0.06 s each
  - Fully out: the hand sweeps side to side and the fingertips drag and tap
    the floor one by one, with quiet taps.
  - Lit: it snaps back at 1.8x the retract speed (a twitch and a crack); when
    it just gives up, it pulls back slowly instead.
  - It grabs the same way. It takes longer to get halfway out now
    (4.0 s vs 2.5 s in the test).
- **Spiders:**
  - Drawn with 8 legs (a 2-joint gait, front legs reaching forward), a pale
    mark on the abdomen, eyes that catch the light, and some size variation.
  - Crawling: bursts at 35-80 px/s, dead stops of 0.6-2.4 s, leg twitches,
    and 10% drop on a silk thread.
  - Fleeing: 0.08-0.22 s dashes and 0.04-0.16 s stops.
  - `Spider.draw_spider()` is shared with the leg.
- **The leg in the vent:**
  - While waiting, it's a spider that twitches instead of moving, with one leg
    too long.
  - Revealed: four knuckled bones in the Wedged Thing's palette, jerking out to
    30 px, the hooked tip tapping, then 3.5 s back in.
- **The Lure:**
  - The body is rebuilt: a ribbed, bloated sac on the ceiling and six limbs of
    differing reach, with elbows hanging and fingers dug into the ceiling.
  - Its head is an eyeless split skull lined with needle teeth.
  - The lure is a fat, segmented stalk in an S-curve from the jaw to the tube.
  - The tube rises and falls with its breathing (the tell).
  - The reveal (stalk taut, jaw splitting on a red throat, scuttling off
    sideways into the dark with the tube dragged up after it) replaces "sinks
    into the ceiling".
- **The Cables:**
  - The slither is an S-wave travelling from the head down the body, the front
    end reared ~9-12 px off the floor and swaying, with a faint sheen along the
    body so the shape reads.
  - Head:
    - a split rubber sheath and 7 copper strands that open and close and
      twitch
    - arcs jump between strands (unshaded, so they glow)
    - sparks and the spark light follow the head
  - Grab: two coils squeezing round your ankle (drawn in front of you), the
    rest of it taut and trembling.
- **The Tunnel:**
  - The underside is two rows of irregular lobes with creases and wet glints,
    swelling on a double heartbeat (every 1.4 s).
  - Branching veins that darken on the beat, pale gum-like ridges along its
    edge.
  - Mucus strands that stretch as it comes down and drip.
- **Fixed:** a tap/knock false alarm or a sign flicker still running when the
  scene changed (the ending) threw an error.

**Verified:**
- **Gallery renders** (before/after, floodlit and through the real torch) of
  every state:
  - the arm reaching, unfolding, and from the floor
  - the Cable slithering and grabbing
  - the Lure hanging, revealed and biting
  - the spiders, the leg, the Tunnel
- **Regressions pass:**
  - arm (grabs, and retracts when lit)
  - teaching arm (never grabs)
  - Cable (grab/release/return)
  - leg
  - death and respawn
  - the full descent to the ending
  - pacing (unchanged: encounters 61/62/59/61 s apart, 21 false alarms)

### Phase 4: the Thing's movement, death, visual tension
- **Proportions:**
  - natural height 132 -> 150 (it almost never fits)
  - thinner shoulders, torso, arms, legs and head-stalk
- **Bent forward when crammed** (`fwd` 0..1 from how squashed it is): shoulders
  go up against the ceiling, the head-stalk swings down to hang in front of
  the chest (it's leaning towards you), knees lift harder towards the ceiling.
- **Dust:** particles where the shoulders scrape the ceiling, drawn like the
  environment (visible out of the beam), only while moving crammed.
- **Legs:**
  - The smooth curve is replaced by five bones, each kinked the other way,
    with a knuckle at every joint.
  - 35% of patrol steps test the floor 1-2 times before committing (short
    lifts, each with a tap).
  - Chase steps land randomly off-target and lift higher (messy).
  - A lurch out of a freeze lets up to 6 legs step at once.
- **Idle:**
  - no sway when it isn't moving (only breathing)
  - every 1.8-6 s one or two legs twitch up and slap back down
- **Head:**
  - On notice, it snaps to you over two frames.
  - The body's lean eases after it at 5 px/s.
  - While hunting, the head-stalk is anchored to the un-bobbed shoulder line,
    so it stays dead still and locked on you while the body bobs and lurches
    under it.
  - Frozen, the head no longer turns towards the light.
- **Lurch:** an 8 px kick (was 5) plus the leg scramble.
- **Eye glint:** brighter (a cross and a halo).
- **Visual tension (Pacing / PostFX):**
  - the vignette pulses on a double heartbeat, scaled by how close the awake
    Thing is (300 px), only while it isn't lit
  - every hush schedules a 0.25-0.45 s torch flicker 1-2.5 s into the silence
  - new zone 3-4 false alarm "torch": a 0.15-0.4 s flicker
- **Death:** `AudioDirector.set_world_silent()` mutes the World and Distant buses
  and the drone. The caught sting (UI) plays out, then 2 s of silence, then
  the respawn and the sound comes back.
- **Fixed:** particles with no texture draw nothing in Godot. The Thing's dust and
  the Cables' sparks now have a 1 px texture, so the Cables' sparks finally show.
- **Fixed:** a false-alarm tap/knock or a sign flicker still running at a scene
  change threw an error.

**Verified:**
- **Rebuilt behaviour test (it got lost earlier, now kept outside the repo):**
  all 18 checks pass with the new movement:
  - hearing at 31 / 90 / 213 px
  - the 0.80 s notice freeze
  - chase at 68 px/s in a 64 px corridor
  - the 1.00 s light freeze, then it keeps coming
  - loses you after 3.0 s, searches and gives up while you're crouched right
    there
  - walks over you, and finds you standing
  - the director nudge, and patrolling on its own
- **New systems test:**
  - the torch flickers 1.0-1.2 s into a silence
  - the vignette pulses at 0.53-0.70 with the Thing 90 px away and unseen, and
    drops to 0 once you light it
  - death is black with the world muted for the whole 4.2 s, and the sound and
    controls come back afterwards
- **Renders:** open room (patrol and chase), corridor (crammed, bent forward,
  head hanging), walking with dust, through the real torch.
- **Regressions:** arm, teaching arm, Cable, leg, death, the full descent to the
  ending.

### Phase 5: the full run (plus the black arm and the scarier torch)

**Black arm** (`ceiling_arm.gd`, both the ceiling and floor-grate arms):
- near-black skin (0.05) with a dark edge
- an oily sheen on the edge facing your torch, and a highlight down each bone,
  so it still reads against dark brick
- thicker bones (6 px at the root, 3.2 at the wrist), a wider palm and
  fingers; yellowed nails
- **Caught in the light:**
  - Lit, it now freezes for 0.35 s (fingers splayed, trembling), THEN whips
    back.
  - Before, it vanished in 2 frames, so a black arm was basically never seen.
  - It can't grab during the freeze.

**Scarier torch** (`torch.gd`, `light_textures.gd`). The gameplay cone is
unchanged (40 degrees, 120 px):
- a new beam texture: a tight hot centre (24 degrees) with a faint ring at its edge,
  a dim dirty spill around it, smudges and two dark streaks (lens dirt)
- warmer, dirtier colour; brighter centre (energy 2.7) so the edges fall off
  harder
- the aim lags your mouse a hair and shakes more as tension rises
- brownouts: a 0.04-0.12 s dip to 55% every 5-14 s, more often per zone
- dust motes drifting in the beam
- the glow round the player is dimmer (0.45 -> 0.3), so the beam is the only
  real light

**Full headless run** (`_smoketest/full_run.gd`, a bot that plays the whole game
from the shift to the ending):
- **How it plays:**
  - uses real inputs to move, crouch, run, climb stairs and hold E
  - the torch is aimed by script, as a player would: ahead, at arms, at spiders
  - torch off when the Thing is within 450 px; creeps when it's within 300
  - hides under it (dark, still, crouched) and stays down until it's 110 px past
  - if it's spotted: light the Thing to freeze it, run, go dark
  - after 4 deaths in one section it would turn the Thing harmless there and
    log it (it never needed to)

| | seed 29 | seed 11 |
|---|---|---|
| Time to the ending | **11.5 min** | 13.3 min |
| Real encounters | 15 | 18 |
| **Average gap between encounters** | **42 s** | 40 s |
| Longest gap | 62 s | 62 s |
| False alarms | 51 (3.4x real) | 57 (3.2x real) |
| Deaths | 1 (the Lure bite) | 3 (Lure bite + 2 in zone 3b) |

**Timeline (seed 29):**

| Time | What happened |
|---|---|
| 1:04 | power cut |
| 1:16 | torch |
| 1:31 | basement |
| 2:22 | tunnels |
| 5:49 | trip 1 |
| 5:59 | zone 3a |
| 7:58 | trip 2 |
| 8:12 | zone 3b |
| 9:38 | trip 3 |
| 9:57 | zone 4 |
| 10:28 | Lure bite |
| 11:19 | climax |
| 11:31 | ending |

**Gaps by zone:**
- **Zones 1-2:** 61 / 62 / 59 / 60 s, the same on both seeds (all scripted).
- **Zone 3:** 61 / 19 / 44 / 44 / 1 / 25 / 18 / 23 s.
  - It gets denser: the Thing adds its own moments on top of the scripted ones.
  - The "1 s" is the leg hiding among spiders, so it's really one moment.
- **Zone 4:** 60 / 51 s, then the climax.

**What I changed because of the run:**
- The Thing walking right over you now counts as an encounter for pacing
  (`thing_pass`).
  - Before, the scariest moment in the game didn't reset the pacing clock.
  - So false alarms could start right after it, and zone 3 looked like it had
    96-128 s dead gaps when it didn't.

**Regressions, all pass:**
- AI 17/17 and the Phase 4 systems test 5/5
  - These two time themselves on the wall clock: run them without `--fixed-fps`.
- arm, teaching arm, Cable, leg, death
- the full descent to the ending

**Clips:** recorded with Godot's movie writer through the same bot, captioned,
and brightened for phone screens (the real game is darker).

### Visible in the dark + the Thing re-animated (your "torch system isn't great" ask)

**The rule now: darkness hides DETAIL, not existence.** Every creature is drawn
twice (`CreatureDraw.add_night_pass`):
- **The night pass** is always visible: a black silhouette, darker than the
  walls, with a cold edge where faint light catches it, and a pale eye on the
  Thing.
  - Arms, spiders and the leg get it through a shader
    (`shaders/creature_night.gdshader`). It turns their own drawing into night
    tones.
  - The Thing draws its own night colours.
- **The torch pass** is the old drawing on top. Your beam (and a few worklights)
  fades in the real skin, bone, ribs and gut.
- **The Lure is the one exception** while it waits: it IS the light, and what
  holds it is the secret. When it shows itself (the choice reveal, the bite)
  the body is drawn unshaded, so you see it torch or not.
- **Cables were already always visible** (they're disguised as scenery).

**Animation toolkit (`scripts/anim/`):**
- `Dyn`: second-order springs with a personality: speed, damping, and a
  response that can anticipate. Gives overshoot, settling and follow-through.
- `VerletChain`: limbs with inertia that swing, trail and drag, pulled towards
  a posed shape.
- `IK.two_bone`: hip -> knee -> foot with fixed bone lengths.

**The Thing, rebuilt on it.** Behaviour, senses and speeds are unchanged; this
is only how it moves.
- **Legs:**
  - IK, so the bones keep their length: knees fold up towards the ceiling
    instead of legs stretching like rubber.
  - Feet planted in the world, stepping in two alternating groups (a wave gait).
  - Wandering, it PLACES each foot (up, a hang, set down) after a beat of
    hesitation, sometimes testing the floor first.
  - Hunting, it throws its legs forward and slams them down.
- **Body:**
  - The pelvis and chest are springs in world space, so it has weight: starts
    lag, stops overshoot and settle, and the chest whips after the pelvis.
  - Every footfall jolts up through it, and lifted legs make it sag.
- **Head:**
  - Glances and holds while it wanders, with anticipation (it dips the wrong way
    for a beat first).
  - Stopped, it listens, usually tilted your way.
  - Searching, it sniffs in quick jerks.
  - Noticing you, it snaps round in 2 frames and wobbles.
  - Hunting, it hangs dead still in the air, locked on you, while the body bobs
    under it.
- **Arms:** verlet chains: the blades hang to the floor and drag, swing when it
  stops, trail when it lurches.
- **Acting:**
  - Asleep, it's hunched.
  - The wind-up when it notices you: a jolt upright, then it coils, rears back
    and the blades lift.
  - Hunting, it's pitched forward and low.
  - Frozen in your light, it strains on the spot, updating on threes like
    stop-motion.
  - A lurch out of the freeze shoves the whole body.

**Verified:**
- AI test 17/17, systems test 5/5
- arm, teaching arm, leg, Cable, death
- the full descent to the ending
- renders of the Thing and the other creatures with no light at all, and in the
  torch

### Round 2, Phase 1: debug tools

- **F3:** a Thing section at the top in plain words (`WedgedThing.debug_info()`)
  plus a line for the nearest arm, Cable and Lure. The old one-line state dump
  stays underneath in grey.
- **F3 world gizmos** (`scenes/ui/debug_gizmos.gd`, unshaded, drawn over
  everything):
  - hearing circle
  - sight circle
  - a line to you while it sees you
  - the last-known X
- **F4:** a pacing overlay (`main.gd _pacing_text()`). The false-alarm timer
  mirrors `Pacing._alarm_tick`'s rules, so its pause reason is the real one.
- **Supporting changes (behaviour unchanged):**
  - `GameState.make_noise()` now records what made the noise ("footsteps",
    "running", "climbing", "switch", "boards").
  - The Thing keeps `notice_why` (plain words) and how long ago it last had
    you.
  - The overlays are RichTextLabels in `ui.gd`.

### Round 2, Phase 2: tuning

- `pacing.gd`:
  - `alarm_interval` 25-60 s
  - false alarms 3-4 dB quieter
  - `_last_sound` means no sound plays twice in a row
- **The encounter gate** (`Pacing.encounter_ready()`, `GameState.encounter_ready()`):
  - Zones 1-2: a fresh random gap in 40-110 s after every encounter. Zone 3: a
    30 s minimum. Zone 4: none.
  - Gated: Ceiling Arms (come out), the leg (reveal), the eye glimpse (it only
    takes its place out of view), the crossing silhouette, Cables (a switch
    heard while shut is remembered, and it comes when the gate opens if you're
    near), Lures, and the Thing's director nudge.
  - Spiders still scatter (that's just spiders), but only count as an encounter
    with the gate open.
  - The Thing: while the gate is shut, its patrol picks points that don't
    cross within 200 px of you, and it turns away if it's heading your way.
    Hearing, sight and light still work exactly as before (the rules you learn
    never lie).
- **Lure 3:** `_told`, a 0.4 s cord jerk and a 0.14 s red flicker (buzz pitch
  drops) when you're 3 s of walking away at your current speed. New
  `checkpoint` decor ~10 s before it.
- **The Thing noticing you in zone 3+** calls `pacing.hush(3-5 s)` (no torch
  flicker). The hum, drips, false alarms and drone drop out and creep back.
- **Overlays:** F4 shows the gate; F3's Lure line shows the tell; F3 NEXT shows
  when the nudge is held.

**Measured (full bot run, 2 seeds, old long layout):**

| | seed 11 | seed 29 |
|---|---|---|
| Time | 11.6 min | 11.9 min |
| Average gap | 56 s | 54 s |
| Zone 3 gaps | 31-65 s | 31-65 s |
| False alarms | 12 | 12 |

- **Zone 3:** every gap is at least 30 s. The one 29 s gap is the zone 4
  climax, which isn't gated.
- **False alarms** were 51-57 before.
- **Zones 1-2 are still ~60 s apart**, because the long corridors space them
  anyway. The gate starts doing the work once Phase 3 makes the layout denser.
- **Seed 29 "ghosted" zone 3a.** The bot waited to be walked over by a Thing
  that kept turning away from it (the gate). A player would follow it; my bot
  just waits.

### Round 2, Phase 3: level structure (a network of short sections)

- **The map is generated** (`tools/gen_network.py`, run from the project folder; it writes
  `MAP`, `DECOR` and `SECTIONS` in `test_level.gd`).
  - The shop, storeroom, stairwell and the B1 landing are unchanged.
  - Everything below is 21 sections of 14-32 tiles, each in its own pocket of
    rock (22-column separators, so the camera never shows the next one).
  - The map went from 1623 to 942 columns.
  - Two sections are stacked over others, reached by ladders: the staff room
    over Z2-1, the sleeping alcove over A3.
- **The route** is the one in the header of `test_level.gd`. Every encounter is
  still there, redistributed:
  - zone 1: spiders
  - zone 2: teaching arm, eye, silhouette, lever + Cables
  - zone 3a: Lure 1, floor arm, spiders, the Thing, Lure 2 / the honest light
  - zone 3b: leg, real arm, the Thing, timed door + Cable
  - zone 4: Lure 3, the climax, the squeeze
- **New props:**
  - `BackDoor` (W, fade, creak/clunk, rattle when locked; looks: metal, wood,
    sealed, ajar, arrival). The level keeps the door map: `_back_doors`,
    `use_door()`.
  - `Landmark` (12 kinds, with return-trip changes: turned / missing /
    double / move).
  - `StoryProp` (crisps stacks, kettle table, rota, stock cage, sleeping bag).
  - `BackDetail` (doorways into dark rooms, grates).
  - `foreground.gd`, the parallax layer: 1-2 items per section, 1.35x.
- **Return trips:** `Descent._on_main_bottom` no longer teleports. The stairs
  always come down to B1. The sealed "deeper" door (`go_deeper()`) opens after
  each trip onto that trip's arrival door. `apply_shop_changes` also changes
  the landmarks.
- **Player:** walks up one-tile steps (`_step_up`), and the camera doesn't
  jump.
- **The climax** now puts the Thing at most 260 px behind you, but never
  outside the section: it comes through the door behind you. The trigger
  moved earlier in D3 so the chase has room.
- **Fixed for the network:**
  - The crossing silhouette needed only "you're past this x". Now it needs you
    in its room; before, it fired from zone 3.
  - The eye glimpse only takes its place while you're on your way to it, and
    stands down if the gate shuts again first.
- **F3:** a SECTION line with where each door goes.
- **Tests:**
  - The AI test (18/18) now runs in a hidden test arena at the far end of the
    map (no doors, never visited in play), because its distances need long
    corridors.
  - Systems 5/5; arm, teaching arm, Cable, leg, death all pass.
  - `descent_test.gd` is retired. The full bot now covers all three return
    trips, B1's changes and the deeper door.

**Full bot run on the network (2 seeds):**

| | seed 11 | seed 29 |
|---|---|---|
| Time to the ending | **7.7 min** | 8.1 min |
| Real encounters | 9 | 10 |
| **Average gap** | **40 s** | 43 s |
| False alarms | 6 | 6 |
| Deaths | 1 (Lure 3) | 1 (Lure 3) |
| Section changes | 29 | 29 |

- **The old long layout** took 11.6-11.9 min. The bot walks flat out and
  never explores, so a person should land around 11-14 min.
- **Zones 1-2 only fire 1-2 encounters for the bot.** It's through zone 2 in
  ~60-70 s, and the 40-110 s gate holds the rest (eye, silhouette, Cables).
  They're there for anyone slower, or on the backtrack. Options in Decisions.
- **Zone 3:** everything gated is 30+ s apart. The Thing noticing you is never
  delayed (the rules have to stay honest), so a "thing" can land soon after
  something else (11 s once).
- **The bot gave up hiding in 3a on seed 29.** With the gate shut, the Thing
  won't walk over you, and in a 30-tile room it hovers. A person would edge
  past it. The bot just waits.

### Round 2: the dark rule (your change before Phase 4)

- **The Thing:**
  - The night pass is now invisible beyond 60 px (horizontal distance to you).
    Inside 60 px it fades in: ~0.13 at 60, full at 20 (`WedgedThing.night_alpha()`).
  - The glint counts within ~30 degrees of the beam (the cone's 20 + 10 of
    slack) out to 340 px.
  - F3: a faint 60 px circle.
- **Ceiling Arms, spiders, the leg:** no night pass, torch only. Their `_paint`
  stays shared, so it's one line to bring it back.
- **The Lure and Cables** are unchanged. All the animation work stays.
- **Phase 8 (your call):** "closer when you look back" and "edge of the
  light" go in as originally written, plus stop-motion jumps while it's inside
  the 60 px silhouette zone.

### Round 2, Phase 4: hiding

- **`HidingSpot`** (`scenes/props/hiding_spot.gd`): kinds shelf, pallet, tarp,
  cage, stairs, pipe, cupboard, freezer. Hold-E to get in (0.3 s); it records
  `occupied` and `seen_going_in`. The level places them with "hide" decor (13
  spots).
- **Player:**
  - `hide_in()` and `leave_hiding()`.
  - While hidden: no movement and the torch is off; E gets you out, Shift
    holds your breath (`BREATH_MAX` 4 s).
  - On a gasp: `make_noise(170 px, "gasp")`.
  - The 4 s is a budget that refills as you breathe, with a 1 s lockout after
    you let go.
  - Breathing sounds (synthesised breath in/out, exhale, gasp) go from -30 to
    -14 dB with tension.
  - `hearing_radius()` while hidden: 0 holding, else 8-36 px with tension.
  - Camera: floor level and zoom 1.3 under shelves, 1.15 elsewhere.
  - The sprite is hidden in enclosed spots and lies flat under shelves.
- **The view from inside:** `scenes/ui/hide_view.gd`, under the fade (death
  still goes black over it).
- **The Thing:**
  - When you get in, `_on_player_hiding` decides if it saw. Sight works,
    noticing you counts, hunting and tracking you counts.
  - Hidden and not seen = can't be seen. Hearing still works (your
    breathing).
  - If it hears you in there (a notice within 40 px of your spot), the spot
    counts as found.
  - `_check_hidden`: found -> it pulls you out (caught) when it reaches the
    spot. Not found -> a 65% chance to stop outside (within 56 px) for 2-6 s,
    head turned to the spot.
- **Fixed on the way:** the Phase 2 "turn away from you while the gate's shut"
  rule made the Thing dither on top of you after walking over you (every
  target counted as crossing you). It now only blocks targets while it's
  still on its way to you.
- **Arms and Cables** don't grab you while you're hidden.
- **F3:**
  - a HIDDEN line (kind, held breath, SAW YOU GO IN, breath range)
  - Thing WHY gains "heard you breathing" and "heard you gasp"
  - Thing NEXT gains "stopped outside your hiding spot, moving on in x s" and
    "coming to pull you out of the <kind>"
- **New test `hide_test.gd` (5/5):**
  - not seen + holding your breath as it passes: survives
  - not seen + breathing: heard, pulled out
  - seen going in: pulled out
  - holding too long: gasp, found, pulled out
  - tapping Shift doesn't reset the 4 s
- **Regressions:** AI 18/18, systems 5/5, arm, teaching arm, Cable, leg, death.
  - The systems test's flicker check now waits 4 s of time, not 240 frames
    (it was flaky on a busy machine).
- **The bot uses spots:**
  - It hides when the Thing is coming its way (or has lost track of it) and a
    spot is within 130 px on its side.
  - It holds its breath when the Thing's within 46 px, gets out once it's gone.
  - It counts a hide as "saved" only if the Thing came within 46 px and left.

- **Fixed after the first bot runs:**
  - **Breath-holding exploit:** tapping Shift reset the 4 s, so you could
    hold your breath forever. The 4 s is now a budget. It refills at the rate
    you breathe, and after you let go you need ~1 s of breathing before you
    can hold again.
  - F3 shows "no (x of 4 s used, refilling)".
  - New hide_test case 5 checks it: hold 3 s, let go, re-press at once
    (locked out), breathe 1 s, hold again: the gasp comes 2.5 s in, not 4.
  - **Bot bookkeeping:** it kept E held after getting in, so its first "get
    out" did nothing and every hide counted twice. That's fixed; the first
    numbers I had were doubled.
- **Bot results, 16 runs on the final code** (seeds 11, 29, 47, 83,
  101-112; the runs aren't fully deterministic):
  - Time to the ending: 6.1-7.4 min, average gap between encounters 33-44 s.
    Every run dies once in zone 4, which has no spots.
  - Zone-3 deaths in 3 of 16 runs, none while hidden.
  - **Spot hides: 2 in 16 runs.** One saved it: the Thing came within 46 px
    and walked on. In the other it never came close. **Caught while hidden:
    0.**
  - In the 4 runs before the breath fix: 6 hides, 3 saved, 2 never close, 1
    caught.
    - That one catch went in "unseen". Most likely it heard the bot breathing
      in the one frame between re-holds (the exploit above, now closed).
    - I couldn't reproduce it; the bot now logs the cause on any hidden
      catch.
  - **Why so rare:** the Thing only hunts in zone 3, and zone 3 has 3 spots
    (A2 pipe, A3 shelf, C3 cupboard), as you asked ("few").
    - The bot only hides when one is within 130 px on the safe side as the
      Thing comes. Otherwise it crouches in the dark, which still works.
    - The 10 spots in zones 1-2 never get used against the Thing, because
      it doesn't hunt there. They only shield you from Arms and Cables
      (neither grabs you while you're hidden).
### Round 2: fixes before Phase 5 (your list of 6)

1. **Zone 1-2 gate:**
   - `Pacing.encounter_ready(kind)`: in zones 1-2 only `"glimpse"` and `"leg"`
     are gated, at 25-70 s (was 40-110 s, on everything).
   - The eye and silhouette glimpses and the leg pass their kind. Everything
     else (the teaching arm, the Cables, spiders, the lesson) is ungated
     there.
   - Zone 3 (30 s on everything) and zone 4 (none) are unchanged.
   - New `gate_test.gd`. teach_arm_test and cable_test now fire the zone 2
     encounters straight after another encounter.
2. **Doors:**
   - `TestLevel._thing_follows()` runs on every door use.
   - It follows if it's hunting you (noticed, chasing, frozen), in the same
     room, and the door on your side is two-way, not locked and not
     `NO_FOLLOW_DOORS` (`d3_d4`).
   - `WedgedThing.follow_through(door)`: it's hidden and inert for 2-4 s
     (no catching, no light probes, can't see you hide). At 0.5 s left the
     door's `swing_open()` creaks and draws it ajar for 2.2 s. Then
     `_come_through()`: at the door, legs re-planted, CHASE, its span
     recomputed for the new room.
   - Last known = the door, so if it can't hear or see you it searches there.
   - New `door_follow_test.gd` (11 cases): follow, creak-then-out timing (2-4
     s), still hunting, loses you and searches and patrols that room, back
     through (it follows you back), patrolling (doesn't follow), the climax
     door (doesn't), hid before it came out (not found), it sees you hide
     (pulled out).
3. **The hiding lesson:**
   - `scenes/creatures/thing_lesson.gd`: a WedgedThing puppet with its own
     steps (WAIT, WARN, WALK, LISTEN, NOTICED_YOU, CHASE_YOU, GIVE_UP,
     LEAVING, DONE).
   - Placed by `lesson` decor in Z2-4; it comes from `z24_z26` and leaves by
     `z24_z23`.
   - The warning: the drag loop ramps -26 to -6 dB with taps speeding up,
     from behind that door, plus a 12 s hush. The narrator line `hide` is new
     (priority 3, waits up to 8 s if the voice is busy).
   - Walks at 22 px/s.
   - Notices you in the open when it hears or sees you, or you're within
     70 px. Chases at 62 px/s, only to the door.
   - Never catches.
   - New `lesson_test.gd` (7 cases) and `lesson_shots.gd` (renders).
4. **Spots:**
   - Zones 1-2 go from 10 to 5. Zone 3 goes from 3 to 7, and A2's pipe moved
     to the Thing's side of the water (it can't cross the step).
   - Farthest point from a spot: A3 144 px, C3 128, A2 (its side) 128, C2
     208, A5 288. A1, C1 and C4 have none.
5. **PROGRESS** cleaned (Known bugs, Decisions to check).
6. **The bot:**
   - It hides in the lesson (holds its breath as it comes over, gets out when
     it's gone). When the Thing goes behind a door after it, it hides if a
     spot is near (not by the door), else keeps going away from the door.
   - It now holds its breath only within earshot (its breathing radius + 10
     px) instead of 46 px.
   - The report adds door follows and the lesson's outcome. `HIDEDBG=1`
     prints the hiding state every 1/3 s.
   - **Found a bug:**
     - In the first 12 runs, 5 of 19 zone-3 hides ended "caught while
       hidden", every one the same way. The Thing's patrol point landed on the
       spot (once 5 px from it), it walked there, then took its normal
       1.5-4.5 s listening pause on top of the bot. Walk-in plus pause beat 4 s
       of breath, so it heard the bot and pulled it out.
     - Fix: `_over_hidden_player()`. It doesn't pause on top of a spot it
       didn't see you enter; it picks its next point and walks on.
     - New hide_test case 6 fails without the fix and passes with it.
   - **Results, 12 runs on the final code** (seeds 11, 29, 47, 83, 101-108):
     - Time to the ending: 6.5-8.7 min. 10-14 real encounters, average gap
       29-34 s.
     - Deaths: zone 4 once per run (the third Lure's bite), **zone 3: none**.
     - **The lesson: 12/12 "walked right over you"** (hid in the tarp, held
       its breath, it left).
     - **Zone-3 hides: 6, saved 4** (it came within 46 px and walked on),
       never came close 2, **caught while hidden 0**.
     - **The Thing followed through a door: 0 times.** The bot never got
       chased at a door in these runs; door_follow_test covers it instead.
- **Regressions:**
  - AI 18/18, systems 5/5, hiding 6/6, gate, door-follow 11/11, lesson 7/7.
  - Teaching arm, Cable, arm, leg and death all pass.
  - The door-follow test's "hid before it came out" case was luck-dependent
    (its test spot was 48 px from the door, inside the area it sniffs). Now
    the spot is 112 px from the door and the test holds its breath only in
    earshot: 3/3.

### Beta savestates (your request after the fixes)

- **`autoload/save_states.gd`** (autoload `SaveStates`), `ENABLED` to switch
  it off.
- **Keys:** `main.gd` calls `register_level()` after the build. Every stateful
  node (shop tasks, triggers, levers, heavy doors, the panel, Lures, the leg,
  glimpses, the lesson, hiding spots, the fuse sign, the CCTV man) gets a key
  from its script and its order in the tree. That's the same on every fresh
  build, so a key that's gone at save time = used up.
- **Save:** JSON with version, a level signature (a hash of the keys) and
  "where" text, plus:
  - run: zone, trips, checkpoint, changed, the encounter log, false alarms
  - player: position, facing, stamina, torch, the spot you're hidden in
  - Act 0, descent (pending "deeper" trip, the lie said)
  - pacing, spoken narrator lines
  - the Thing: position, spawn, awake, state, anger, climax speed, last known
  - per-node states, and the list of used-up nodes
- **Load:** reload the scene. The new main registers the level, then
  `_apply()` (after two physics frames) replays everything:
  - the power cut at once
  - the trip's shop changes
  - frees what was used up, restores each node's state
  - zone, then the player
  - the Thing last: hunting comes back as a chase at you, behind a door comes
    back as chasing out of that door
  - your hiding spot
- **Tests:** `savestate_test.gd` (20 checks, a busy mid-game state round trip)
  and `savestate_test2.gd` (Act 0 before the cut; zone 2 before the lesson,
  which still plays; mid-chase, still chasing). All pass. The regressions all
  pass too.

### The Cable softlock + the no-softlocks audit (your playtest bug)

- **The bug:** CableCreature's GRAB had one exit (1 s of continuous light),
  no timeout and no failure. If you didn't know about the light, you were
  stuck forever.
- **The Cable now:**
  - `escape` meter 0..1. Each E (`struggle()`) adds 0.055, so ~18 fast
    presses, ~2.5 s.
  - In the beam: +1/s (`release_light_time` 1 s). It drains 0.3/s once 0.35
    s pass without a press or light.
  - `drag_speed` is set per grab: distance to the gap / `DRAG_TIME` 5.5 s.
  - Into the gap (within 6 px) or `HOLD_MAX` 8 s = `player_caught`.
  - Taps play from inside the gap within 110 px, faster and louder as you get
    closer.
  - The gap is drawn behind you (z -3) at the floor under the fixing.
  - The coils' radius, slack and slip follow the meter.
  - `GameState.cable_grabs` drives the once-per-run "light" line (new
    narrator line).
- **The player:**
  - `holder`, `on_grabbed()` (stumble, shake 2.5, the torch jerks 0.5-0.9
    rad and flickers), `release_hold()`.
  - While held: E is the struggle. You face away from the pull, lean against
    it, and each yank throws you further.
- **The torch on your own feet:** checked. The tip sits at the ankle, the
  probe points include it, and a beam aimed at your feet has it inside the
  cone with clear line of sight.
- **The audit, every hold or lock** (each now has a case in
  `softlock_test.gd`, 23 checks, all pass):

| State | How it ends | Test |
|---|---|---|
| Cable grab | escape, or the gap ~5.5 s, cap 8 s | caught 5.2 s; drag blocked: 8.0 s |
| Ceiling Arm | a grab is instant death, never a hold | yes |
| Lure bite | lunge 0.25 s -> death (now even if the gate shuts mid-lunge) | 0.3 s |
| Hiding | E always gets you out; pulled out = death | 0.03 s; death |
| The hiding lesson | never holds or locks you, always ends | done in 17 s |
| Back-wall doors | 0.5 s fade; a death mid-door wins, doors still work | yes |
| Ladders | your choice to hang there; down + a step off; death resets | yes |
| CCTV screen | any key, Esc, or 10 s by itself (new) | 10.0 s |
| Death sequence | 4.6 s, then you're free | yes |
| "Deeper" door / stairs up | ~1.2 s; a death mid-fade no longer seals it | yes |
| Anything else | Esc -> Restart from checkpoint | from a Cable grab: 0.8 s |

- **Infrastructure:**
  - `TestLevel._interrupted()`: a death or restart is under way. Doors and
    descent check it after each fade and back out.
  - `UI.cut_to_black()` now holds the black until `release_black()`; other
    fades' tweens still run and finish, so nothing waiting on them hangs.
- **cable_test** rewritten (9 checks): nothing (caught 5.2 s), mash only (free
  2.5 s), torch only at your feet (1.1 s), both (0.7 s), the drain, "light"
  once, taps near the gap, the coils loosen.

### Stalker rework, Phase A: size + visibility

- **Size:**
  - `NATURAL_H` 150 -> 70 px. Height is `clamp(gap - 8, 40, 70)`: 70 in
    rooms, 56 in the 64 px tunnels.
  - The rig was built for 150 px. Every absolute pixel offset in it is scaled
    by `K` = 70/150: leg layout, bone roots, kinks, step thresholds and lifts,
    footfall kicks, sinks and leans, shoulder width, elbows, blade tips,
    spikes, torso half-widths, hip ring, gut.
  - Limb thickness uses `KW` 0.6 with 1-3 px minimums, so it stays readable
    and spindly.
  - `PELVIS` 0.42 -> 0.48 (longer legs): hunched at 56 px its pelvis is still
    above a crouched player.
  - It bends forward sooner (`_fwd()` from 5% squeezed), so the 64 px tunnels
    hunch it.
- **Always visible:** `night_alpha()` is 1.0 (the night pass is always fully
  drawn), the F3 60 px circle is gone, and the eye glint at the torch stays.
- **Ducking:**
  - `duck_out()` / `duck_in()`, 0.9 s. They fold its height to 30 px (the
    door frame is 36) and push its head down and forward, then unfold: head
    first, body after. Out: a fade in from the doorway's black first. In: a
    fade at the end.
  - It doesn't walk while ducking.
  - Used when it comes through a door after you, and by the hiding lesson's
    entrance. Phase C uses `duck_in()` when it goes into doors.
- **Renders:** `_smoketest/stalker_a_shots.gd`.

### Stalker rework, Phases B and C: the relentless AI, doors and ladders

- **Phase B**, in `wedged_thing.gd` (THE STALKER block):
  - It never sleeps again once it's loose (`stalking`).
  - The director every 20-40 s (`_near_point`, clamped to the floor stretch
    you're on).
  - Noises: `_on_noise` sends it to search the source (`_start_search`, 8-12
    s); your own noises make it notice you.
  - Sight while hunting is 420 px with a clear line, torch or not; unaware
    in the dark, only you moving upright within 80 px.
  - The lunge (`_start_lunge`/`_lunge_tick`), flat speeds, footsteps on the
    Muffled bus from other rooms (`_tap`).
  - The player: 6 s sprint, then a 68 px/s jog with panting.
  - Pacing ignores its encounters.
- **Routes (B, extended in C):**
  - Portals are door pairs plus ladder up/down (`_all_portals`).
  - `_span_at` caches the walkable stretch of floor from any point (scanned
    with its own movement rules). `_plan_route` is a breadth-first search
    over portals.
  - `_go_toward` walks the route; at a portal it ducks into the door
    (`_enter_door`, then `_go_behind`, then `_come_through`) or climbs
    (`_climb_tick`, 22 px/s).
- **Phase C following:**
  - `TestLevel._thing_follows` passes the distance. Hunting: `follow_through`
    (close: 1-1.5 s; far: it walks). Heard you (patrol/search, within 260 px):
    `follow_heard`.
  - It's blind to you while you're mid-door (your 0.2 s fade happens at the
    door you're leaving).
- **Doors sounds:** `BackDoor.swing_open(bus, reach)` plus a clunk when it
  settles shut; muffled when the door isn't in your room.
- **Heavy doors:** `_force_door` / `_shut_door_toward`; then it re-scans its
  floor after 1.2 s.
- **No camping:** `_can_get_to`, `CANT_REACH_GIVE_UP` 4 s, `SHRUG_TIME` 20 s,
  `_wander_off`. This was found by the bot: seed 83 sat for an hour at
  Z2-3's crouch gap with the Thing on the other side.
- **Fixed on the way:**
  - A leftover second "perceived -> notice" in its patrol skipped the new
    guards.
  - The director's "your area" could land outside your room, so no route
    matched.
- **Tests:**
  - `stalker_b_test.gd`, 11 checks: loose after the lesson; reset keeps it
    patrolling; the director A3 -> A5 through a door; investigates a switch;
    sprint and jog; lunge hit and dodge; still in its sight doesn't lose it;
    muffled footsteps.
  - `stalker_c_test.gd`, 8 checks: close follow 1.2 s; heard follow 1.4 s;
    far follow walks there (5.9 s); its own door use (muffled); the ladder
    (22 px/s); forcing the timed door; the climax door.
  - `ai_test` and `door_follow_test` updated to the new rules.

### Stalker rework, Phase D: scarier, the bot, the report

- **It sees you:** `_notice` plays the sting and the new `scream` sound
  (creature_call.ogg on the world bus, not distant) and snaps its head (the
  existing two-frame snap). The `screams` counter feeds the report.
- **The chase:** `Pacing._update_chase`.
  - While `thing.is_hunting()`: `_silent_left` and `hush_drone` are held
    (hum, drips, false alarms and drone are all out). `chase` (0..1) builds
    at 0.35/s towards 0.45 + 0.55 x closeness.
  - Heartbeat: a synthesised lub-dub, every 0.95 s down to 0.36 s, -24 to
    -3 dB.
  - Your breathing: breath_in/out every 0.9 s down to 0.4 s, unless you're
    sprint-panting already.
- **The silence after:** chase -> SEARCH with you gone gives `after_silence`
  3-4.5 s. Ambience is held out, the heartbeat cuts, and
  `WedgedThing.go_quiet()` mutes its taps, drag and breath. Then they come
  back while it searches.
- **Zone 4:**
  - The trip-3 relocation keeps it out (`thing_active` false). Zone 4 has no
    hiding spots and its arrival room is a dead end, and the bot died 4 times
    a run there with it loose.
  - `TestLevel.on_respawn()` re-arms the climax after a death or a restart in
    zone 4.
- **The bot:**
  - Runs for the nearest door that isn't past the Thing, including the one
    it's standing at and the climax's (`escape_door`).
  - Hides on the other side before it comes out.
  - Sprints on a lunge wind-up, and freezes it with the torch when it's
    within 70 px and the door's further.
  - Keeps the torch off within 450 px from the moment it's loose.
  - Fixed: it stayed in "going up the stairs" after a death on the way up.
- **New test `stalker_d_test.gd`** (4 checks): sting + scream + snap; chase
  ambience out + heartbeat + breathing; the 3-4.5 s silence with its feet
  muted; its footsteps back while searching.
- **Every test passes:** AI, stalker B/C/D, door-follow, lesson, hiding,
  both savestate tests, Cable, gate, softlock, death, systems.

## Untested
- Audio, by ear (no sound card here).
- Real input feel: mouse aiming, camera lean, crouch timing.
- How dark it looks on a real monitor. My renders are software-rendered PNGs.

## Known bugs / rough edges
- The Cable's coils round your ankle are subtle (a dark rubber cable on dark
  trousers). The drag and the taut, trembling line sell the grab more than the
  coils do.
- The pipe texture repeats its bracket and rust spots every 16 px.
- **The bot dies once in zone 4 every run** (the third Lure's bite). It
  ignores the cord-twitch tell a player would see, so this says nothing about
  whether the tell reads.

## Decisions to check
Only open questions. Everything you've answered or that's been fixed is gone.

- **Flooded section: the Thing comes in behind you on the Edge (my call).**
  In zone 3b it starts ahead of you (C3), and the water cuts the map in two,
  so it could never chase you to the Edge. A few seconds after the teaching
  ping it comes through the door behind you (once), so the water really is
  an escape into something worse. When you climb out on the Far Side it has
  gone round, and you hear its taps ahead (your beat 6).
- **The creature only strikes on fresh information:** its last ring must
  have caught you moving. Freeze for a ring and it circles where you are,
  unsure. Without this the lever was impossible: it swam to where it last
  heard you and took you, still or not.
- **Pulling the lever counts as moving** for the rings. That's how "let go
  and freeze when a ring is coming" can matter.
- **Flooded section, death loop (my suggestion for 0.3a):** with only the
  two checkpoints you asked for (Edge, Far Side), a death in the Channel
  sends you back through the whole Pool. The sloppy bot died ~8 times a run,
  27% of them in the Channel. Pick one:
  - (a) a checkpoint in the Pump Room once the lever's pulled;
  - (b) a slower creature in the Channel;
  - (c) leave it, it's meant to be brutal.
- **The Pump Room is joined to the Pool under the water.** The creature
  follows you in through a way you can't see (it swims under the door).

- **Bottom text: full stops.** Your script has lines like "crisps on the
  left. always the left", but the rule says no full stops. I show no dot: W
  pauses 0.3-0.6 s there instead, like someone finishing a thought. (T has no
  full stops in its lines.)
- **"it's started now"** plays about 20 s after "see. it walks past" (the
  global cooldown holds it), not right as it's let loose. It lands better
  once it's had time to start following you.
- **"it's gone" (T)** fires when:
  - the Thing is within ~260 px and hunting or searching;
  - you had it on screen in the last 5 s and now it's off screen or behind a
    door coming after you.
- **The reactive cap is 4** (you said 3-5).
- **The old zone 3-4 glitch is gone** (random letter swaps on every line). It
  would have muddied the W/T tell. Zone 4's blend replaces it.

- **Round 1: hearing no longer counts as "saw you go in"** (unless it's within
  64 px). Without this, no spot could work: it heard your sprint through the
  wall and pulled you out. It still comes to where it heard you. Check it
  doesn't make zone 3 too easy.
- **Round 1: tight doors (2.6 s) instead of normal door timing on the three
  escape doors.** Your spec said fix the space and the timing. At normal
  timing (it's out 0.5-1 s after you get control) a spot 2-3 s away can't
  work: it hears you sprint, then searches right on top of you for 8-12 s on
  4 s of breath. Every other door is still 1-1.5 s.
- **Round 1: the lesson room (Z2-4) is now where zone 2 kills you** (18 of 29
  bot catches). Its tarp is the spot the lesson teaches you, and it's a trap
  afterwards: 32 px from a door it uses all the time. My suggestion for 0.1a:
  - a second spot in Z2-4, round a beam, out of sight of all three doors;
  - or make Z2-4's own doors tight as well.
  Your call; I didn't touch the lesson room.

- **The Thing's "bent forward"** is my take on your "spine pressed against the
  ceiling". The game sees it from the front (like your concept art), so
  leaning forward shows as the head hanging down in front of the chest. Say if
  you meant something else.
- **In 64 px corridors** the ceiling bends its head nearly sideways, so the
  one-eyed head reads less than in open rooms. It's meant to look crammed; say
  if it reads wrong.
- **Zone 3b's real arm (C2) is next to the Thing's room**, and with doors it
  can now follow you into C2. Hiding from the Thing under the arm, or lighting
  the arm with the Thing behind you, is a nasty combo, but the scratching warns
  you. (C2's new tarp sits under the arm; arms don't grab hidden players.) Say
  if it's too mean.
- **Zoom 1 at 640x360** shows the rock above and below each room. Pick one:
  - (a) keep it
  - (b) taller rooms
  - (c) `zoom = Vector2(2, 2)` on the player Camera2D
- **4 s of held breath vs 8-36 px of breathing:** at full tension the Thing's
  walk across your breathing range takes ~3 s, so a clean pass is survivable
  with ~1 s spare. Too tight, or right?
- **The hiding lesson's two cases you didn't specify** (my calls, both safe):
  - you hide but keep breathing: it stops over you and sniffs until you hold
    your breath (6 s max), then goes
  - you never run: it stops short of you with a scream, then leaves
- **The silhouette crossing shares Z2-4 with the lesson.** The lesson resets
  the 25-70 s glimpse gate, so you see the silhouette on a later pass through
  Z2-4, or not at all if you're quick.
- **The Thing coming out of a door onto you** catches you if you're still
  standing in the doorway (the creak is the warning, 0.5 s before). Fair, or
  should it come out a step away?
- **Zone 3 rooms with no spot:** A1, C1 and C4. The far end of A5 is 288 px
  from its tarp, and C2 is 208 px from its. The Thing's own rooms (A3, C3) and
  its side of A2 are all within ~150 px.
- **Zone 3 may now be easy for a careful player:** 0 zone-3 deaths in 12 bot
  runs (see the fixes section). Your playtest decides.
- **Beta savestates are on in every build** until you set `ENABLED := false`
  in `autoload/save_states.gd`. Remember it before a public build.
- **Savestates will skew pacing feedback.** A tester who reloads before every
  scare never feels the dread build. Ask testers to do their first run with no
  F5/F9 and only use savestates for retesting bits.
- **The CCTV screen now closes itself after 10 s** (your "every hold ends
  within 10 s"). Long enough to look? Say if it should be longer.
- **The Cable's gap was always drawn** under its fixing, so a sharp player
  can spot a Cable by the hole next to it. A tell, or should the gap only
  appear when it grabs you?
- **The stalker's difficulty** (bot: caught in 44% of chases, 3.6 deaths a
  run). Knobs, in `wedged_thing.gd`:
  - chase 75 px/s
  - `FOLLOW_CLOSE` 150 px and the 1-1.5 s door delay
  - `DOOR_HEARING` 260 px
  - the lunge: `LUNGE_RANGE` 30, wind-up 0.28 s
  - torch-on sight 420 px
  - the director, 20-40 s

  Zone 2 right after the lesson is the roughest: few spots near doors since
  we cut them.
- **Zone 4 is the climax's, not the stalker's** (it isn't down there until
  the climax; a death re-runs the climax). That's my call against "always
  active": with no hiding spots and a dead-end arrival it was unwinnable.
  Say if you want it loose there anyway, then zone 4 needs spots.
- **The torch on in its line of sight = seen at 420 px.** It makes the torch
  a real risk once it's loose. Say if that's too harsh.
- **The hidden test arena** at the end of the map is test-only (no doors).
  Delete the TEST section in `tools/gen_network.py` if you'd rather not have
  it.
