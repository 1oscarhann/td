class_name TapeSound
extends Node
## THE TAPE's soundtrack: everything the camcorder's mic heard, laid out on
## the footage's own clock (TapeWorld), so it's the same every time and always
## in sync with the picture.
##
## Three buses (AudioDirector):
##  - Tape: the tape itself (the hiss, the track breaking up). Not the mic.
##  - TapeMic: the camcorder's mic (thin, clips on hits, an AGC that pumps):
##    his feet, his breathing, the camera in his hand, the door, the fall,
##    its hands slammed down by the lens, its jaw at the lens.
##  - TapeMicThing: the Thing through that mic: a heavy, wet blow for every
##    cluster of limbs it lands (they come down in fours, a flam, never a
##    click each), the game's own creature recordings (the scrape of its body,
##    its breath, growls, gurgles). Duller and roomier the further it is;
##    through the door, duller still. Close, it's clear and loud.
## His breathing, his feet, the door, the fall, its hands and jaw are real
## recordings (tools/cut_tape_audio.py): his breaths are one man's breaths
## played in the order he breathed them, never two at once.
## Cues are [time, sound, variant, dB, pitch, bus, from, length]: built once
## (his steps from his stride, its limbs from its gait, his breathing from
## what he's doing), then fired as the tape plays. A seek or a stall (dt > 0.25 s)
## skips cues: it never fires a backlog.
## Dead silence from silent_from to silent_to (every voice cut, the whole tape
## bus muted: even the hiss), and at the blue screen. No words, no screams.

enum { TAPE, MIC, THING }
const BUS_NAMES := [&"Tape", &"TapeMic", &"TapeMicThing"]
const VOICES := 34
## Its limbs get voices of their own (the last TAP_VOICES): they must never
## steal his breathing.
const TAP_VOICES := 8
## Landings this close together are one blow (its limbs land in fours, 13 ms
## apart at a run: one heavy flam, not four clicks).
const CLUSTER := 0.07
## Past this, its limbs aren't heard over his own feet.
const LIMB_FAR := 13.0
const JUMP := 0.25

## His look-backs while running (held breath through each), the door.
const LOOK_BACKS := [[23.4, 24.35], [27.02, 27.98], [34.55, 35.5]]
const DOOR := [29.45, 31.2]
## The camera whipped round while he walks.
const PANS := [2.1, 4.6, 6.5, 9.3]

var world = null
var cues: Array = []
## For tests / F3: his run steps, the cue last fired.
var run_steps: PackedFloat32Array = PackedFloat32Array()
var limb_hits := 0
var breaths := 0
var last_cue := ""
var last_cue_t := -1.0
var fired := 0

var _rng := RandomNumberGenerator.new()
var _next := 0
var _last_t := -1.0
var _silent := false
var _voices: Array[AudioStreamPlayer] = []
var _voice_end: Array[float] = []
var _voice_db: Array[float] = []
var _rr := 0
var _rr_tap := VOICES - TAP_VOICES
var _hiss: AudioStreamPlayer
var _room: AudioStreamPlayer
var _scrape: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _thing_d := 99.0
var _cut := 1900.0
var _started := false


## Build the cue list for `w` (a built TapeWorld). No sound yet.
func build(w) -> void:
	world = w
	AudioDirector.ensure_tape_library()
	_rng.seed = 20261205
	cues.clear()
	_feet()
	_thing_feet()
	_breathing()
	_scripted()
	# (nothing in the silence, nothing on the blue)
	cues = cues.filter(_audible)
	cues.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_NAMES[MIC]
		add_child(p)
		_voices.append(p)
		_voice_end.append(INF)
		_voice_db.append(0.0)
	_hiss = _loop("tape_hiss", TAPE)
	_room = _loop("tape_room", MIC)
	_scrape = _loop("scrape", THING)
	_breath = _loop("thing_breath", THING)


func _audible(c: Array) -> bool:
	var t := float(c[0])
	return t < world.blue_at and not (t >= world.silent_from and t < world.silent_to)


