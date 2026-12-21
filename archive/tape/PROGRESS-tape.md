# THE TAPE: its PROGRESS notes (archived with the tape)

Cut from night-shift/PROGRESS.md when the tape came out of the game. Paths in
here are the ones it had in the game (night-shift/scenes/tape/...); in the
archive they're under archive/tape/.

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