func _loop(sound: String, bus: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = AudioDirector.get_variant(sound, 0)
	p.bus = BUS_NAMES[bus]
	p.volume_db = -80.0
	add_child(p)
	return p


func _cue(t: float, sound: String, variant: int, db: float, bus := MIC, pitch := 1.0, from := 0.0, length := 0.0) -> void:
	cues.append([t, sound, variant, db, pitch, bus, from, length])


func _len(sound: String, variant: int) -> float:
	var s := AudioDirector.get_variant(sound, variant)
	return s.get_length() if s != null else 0.3


# ----------------------------------------------------------------- his feet

## A step each time his stride says so: careful, gritty steps walking; hard,
## heavy ones running (the camera jolting in his hand on every one). A scuff
## where he turns, stumbles back, trips.
func _feet() -> void:
	var t := 0.0
	var last: int = world.step_index(0.0)
	var i := 0
	run_steps = PackedFloat32Array()
	while t < TapeWorld.T_TRIP - 0.05:
		t += 1.0 / 120.0
		var si: int = world.step_index(t)
		if si == last:
			continue
		last = si
		var sp: float = world.speed(t)
		if sp < 0.12:
			continue
		if world.run_amount(t) >= 0.5:
			_cue(t, "tape_run_step", i, -18.0 + _rng.randf_range(-1.5, 1.0), MIC, _rng.randf_range(0.92, 1.08))
			run_steps.append(t)
		else:
			_cue(t, "tape_walk_step", i, -20.0 + 8.0 * clampf(sp / 0.7, 0.0, 1.0) + _rng.randf_range(-1.5, 1.0), MIC,
					_rng.randf_range(0.9, 1.08))
		i += 1
	for s in [[18.45, 0, -22.0], [20.2, 1, -16.0], [29.55, 2, -14.0], [31.1, 3, -13.0], [37.86, 0, 0.0]]:
		_cue(s[0], "tape_scuff", s[1], s[2])


# ----------------------------------------------------------------- its feet

## Every time a cluster of its limbs lands (they come down in fours, a few
## hundredths apart: a hand flat on a wall, a spike in the concrete): one
## heavy, wet blow, as loud as the nearest of them is close to the camera.
## At a run that's a gallop, about six a second.
func _thing_feet() -> void:
	var th: TapeThing = world.thing
	var was: Array[bool] = []
	var idx: Array[int] = []
	for k in TapeThing.N_LIMBS:
		var u: float = th.gait(0.0) + float(TapeThing.PHASE[k])
		was.append(u - floorf(u) < 1.0 - TapeThing.DUTY)
		idx.append(floori(u))
	var lands: Array = []          # [t, distance]
	var t := 0.0
	while t < world.silent_from:
		t += 1.0 / 240.0
		var g: float = th.gait(t)
		var cam: Vector3 = world.pose(t).origin
		for k in TapeThing.N_LIMBS:
			var u: float = g + float(TapeThing.PHASE[k])
			var f := u - floorf(u)
			var on := f < 1.0 - TapeThing.DUTY
			var landed := on and (not was[k] or floori(u) != idx[k])
			was[k] = on
			idx[k] = floori(u)
			if not landed or (t >= 38.2 and k < 2):    # (after he's down, its arms are scripted)
				continue
			lands.append([t, cam.distance_to(th.plant(k, floori(u))[0])])
	limb_hits = 0
	var i := 0
	while i < lands.size():
		var t0: float = lands[i][0]
		var d: float = lands[i][1]
		var n := 1
		i += 1
		while i < lands.size() and float(lands[i][0]) - t0 < CLUSTER:
			d = minf(d, float(lands[i][1]))
			n += 1
			i += 1
		if d > LIMB_FAR:
			continue
		var db := -3.0 + linear_to_db(1.0 / maxf(d, 0.7)) + 1.5 * log(float(n)) / log(2.0)
		_cue(t0, "tape_limb", limb_hits, minf(db - 3.0, -10.0) + _rng.randf_range(-1.5, 1.0), THING, _rng.randf_range(0.88, 1.06))
		limb_hits += 1


# ----------------------------------------------------------------- his breathing

## Right behind the mic (the camera's at his chest). Walking: nervous, in
## through the nose, out shaky; a whip of the camera catches it. The taps:
## a catch, then held, shaking out of him only once; backing away it's HELD
## (a little air leaking out, a catch at each twitch). It moves: a gasp, then
## fast and ragged; running, a breath on nearly every stride, catching, held
## through each look back and let out hard after it. The door. The trip: a
## gasp, the wind knocked out of him, thin pulls at the air. Dragged: a gasp
## at every yank, further away each time. Then less, then none.
func _breathing() -> void:
	breaths = 0
	# a: nervous walking, in through the nose and out, a little fast
	var t := 0.35
	var j := 0
	var out := false
	while t < 11.7:
		var pan := -1.0
		for p: float in PANS:
			if t > p - 0.3 and t < p + 0.55:
				pan = p
		if pan > 0.0:
			_cue(pan - 0.04, "tape_catch", int(pan) % 3, -22.0)
			t = pan + 0.8
			out = false
			continue
		var snd := "tape_nerv_out" if out else "tape_nerv_in"
		var pitch := _rng.randf_range(1.06, 1.14)
		var dur := _len(snd, j) / pitch
		_cue(t, snd, j, -11.0 + _rng.randf_range(-1.5, 1.0), MIC, pitch)
		breaths += 1
		t += dur * 0.95 + (_rng.randf_range(0.05, 0.3) if out else 0.02)
		if out:
			j += 1
		out = not out
	# b: the taps ahead. Caught, held, let out once; then held backing away.
	_cue(12.1, "tape_catch", 0, -17.0)
	_cue(12.85, "tape_leak", 0, -20.0)
	_cue(13.3, "tape_catch", 1, -19.0)                     # (its first twitch)
	_cue(13.85, "tape_release", 0, -18.0)
	_cue(14.4, "tape_nerv_in", 7, -21.0, MIC, 1.1, 0.0, 0.6)
	_cue(14.95, "tape_catch", 2, -20.0)                    # (the second: held from here)
	_cue(15.85, "tape_leak", 1, -21.0)
	_cue(16.8, "tape_leak", 2, -17.0)                      # (the third)
	_cue(17.45, "tape_leak", 0, -21.0)
	# c: it moves: a gasp, and he's panting
	_cue(18.07, "tape_gasp", 0, -8.0)
	var k := 0
	k = _pant(18.45, 20.1, k, -15.0)
	# d: running. Panting the whole way (his own breaths, one after another,
	# a little faster than he breathed them): held through each look back,
	# gasped in before it and let out hard after it; the door; on to the trip.
	var spans := [[20.1, 23.34]]
	for w in [[24.35, 27.02], [27.98, DOOR[0]], [DOOR[1], 34.55], [35.5, 37.85]]:
		spans.append(w)
	for w in spans:
		k = _pant(float(w[0]) + 0.05, float(w[1]), k, -13.0)
	for lb in LOOK_BACKS:
		_cue(float(lb[0]) - 0.08, "tape_gasp", 1 + int(lb[0]) % 2, -11.0)
		_cue(float(lb[1]) + 0.02, "tape_pant_out", (int(lb[0]) * 3) % 17, -9.0, MIC, 1.05)
	# the door: shoving it shut, panting against it; it hits it: a gasp, held;
	# it bursts: a catch; he runs
	_cue(29.5, "tape_pant_in", 4, -14.0, MIC, 1.15, 0.0, 0.32)
	_cue(29.84, "tape_strain", 0, -9.0)
	_cue(30.12, "tape_pant_in", 9, -14.0, MIC, 1.15, 0.0, 0.18)
	_cue(30.3, "tape_gasp", 2, -7.0)
	_cue(30.89, "tape_catch", 0, -10.0)
	_cue(31.1, "tape_pant_out", 6, -9.0, MIC, 1.1)
	# e: he trips; the floor knocks the air out of him
	_cue(37.9, "tape_gasp", 0, -6.0, MIC, 1.05)
	_cue(38.85, "tape_winded", 0, -11.0)
	_cue(39.45, "tape_winded", 1, -12.0)
	_cue(39.9, "tape_catch", 1, -14.0)
	# dragged: a gasp at each yank, further off each time; then fainter,
	# faster, and then nothing
	_cue(40.02, "tape_gasp", 1, -9.0)
	_cue(40.3, "tape_pant_out", 11, -14.0, MIC, 1.1, 0.0, 0.2)
	_cue(40.47, "tape_winded", 2, -13.0)
	_cue(40.97, "tape_gasp", 2, -15.0, MIC, 1.05)
	_cue(41.35, "tape_pant_out", 13, -18.0, MIC, 1.1, 0.0, 0.25)
	t = 41.6
	var n := 0
	while t < 42.15:
		var snd := "tape_pant_in" if n % 2 == 0 else "tape_pant_out"
		_cue(t, snd, 14 + n, -21.0 - n * 1.5, MIC, 1.18, 0.0, 0.24)
		t += 0.21
		n += 1
	_cue(42.2, "tape_catch", 0, -27.0)


## His panting from `t0` to `t1`: his real breaths in the order he breathed
## them (out, in, out...) from breath `k`, a little faster than he breathed
## them, each cut where the next one starts. Returns where it got to.
func _pant(t0: float, t1: float, k: int, db: float) -> int:
	var t := t0
	while t < t1 - 0.12:
		var out := k % 2 == 0
		var snd := "tape_pant_out" if out else "tape_pant_in"
		var v := (k / 2) % 17
		var pitch := _rng.randf_range(1.1, 1.17)
		var dur := _len(snd, v) / pitch
		var step := dur * _rng.randf_range(0.84, 0.92)
		var end := minf(t + step + 0.07, t1 + 0.1)
		_cue(t, snd, v, db + _rng.randf_range(-1.2, 1.2), MIC, pitch, 0.0, end - t)
		breaths += 1
		t += step
		k += 1
	return k


## True while he's holding his breath (F3, tests): backing away from it, and
## through each look back.
func breath_held(t: float) -> bool:
	if t >= 14.95 and t < 18.07:
		return true
	for lb in LOOK_BACKS:
		if t >= float(lb[0]) and t < float(lb[1]):
			return true
	return false


func breath_state(t: float) -> String:
	if t >= 42.3:
		return "gone"
	if breath_held(t):
		return "HELD"
	if t >= 38.6:
		return "winded" if t < 40.0 else "dragged"
	if t >= 37.9:
		return "trip"
	if t >= DOOR[0] and t < DOOR[1]:
		return "the door"
	if t >= 18.07:
		return "panting"
	if t >= 12.1:
		return "caught"
	return "nervous"


# ----------------------------------------------------------------- the rest

## The hits, the door, the fall, and the Thing's voice (the game's growls and
## gurgles: pieces of them, cut to the moment). The hits are driven well past
## what the mic's preamp takes: they square off. Nothing else does.
func _scripted() -> void:
	# the tape starting: the track breaking up
	_cue(0.0, "tape_glitch", 0, -16.0, TAPE)
	# the camera whipped round, walking; looking back, running; on the floor
	for p: float in PANS:
		_cue(p - 0.02, "tape_handle", int(p) % 5, -16.0)
	for lb in LOOK_BACKS:
		_cue(float(lb[0]) - 0.04, "tape_handle", 1 + int(lb[0]) % 4, -12.0)
		_cue(float(lb[1]) - 0.06, "tape_handle", int(lb[0]) % 5, -13.0)
	# b: taps from the dark ahead; it twitches (a limb flinching, wet)
	_cue(TapeWorld.T_TAPS, "rattle", 0, -10.0, THING, 1.0, 0.0, 2.6)
	_cue(14.2, "rattle", 2, -17.0, THING, 0.95, 0.4, 1.4)
	for k in TapeThing.TWITCH.size():
		var tw: float = TapeThing.TWITCH[k]
		_cue(tw, "wet_click", k, -20.0, THING, 0.8)
		_cue(tw + 0.03, "tape_limb", k + 3, -16.0, THING, 0.8)
	_cue(15.6, "gurgle", 2, -24.0, THING, 0.95, 0.3, 2.2)
	# c: it moves
	_cue(TapeWorld.T_LURCH, "rattle", 1, -10.0, THING, 1.05, 0.2, 1.2)
	_cue(TapeWorld.T_LURCH + 0.05, "growl", 1, -6.0, THING, 1.0, 0.0, 2.4)
	# d: the chase
	_cue(22.7, "growl", 2, -6.0, THING, 1.0, 4.5, 1.7)
	_cue(25.9, "gurgle", 0, -10.0, THING, 1.0, 0.6, 1.5)
	_cue(28.3, "growl", 0, -5.0, THING, 1.0, 2.4, 1.4)
	# the door: shoved, slammed; it hits it from the far side; it growls
	# through it; it bursts in
	_cue(29.66, "tape_handle", 4, -10.0)
	_cue(TapeWorld.T_SLAM, "tape_slam", 0, 12.0)
	_cue(TapeWorld.T_SLAM + 0.01, "tape_glitch", 1, -22.0, TAPE)
	_cue(29.95, "growl", 1, -9.0, THING, 0.92, 2.7, 1.0)
	_cue(TapeWorld.T_THUD, "tape_door_thud", 0, 12.0)
	_cue(30.6, "gurgle", 1, -12.0, THING, 0.9, 0.2, 0.4)
	_cue(TapeWorld.T_BURST, "tape_door_burst", 0, 13.0)
	_cue(TapeWorld.T_BURST + 0.02, "tape_glitch", 0, -22.0, TAPE, 1.2, 0.1, 0.25)
	_cue(30.9, "tape_handle", 0, -10.0)
	_cue(30.95, "growl", 2, -2.0, THING, 1.0, 5.6, 1.3)
	_cue(33.4, "gurgle", 2, -8.0, THING, 1.0, 0.35, 1.3)
	_cue(36.2, "growl", 0, -4.0, THING, 1.0, 7.2, 1.6)
	# e: the trip, the torch, him, the camera (the loudest thing on the tape)
	_cue(TapeWorld.T_TORCH_LAND, "torch_clatter", 0, 0.0)
	_cue(TapeWorld.T_TORCH_LAND + 0.12, "torch_roll", 0, -18.0)
	_cue(38.47, "tape_body_fall", 0, 11.0)
	_cue(TapeWorld.T_LAND, "tape_cam_hit", 0, 16.0)
	_cue(TapeWorld.T_LAND + 0.01, "tape_glitch", 1, -12.0, TAPE)
	_cue(38.8, "tape_handle", 3, -16.0)
	_cue(38.7, "gurgle", 1, -5.0, THING, 1.0, 0.25, 1.6)
	_cue(39.6, "growl", 0, -5.0, THING, 1.0, 10.0, 1.4)
	# dragged: three yanks, his nails on the concrete by the lens
	var yanks := [TapeWorld.T_DRAG, 40.45, 40.95]
	for k in 3:
		_cue(yanks[k], "tape_drag", k, 0.0 - 2.5 * k)
		_cue(yanks[k] + 0.03, "tape_nails", k, -6.0 - 2.5 * k)
	# its limbs past the lens; its hands slammed down by it; it settles over
	# the camera, growling, and the sound dies mid-growl
	_cue(41.4, "gurgle", 0, -8.0, THING, 1.0, 0.6, 1.5)
	_cue(TapeWorld.T_SLAP_A, "tape_slap", 0, 12.0)
	_cue(42.0, "scrape_soft", 0, -8.0, THING, 1.0, 5.0, 1.0)
	_cue(TapeWorld.T_SLAP_B, "tape_slap", 1, 13.0)
	_cue(42.35, "growl", 1, -2.0, THING, 0.9, 0.0, 1.0)
	# f: (silence) then its head in the lens: its breath right on the mic,
	# something wet, its jaw coming down and down; a gurgle into the lens,
	# cut by the blue
	_cue(world.silent_to, "thing_breath_fast", 0, 0.0, THING, 1.0, 2.75, 1.5)
	_cue(world.silent_to + 0.02, "wet_click", 0, -8.0, THING, 0.7)
	_cue(44.72, "tape_jaw", 0, 2.0)
	_cue(45.55, "gurgle", 1, 2.0, THING, 0.95, 0.15, 0.5)


# ----------------------------------------------------------------- play

## Start the loops (the tape player calls this when it plays for real).
func start() -> void:
	_started = true
	for p in [_hiss, _room, _scrape, _breath]:
		p.play()


## Call every frame with the tape time, after the world is posed for it.
func update(t: float) -> void:
	if not _started:
		return
	if _last_t < 0.0 or t < _last_t or t - _last_t > JUMP:
		_stop_voices()
		_next = cues.bsearch_custom(t, func(c, x): return float(c[0]) < float(x)) if not cues.is_empty() else 0
		while _next < cues.size() and float(cues[_next][0]) <= t:
			_next += 1
	_last_t = t
	var silent: bool = world.blue(t) > 0.5 or (t >= world.silent_from and t < world.silent_to)
	if silent != _silent:
		_silent = silent
		AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS_NAMES[TAPE]), silent)
		if silent:
			_stop_voices()
	while _next < cues.size() and float(cues[_next][0]) <= t:
		if not silent:
			_fire(cues[_next], t)
		_next += 1
	_update_voices(t)
	_update_loops(t)


func _fire(c: Array, t: float) -> void:
	var stream := AudioDirector.get_variant(str(c[1]), int(c[2]))
	if stream == null:
		return
	# (a free voice in its pool, else the next one round)
	var tap := str(c[1]) == "tape_limb"
	var lo := VOICES - TAP_VOICES if tap else 0
	var n := TAP_VOICES if tap else VOICES - TAP_VOICES
	var rr := _rr_tap if tap else _rr
	var v := -1
	for k in n:
		var j := lo + (rr - lo + k) % n
		if not _voices[j].playing:
			v = j
			break
	if v < 0:
		v = rr
	if tap:
		_rr_tap = lo + (v - lo + 1) % n
	else:
		_rr = (v + 1) % n
	var p := _voices[v]
	p.stop()
	p.stream = stream
	p.bus = BUS_NAMES[int(c[5])]
	p.pitch_scale = float(c[4])
	p.volume_db = float(c[3])
	_voice_db[v] = float(c[3])
	var length := float(c[7])
	_voice_end[v] = float(c[0]) + length if length > 0.0 else INF
	var late := clampf(t - float(c[0]), 0.0, 0.1)
	p.play(float(c[6]) + late * float(c[4]))
	fired += 1
	last_cue = str(c[1])
	last_cue_t = float(c[0])


func _update_voices(t: float) -> void:
	for v in VOICES:
		var p := _voices[v]
		if not p.playing or _voice_end[v] == INF:
			continue
		var left := _voice_end[v] - t
		if left <= 0.0:
			p.stop()
			_voice_end[v] = INF
		elif left < 0.12:
			p.volume_db = _voice_db[v] + linear_to_db(maxf(left / 0.12, 0.001))


func _stop_voices() -> void:
	for v in _voices.size():
		_voices[v].stop()
		_voice_end[v] = INF


## The hiss (louder as the tape breaks up), the room, the scrape of its body
## (as fast and as close as it is), its breath (as close as its head is), and
## how muffled it all is.
func _update_loops(t: float) -> void:
	var trk: float = world.tracking(t)
	_hiss.volume_db = -28.0 + float(world.glitch(t)) * 12.0 + trk * 5.0
	_room.volume_db = -38.0
	var th: TapeThing = world.thing
	var cam: Vector3 = world.cam.global_position
	var chest: Vector3 = world.path_pos(th.chest_s(t)) + Vector3.UP * 1.75
	var dc := cam.distance_to(chest)
	var mv := clampf(th.speed(t) / 2.5, 0.0, 1.0)
	# (capped: right over the lens it would bury its own hands slamming down)
	_scrape.volume_db = clampf(-4.0 + linear_to_db(maxf(mv, 0.001)) + linear_to_db(1.0 / maxf(dc, 0.8)), -80.0, -11.0)
	_thing_d = cam.distance_to(th.eye_pos)
	var bd := -15.0 + linear_to_db(1.0 / maxf(_thing_d, 0.35))
	if t >= world.silent_to:
		bd = -80.0          # (the head: its breath is the one-shot, right on the mic)
	_breath.volume_db = bd
	# duller, roomier, the further away it is (close: clear, right there);
	# through the door, duller still
	var far := clampf((minf(dc, _thing_d) - 0.5) / 8.0, 0.0, 1.0)
	_cut = lerpf(5200.0, 800.0, sqrt(far))
	if t >= TapeWorld.T_SLAM and t < TapeWorld.T_BURST:
		_cut = 520.0
	AudioDirector.set_tape_thing_muffle(_cut, 0.06 + 0.24 * far)
	# the track wavers when the tape tracks badly
	var tape := AudioServer.get_bus_index(BUS_NAMES[TAPE])
	AudioServer.set_bus_volume_db(tape, -float(world.dropout(t)) * 6.0 * (0.6 + 0.4 * sin(t * 47.0)))


## Stop everything and put the buses back the way they were.
func stop_all() -> void:
	_started = false
	_stop_voices()
	for p in [_hiss, _room, _scrape, _breath]:
		if p != null:
			p.stop()
	var tape := AudioServer.get_bus_index(BUS_NAMES[TAPE])
	if tape != -1:
		AudioServer.set_bus_mute(tape, false)
		AudioServer.set_bus_volume_db(tape, 0.0)
	AudioDirector.set_tape_thing_muffle(1900.0, 0.14)


func playing_voices() -> int:
	var n := 0
	for p in _voices:
		if p.playing:
			n += 1
	return n


## F3: what's sounding.
func debug(t: float) -> String:
	return "audio %s  voices %d/%d  cues %d/%d  breath %s (%d real)  limbs %d  last %s@%.1f  thing %.1f m lp %d Hz" % [
			"SILENT" if _silent else ("on" if _started else "off"), playing_voices(), VOICES, _next, cues.size(),
			breath_state(t), breaths, limb_hits, last_cue.trim_prefix("tape_"), last_cue_t, _thing_d, int(_cut)]
