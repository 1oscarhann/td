extends Node
## AudioDirector (autoload).
##
## Sound library + helpers for positional audio.
##
## A sound NAME maps to a list of variants. Real recordings live in res://audio/
## (see FILES); every play picks one variant at random, never the same one twice
## in a row. Names with no files fall back to a sound synthesised at startup.
##
## Buses (the volume settings are the three categories: Effects, Ambience,
## Creature; each feeds Master):
##  - "World" / "WorldAmbience" / "WorldCreature": positional world sounds by
##    category (world_bus_for). Reverb size changes per zone.
##  - "Distant": far-away creature calls. Lowpass ~700 Hz + a big wet reverb, so
##    they sound like they're coming through a lot of tunnel.
##  - The sub-bass drone plays on Ambience. Its level follows `tension`
##    (0..1, set by the level) and it can be cut to silence before big moments.

const RATE := 22050
## The three volume categories (Settings: effects / ambience / creature). Every
## other bus feeds one of them, and they feed Master.
const EFFECTS_BUS := &"Effects"
const AMBIENCE_BUS := &"Ambience"
const CREATURE_BUS := &"Creature"
## Positional world sounds, with the zone's reverb: one per category.
const WORLD_BUS := &"World"                       # -> Effects (steps, doors, props)
const AMB_WORLD_BUS := &"WorldAmbience"           # -> Ambience (drips, hums)
const CREATURE_WORLD_BUS := &"WorldCreature"      # -> Creature
const DISTANT_BUS := &"Distant"                   # -> Creature (far-away calls)
## Through a wall: the Thing's footsteps in another room (low-passed, dull).
const MUFFLED_BUS := &"Muffled"                   # -> Creature
## The ambience bed under the water (the flooded section).
const MUFFLED_AMB_BUS := &"MuffledAmbience"       # -> Ambience
## THE TAPE: its audio track (the hiss; drops out with the picture) -> Effects;
## the camcorder's own mic (band-limited, an AGC that pumps, a preamp that clips
## on loud hits) -> Tape; the Thing through that mic, muffled -> TapeMic.
## set_world_silent() leaves these alone.
const TAPE_BUS := &"Tape"
const TAPE_MIC_BUS := &"TapeMic"
const TAPE_THING_BUS := &"TapeMicThing"
## Which category each sound plays in (anything not listed: effects).
const CREATURE_SOUNDS := ["wet_click", "scrape", "thing_breath", "scrape_soft", "notice", "gurgle", "moan_distant",
		"wail_distant", "growl", "call", "scream", "rattle", "crackle", "buzz", "ping", "pull_under",
		"tap", "crack", "knock"]
const AMBIENCE_SOUNDS := ["hum", "drip", "fridge_hum", "drone", "heartbeat", "breath_in", "breath_out", "gurgle", "creak",
		"menu_drone", "menu_drone_after", "drone_low", "drone_high", "credits_piano"]

const ENGINE := "res://audio/engine/"
const CREATURE := "res://audio/creature/"
## ObsydianX, Horror SFX Volume 1 (CC BY 4.0): tools/import_obsydianx.py.
const OBX := "res://audio/obsydianx/"
## name -> recordings. Missing files are skipped (synth fallback if none load).
const FILES := {
	"hum": [ENGINE + "hum.ogg"],
	"drip": [ENGINE + "drip_1.ogg", ENGINE + "drip_2.ogg", ENGINE + "drip_3.ogg", ENGINE + "drip_4.ogg",
			ENGINE + "drip_5.ogg", ENGINE + "drip_6.ogg", ENGINE + "drip_7.ogg", ENGINE + "drip_8.ogg"],
	"tap": [ENGINE + "tap_1.ogg", ENGINE + "tap_2.ogg", ENGINE + "tap_3.ogg",
			ENGINE + "tap_4.ogg", ENGINE + "tap_5.ogg", ENGINE + "tap_6.ogg"],
	"caught": [ENGINE + "caught.ogg"],
	"scrape": [CREATURE + "creature_drag.ogg"],                # Wedged Thing body loop
	"thing_breath": [CREATURE + "creature_breath_loop.ogg"],  # Wedged Thing, close + unlit
	"scrape_soft": [CREATURE + "creature_scrape_soft.ogg"],   # Ceiling Arm in the duct
	"notice": [CREATURE + "wail_notice_sting.ogg"],
	"gurgle": [CREATURE + "creature_gurgle_1.ogg", CREATURE + "creature_gurgle_2.ogg",
			CREATURE + "creature_gurgle_3.ogg"],
	"moan_distant": [CREATURE + "creature_moan_distant.ogg"],
	"wail_distant": [CREATURE + "wail_distant.ogg"],
	"growl": [CREATURE + "creature_growl_1.ogg", CREATURE + "creature_growl_2.ogg",
			CREATURE + "creature_growl_3.ogg"],
	"call": [CREATURE + "creature_call.ogg"],
	# The Thing's scream when it sees you: the same call, up close and clear.
	"scream": [CREATURE + "creature_call.ogg"],
	# False alarm: something tapping and scrabbling inside a vent.
	"rattle": [CREATURE + "creature_taps_1.ogg", CREATURE + "creature_taps_2.ogg",
			CREATURE + "creature_taps_3.ogg"],
	# The ending: his breath, choked.
	"wheeze": [CREATURE + "creature_wheeze.ogg"],
	# (THE TAPE: its breath right on the lens, faster)
	"thing_breath_fast": [CREATURE + "creature_breath_fast.ogg"],
	# ObsydianX. The title's drone (menu_drone(); broken after the ending).
	"menu_drone": [OBX + "menu_drone.ogg"],
	"menu_drone_after": [OBX + "menu_drone_after.ogg"],
	# Under the tension in the game, over the synth sub drone: the low one
	# comes in as soon as there's any tension, the high one when it's after you.
	"drone_low": [OBX + "drone_low.ogg"],
	"drone_high": [OBX + "drone_high.ogg"],
	# A new shift / continue: the hit as it goes black.
	"menu_start": [OBX + "menu_start_0.ogg"],
	# The Thing sees you: a hit under its own sting (sting()).
	"sting": [OBX + "sting_0.ogg", OBX + "sting_1.ogg", OBX + "sting_2.ogg", OBX + "sting_3.ogg"],
	# Caught: a deep drum under the death sting.
	"caught_hit": [OBX + "caught_hit_0.ogg"],
	# The credits after the ending: one long ring-mod piano note.
	"credits_piano": [OBX + "credits_piano_0.ogg"],
}
## THE TAPE's own sounds: recordings cut by tools/cut_tape_audio.py (his
## breathing, feet, the door, the fall, the Thing's limbs and hands) and a few
## synths from tools/gen_tape_audio.py (the tape breaking up, nails, scuffs,
## room tone). name -> how many variants (audio/tape/<name>_<i>.ogg, or
## <name>.ogg for one). They play as "tape_<name>". Loaded the first time the
## tape plays, not at boot. pant_out_i / pant_in_i are his real breaths, in
## the order he breathed them (out, in, out, in...); same for nerv_*.
const TAPE_DIR := "res://audio/tape/"
const TAPE_FILES := {
	"pant_out": 17, "pant_in": 17, "nerv_out": 10, "nerv_in": 10, "gasp": 3, "catch": 3, "leak": 3, "release": 2,
	"winded": 3, "strain": 1, "run_step": 10, "walk_step": 10, "scuff": 4, "handle": 5, "glitch": 2, "drag": 3,
	"nails": 3, "slap": 2, "limb": 8, "cam_hit": 1, "slam": 1, "door_thud": 1, "door_burst": 1, "body_fall": 1,
	"jaw": 1, "room": 1,
}
## Recordings that loop (also flagged loop=true in their .import files).
const LOOPS := ["hum", "scrape", "thing_breath", "scrape_soft", "menu_drone", "menu_drone_after", "drone_low", "drone_high"]
## Always routed through the Distant bus.
const DISTANT := ["moan_distant", "wail_distant", "growl", "call"]

## Drone level at tension 0 and 1 (dB). Silence is -80.
const DRONE_MIN_DB := -42.0
const DRONE_MAX_DB := -10.0
## The recorded drones over it (ObsydianX). drone_low: from LOW_FROM tension,
## LOW_MIN_DB..LOW_MAX_DB at 1. drone_high: only past HIGH_FROM (a chase).
const LOW_FROM := 0.08
const LOW_MIN_DB := -32.0
const LOW_MAX_DB := -13.0
const HIGH_FROM := 0.55
const HIGH_MIN_DB := -30.0
const HIGH_MAX_DB := -12.0
## The title's drone level (menu_drone()).
const MENU_DRONE_DB := -11.0
## Two stings (sting()) at least this far apart.
const STING_GAP := 20.0

## 0..1. The level sets it every frame (Phase 3 drives it properly).
var tension := 0.0

var _streams: Dictionary = {}     # name -> Array[AudioStream]
var _last: Dictionary = {}        # name -> index played last (no immediate repeats)
var _rng := RandomNumberGenerator.new()
var _drone: AudioStreamPlayer
var _drone_hush := 0.0            # seconds the drone stays silent
var _drone_low: AudioStreamPlayer
var _drone_high: AudioStreamPlayer
var _sting_cd := 0.0
var stings := 0                   # (F4: how many this session)
var _tape_loaded := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 1337
	_setup_buses()
	_setup_tape_buses()
	_build_library()
	_load_files()
	_drone = AudioStreamPlayer.new()
	_drone.stream = get_stream("drone")
	_drone.volume_db = -80.0
	_drone.bus = AMBIENCE_BUS
	add_child(_drone)
	_drone.play()
	_drone_low = _drone_player("drone_low")
	_drone_high = _drone_player("drone_high")
	# Anything that plays straight to Master (UI, the voice's typing, props'
	# own players) counts as an effect, so the effects slider covers it.
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if (n is AudioStreamPlayer or n is AudioStreamPlayer2D) and n.bus == &"Master":
		n.bus = EFFECTS_BUS


## The bus a positional sound plays on: its category's world bus.
func world_bus_for(sound: String) -> StringName:
	if sound in CREATURE_SOUNDS:
		return CREATURE_WORLD_BUS
	if sound in AMBIENCE_SOUNDS:
		return AMB_WORLD_BUS
	return WORLD_BUS


## Zone 4: the world's sounds muffled (a low-pass on the world buses).
func set_zone4_muffle(on: bool) -> void:
	for bus: StringName in [WORLD_BUS, AMB_WORLD_BUS, CREATURE_WORLD_BUS]:
		var idx := AudioServer.get_bus_index(bus)
		if idx != -1 and AudioServer.get_bus_effect_count(idx) > 1 and AudioServer.is_bus_effect_enabled(idx, 1) != on:
			AudioServer.set_bus_effect_enabled(idx, 1, on)


func zone4_muffled() -> bool:
	var idx := AudioServer.get_bus_index(WORLD_BUS)
	return idx != -1 and AudioServer.get_bus_effect_count(idx) > 1 and AudioServer.is_bus_effect_enabled(idx, 1)


## Zone 4: the ambience goes a little dull (a low-pass on the whole category).
func set_ambience_lowpass(on: bool) -> void:
	var idx := AudioServer.get_bus_index(AMBIENCE_BUS)
	if idx != -1 and AudioServer.get_bus_effect_count(idx) > 0:
		AudioServer.set_bus_effect_enabled(idx, 0, on)


func ambience_lowpass_on() -> bool:
	var idx := AudioServer.get_bus_index(AMBIENCE_BUS)
	return idx != -1 and AudioServer.get_bus_effect_count(idx) > 0 and AudioServer.is_bus_effect_enabled(idx, 0)


func _process(delta: float) -> void:
	_drone_hush = maxf(0.0, _drone_hush - delta)
	_sting_cd = maxf(0.0, _sting_cd - delta)
	var target := -80.0
	var t := clampf(tension, 0.0, 1.0)
	var low := -80.0
	var high := -80.0
	if _drone_hush <= 0.0 and tension > 0.01:
		target = lerpf(DRONE_MIN_DB, DRONE_MAX_DB, t)
		if t > LOW_FROM:
			low = lerpf(LOW_MIN_DB, LOW_MAX_DB, smoothstep(LOW_FROM, 1.0, t))
		if t > HIGH_FROM:
			high = lerpf(HIGH_MIN_DB, HIGH_MAX_DB, smoothstep(HIGH_FROM, 1.0, t))
	# Cuts out fast, swells back slowly.
	var rate := 60.0 if target < _drone.volume_db else 6.0
	_drone.volume_db = move_toward(_drone.volume_db, target, rate * delta)
	_fade_drone(_drone_low, low, delta)
	_fade_drone(_drone_high, high, delta)


## A looping recorded drone, silent and paused until it's wanted.
func _drone_player(sound: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = sound.capitalize().replace(" ", "")
	p.stream = get_stream(sound)
	p.volume_db = -80.0
	p.bus = AMBIENCE_BUS
	add_child(p)
	return p


## Like the synth drone: cuts out fast, swells back slowly. Stopped while
## silent (no point decoding a minute of Vorbis at -80 dB); from silence it
## starts SWELL_FROM dB under its level (below that you can't hear it anyway)
## and swells the rest, ~5 s.
const SWELL_FROM := 24.0
func _fade_drone(p: AudioStreamPlayer, target: float, delta: float) -> void:
	if p == null or p.stream == null:
		return
	if not p.playing and target > -80.0:
		p.volume_db = maxf(p.volume_db, target - SWELL_FROM)
	var rate := 60.0 if target < p.volume_db else 5.0
	p.volume_db = move_toward(p.volume_db, target, rate * delta)
	var on := p.volume_db > -79.0 or target > -80.0
	if on and not p.playing:
		p.play(randf() * 30.0)                  # (somewhere in the loop: never the same start)
	elif not on and p.playing:
		p.stop()


## The recorded drones' levels, for F4: [low dB, high dB, sting cooldown].
func drone_levels() -> Array:
	return [_drone_low.volume_db if _drone_low != null and _drone_low.playing else -80.0,
			_drone_high.volume_db if _drone_high != null and _drone_high.playing else -80.0, _sting_cd]


## The Thing has seen you: a deep hit under its own sting, at most once every
## STING_GAP s (it can see you a lot in a chase; the hit's for the moment).
func sting(volume_db := -6.0) -> AudioStreamPlayer:
	if _sting_cd > 0.0 or is_silenced():
		return null
	_sting_cd = STING_GAP
	stings += 1
	return play_ui("sting", volume_db)


## The title's drone: a player under `parent`, silent (fade it in), looping.
## After the ending it's the broken one.
func menu_drone(parent: Node) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = "MenuDrone"
	p.stream = get_stream("menu_drone_after" if Settings.finished else "menu_drone")
	if p.stream == null:
		return null
	p.bus = AMBIENCE_BUS
	p.volume_db = -60.0
	parent.add_child(p)
	p.play()
	return p


# --------------------------------------------------------------------------- API

## One variant of `sound`, chosen at random (never the same one twice running).
func get_stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		push_warning("AudioDirector: unknown sound '%s'" % sound)
		return null
	var list: Array = _streams[sound]
	if list.size() == 1:
		return list[0]
	var i := _rng.randi() % list.size()
	if i == int(_last.get(sound, -1)):
		i = (i + 1 + _rng.randi() % (list.size() - 1)) % list.size()
	_last[sound] = i
	return list[i]


## Variant `i` of `sound` (wrapping): for scripted sound that has to be the
## same every time (the tape).
func get_variant(sound: String, i: int) -> AudioStream:
	if not _streams.has(sound):
		push_warning("AudioDirector: unknown sound '%s'" % sound)
		return null
	var list: Array = _streams[sound]
	return list[posmod(i, list.size())]


func variant_count(sound: String) -> int:
	return (_streams[sound] as Array).size() if _streams.has(sound) else 0


## THE TAPE's own sounds (TAPE_FILES), loaded on first use. Safe to call
## every time the tape starts.
func ensure_tape_library() -> void:
	if _tape_loaded:
		return
	_tape_loaded = true
	for sound: String in TAPE_FILES:
		var n: int = TAPE_FILES[sound]
		var list: Array = []
		for i in n:
			var path := TAPE_DIR + (sound if n == 1 else "%s_%d" % [sound, i]) + ".ogg"
			if ResourceLoader.exists(path):
				var st := load(path) as AudioStream
				if st != null:
					list.append(st)
		if list.is_empty():
			push_warning("AudioDirector: no tape sound '%s'" % sound)
			continue
		_streams["tape_" + sound] = list
	if _streams.has("tape_room"):
		(_streams["tape_room"][0] as AudioStream).set("loop", true)


## THE TAPE: how muffled the Thing is through the camcorder's mic (its
## lowpass, Hz) and how much room there is on it (reverb wet 0..1). Further
## away, or through a door: duller, more room.
func set_tape_thing_muffle(cutoff_hz: float, wet: float) -> void:
	var idx := AudioServer.get_bus_index(TAPE_THING_BUS)
	if idx == -1:
		return
	var lpf := AudioServer.get_bus_effect(idx, 0) as AudioEffectLowPassFilter
	if lpf != null:
		lpf.cutoff_hz = cutoff_hz
	var rev := AudioServer.get_bus_effect(idx, 1) as AudioEffectReverb
	if rev != null:
		rev.wet = wet


func tape_thing_muffle() -> Vector2:
	var idx := AudioServer.get_bus_index(TAPE_THING_BUS)
	if idx == -1:
		return Vector2.ZERO
	return Vector2((AudioServer.get_bus_effect(idx, 0) as AudioEffectLowPassFilter).cutoff_hz,
			(AudioServer.get_bus_effect(idx, 1) as AudioEffectReverb).wet)


## The drone drops to silence for `seconds` (right before a big moment), then
## swells back on its own.
func hush_drone(seconds: float) -> void:
	_drone_hush = maxf(_drone_hush, seconds)


## The ending's last second: nothing at all (every bus). The next scene
## turns it back on (credits, title, main all call silence_all(false)).
func silence_all(on: bool) -> void:
	AudioServer.set_bus_mute(0, on)
	if on:
		_drone_hush = 9999.0
		_drone.volume_db = -80.0
		_cut_drones()
	else:
		_drone_hush = 0.0


func _cut_drones() -> void:
	for p: AudioStreamPlayer in [_drone_low, _drone_high]:
		if p != null:
			p.volume_db = -80.0
			p.stop()


func is_silenced() -> bool:
	return AudioServer.is_bus_mute(0)


## Death: every world sound stops dead (creatures, ambience, far-away calls,
## the drone). UI sounds (the caught sting, the bottom text) still play.
func set_world_silent(on: bool) -> void:
	for bus: StringName in [WORLD_BUS, AMB_WORLD_BUS, CREATURE_WORLD_BUS, DISTANT_BUS, MUFFLED_BUS, MUFFLED_AMB_BUS]:
		var idx := AudioServer.get_bus_index(bus)
		if idx != -1:
			AudioServer.set_bus_mute(idx, on)
	if on:
		_drone_hush = 9999.0
		if _drone != null:
			_drone.volume_db = -80.0
		_cut_drones()
	else:
		_drone_hush = 0.0


## A far-away creature sound: off to one side of `listener`, through the
## Distant bus (muffled + big reverb). Returns the player, or null.
func play_distant(sound: String, listener: Vector2, volume_db := -6.0) -> AudioStreamPlayer2D:
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var pos := listener + Vector2(side * _rng.randf_range(260.0, 420.0), _rng.randf_range(-30.0, 30.0))
	return play_at(sound, pos, volume_db, 0.06, 1600.0)


## Fire-and-forget positional sound. Players learn to locate threats by ear, so
## creatures should always use this (never a flat, non-positional sound).
func play_at(sound: String, pos: Vector2, volume_db := 0.0, pitch_jitter := 0.08,
		max_distance := 600.0, pitch := 1.0) -> AudioStreamPlayer2D:
	var stream := get_stream(sound)
	if stream == null:
		return null
	var p := AudioStreamPlayer2D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.05, pitch + _rng.randf_range(-pitch_jitter, pitch_jitter))
	p.max_distance = max_distance
	p.attenuation = 1.6
	p.bus = world_bus_for(sound)
	if sound in DISTANT:
		p.bus = DISTANT_BUS
		p.attenuation = 0.6     # far away already: don't fade it to nothing
	var parent: Node = get_tree().current_scene
	if parent == null:
		parent = get_tree().root
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p


## Non-positional sound (UI, the death sting).
func play_ui(sound: String, volume_db := 0.0) -> AudioStreamPlayer:
	var stream := get_stream(sound)
	if stream == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.bus = CREATURE_BUS if sound in CREATURE_SOUNDS else (AMBIENCE_BUS if sound in AMBIENCE_SOUNDS else EFFECTS_BUS)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p


## Change the world buses' reverb (all three categories). room_size/wet are 0..1.
func set_reverb(room_size: float, wet: float) -> void:
	for bus: StringName in [WORLD_BUS, AMB_WORLD_BUS, CREATURE_WORLD_BUS]:
		var idx := AudioServer.get_bus_index(bus)
		if idx == -1:
			continue
		var reverb := AudioServer.get_bus_effect(idx, 0) as AudioEffectReverb
		if reverb:
			reverb.room_size = room_size
			reverb.wet = wet


# ------------------------------------------------------------------------- setup

func _add_bus(bus_name: StringName, send: StringName) -> int:
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send)
	return idx


func _setup_buses() -> void:
	if AudioServer.get_bus_index(WORLD_BUS) != -1:
		return
	# The categories (the volume sliders).
	_add_bus(EFFECTS_BUS, &"Master")
	var amb := _add_bus(AMBIENCE_BUS, &"Master")
	var amb_lp := AudioEffectLowPassFilter.new()        # zone 4 only (set_ambience_lowpass)
	amb_lp.cutoff_hz = 1600.0
	amb_lp.resonance = 0.3
	AudioServer.add_bus_effect(amb, amb_lp)
	AudioServer.set_bus_effect_enabled(amb, 0, false)
	_add_bus(CREATURE_BUS, &"Master")
	# The world, with the zone's reverb, once per category.
	for pair in [[WORLD_BUS, EFFECTS_BUS], [AMB_WORLD_BUS, AMBIENCE_BUS], [CREATURE_WORLD_BUS, CREATURE_BUS]]:
		var idx := _add_bus(pair[0], pair[1])
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.3
		reverb.damping = 0.6
		reverb.spread = 0.8
		reverb.dry = 1.0
		reverb.wet = 0.1
		AudioServer.add_bus_effect(idx, reverb)
		# Zone 4: everything a little muffled, like it's heard through meat.
		var muff := AudioEffectLowPassFilter.new()
		muff.cutoff_hz = 1900.0
		AudioServer.add_bus_effect(idx, muff)
		AudioServer.set_bus_effect_enabled(idx, 1, false)

	# Distant: muffled through rock, lots of tail.
	var d := _add_bus(DISTANT_BUS, CREATURE_BUS)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 700.0
	lp.resonance = 0.4
	AudioServer.add_bus_effect(d, lp)
	var far := AudioEffectReverb.new()
	far.room_size = 0.95
	far.damping = 0.75
	far.spread = 1.0
	far.dry = 0.35
	far.wet = 0.75
	AudioServer.add_bus_effect(d, far)

	# Muffled: heard through the rock, from the next room. Dull, bassy, close-ish.
	for pair in [[MUFFLED_BUS, CREATURE_BUS], [MUFFLED_AMB_BUS, AMBIENCE_BUS]]:
		var m := _add_bus(pair[0], pair[1])
		AudioServer.set_bus_volume_db(m, -3.0)
		var mlp := AudioEffectLowPassFilter.new()
		mlp.cutoff_hz = 520.0
		mlp.resonance = 0.5
		AudioServer.add_bus_effect(m, mlp)
		var mrev := AudioEffectReverb.new()
		mrev.room_size = 0.6
		mrev.damping = 0.8
		mrev.dry = 0.8
		mrev.wet = 0.3
		AudioServer.add_bus_effect(m, mrev)


## THE TAPE: a cheap camcorder's mic, in the order a real one does it. The
## preamp first: a hard clip that only the hits reach (the slam, the burst,
## the fall, the camera hitting the floor square off; breathing and steps pass
## clean). Then the band it can hear (no real lows, nothing above ~7 kHz:
## that also takes the fizz off the clipping), a little less boom around
## 300 Hz, a little more bite at 3 kHz. Then the automatic gain: it ducks
## after every hit and swells back. The Thing goes through a duller filter
## and a little room first (set_tape_thing_muffle: duller the further it is).
func _setup_tape_buses() -> void:
	if AudioServer.get_bus_index(TAPE_BUS) != -1:
		return
	var tape := _add_bus(TAPE_BUS, EFFECTS_BUS)
	# (the hiss and the glitches join after the mic's own ceiling: the whole
	# tape gets one more, so nothing it plays ever leaves over full scale)
	var out := AudioEffectHardLimiter.new()
	out.ceiling_db = -0.3
	out.release = 0.05
	AudioServer.add_bus_effect(tape, out)
	var mic := _add_bus(TAPE_MIC_BUS, TAPE_BUS)
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 100.0
	hp.resonance = 0.5
	AudioServer.add_bus_effect(mic, hp)
	var clip := AudioEffectDistortion.new()
	clip.mode = AudioEffectDistortion.MODE_CLIP
	clip.pre_gain = 0.0
	clip.drive = 0.0
	clip.post_gain = -1.0
	clip.keep_hf_hz = 16000.0
	AudioServer.add_bus_effect(mic, clip)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 7000.0
	lp.resonance = 0.5
	AudioServer.add_bus_effect(mic, lp)
	var eq := AudioEffectEQ6.new()
	eq.set_band_gain_db(0, -6.0)     # 32 Hz
	eq.set_band_gain_db(2, -3.0)     # 320 Hz (the mud)
	eq.set_band_gain_db(4, 2.0)      # 3.2 kHz
	AudioServer.add_bus_effect(mic, eq)
	var agc := AudioEffectCompressor.new()
	agc.threshold = -7.0
	agc.ratio = 3.0
	agc.gain = 0.0
	agc.attack_us = 12000.0     # (slow enough that a hit's first crack gets through)
	agc.release_ms = 320.0
	AudioServer.add_bus_effect(mic, agc)
	# (the filters ring on a squared-off hit: nothing leaves the mic over full scale)
	var ceiling := AudioEffectHardLimiter.new()
	ceiling.ceiling_db = -0.5
	ceiling.release = 0.05
	AudioServer.add_bus_effect(mic, ceiling)
	var th := _add_bus(TAPE_THING_BUS, TAPE_MIC_BUS)
	var tlp := AudioEffectLowPassFilter.new()
	tlp.cutoff_hz = 1900.0
	tlp.resonance = 0.55
	AudioServer.add_bus_effect(th, tlp)
	var trev := AudioEffectReverb.new()
	trev.room_size = 0.45
	trev.damping = 0.7
	trev.spread = 0.5
	trev.dry = 1.0
	trev.wet = 0.14
	AudioServer.add_bus_effect(th, trev)


## Recordings replace the synth fallback for every name that has files.
func _load_files() -> void:
	for sound: String in FILES:
		var list: Array = []
		for path: String in FILES[sound]:
			if not ResourceLoader.exists(path):
				continue
			var stream := load(path) as AudioStream
			if stream == null:
				continue
			if sound in LOOPS and "loop" in stream:
				stream.loop = true      # in case the .import flag was lost
			list.append(stream)
		if list.is_empty():
			if not _streams.has(sound):
				push_warning("AudioDirector: no files and no synth for '%s'" % sound)
			continue
		_streams[sound] = list


## Synthesised sounds: the fallback for any name without recordings, plus the
## ones that are synth on purpose (UI click, fridge hum, drone...).
func _build_library() -> void:
	_streams["click"] = _to_wav(_synth_click())
	_streams["key_back"] = _to_wav(_synth_key_back())
	_streams["drain"] = _to_wav(_synth_drain())
	_streams["slosh"] = _to_wav(_synth_slosh(0.32, 0.5))
	_streams["slam"] = _to_wav(_synth_slam())
	_streams["lock_click"] = _to_wav(_synth_lock_click())
	_streams["splash"] = _to_wav(_synth_slosh(0.45, 1.0))
	_streams["gulp"] = _to_wav(_synth_gulp())
	_streams["ping"] = _to_wav(_synth_ping())
	_streams["wet_click"] = _to_wav(_synth_wet_click())
	_streams["wet_step"] = _to_wav(_synth_wet_step())
	_streams["wet_valve"] = _to_wav(_synth_wet_valve())
	_streams["mucus_snap"] = _to_wav(_synth_mucus_snap())
	_streams["tick"] = _to_wav(_synth_tick())
	_streams["pull_under"] = _to_wav(_synth_pull_under())
	_streams["brush"] = _to_wav(_synth_brush())
	_streams["step"] = _to_wav(_synth_step())
	_streams["creak"] = _to_wav(_synth_creak())
	_streams["creak_long"] = _to_wav(_synth_creak_long())
	_streams["crack"] = _to_wav(_synth_crack())
	_streams["scrape"] = _to_wav(_synth_scrape(), true)
	_streams["tap"] = _to_wav(_synth_tap())
	_streams["hum"] = _to_wav(_synth_hum(), true)
	_streams["hiss"] = _to_wav(_synth_hiss(), true)
	_streams["caught"] = _to_wav(_synth_caught())
	_streams["drip"] = _to_wav(_synth_drip())
	_streams["buzz"] = _to_wav(_synth_buzz(), true)
	_streams["clunk"] = _to_wav(_synth_clunk())
	_streams["crackle"] = _to_wav(_synth_crackle(), true)
	_streams["fridge_hum"] = _to_wav(_synth_hum(), true)
	_streams["drone"] = _to_wav(_synth_drone(), true)
	_streams["knock"] = _to_wav(_synth_knock())
	_streams["breath_in"] = _to_wav(_synth_breath(true))
	_streams["breath_out"] = _to_wav(_synth_breath(false))
	_streams["exhale"] = _to_wav(_synth_exhale())
	_streams["gasp"] = _to_wav(_synth_gasp())
	_streams["heartbeat"] = _to_wav(_synth_heartbeat())
	_streams["torch_clatter"] = _to_wav(_synth_torch_clatter())
	_streams["torch_roll"] = _to_wav(_synth_torch_roll())
	# THE TAPE: the camcorder's beep, and the tape's own hiss (everything the
	# mic heard is in audio/tape/: ensure_tape_library).
	_streams["cam_beep"] = _to_wav(_synth_cam_beep())
	_streams["tape_hiss"] = _to_wav(_synth_tape_hiss(), true)
	# Everything is a list of variants.
	for k in _streams:
		if not _streams[k] is Array:
			_streams[k] = [_streams[k]]


# --------------------------------------------------------------------- synthesis
# Tiny DSP helpers: everything is noise, sines and exponential envelopes.

func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)


func _buffer(seconds: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(RATE * seconds))
	return s


## Breathing while you hide: soft filtered noise swelling in and out. In is a
## little brighter and shorter, out longer and duller.
func _synth_breath(inhale: bool) -> PackedFloat32Array:
	var dur := 0.9 if inhale else 1.2
	var s := _buffer(dur)
	var lp := 0.0
	var lp2 := 0.0
	var k := 0.10 if inhale else 0.06
	for i in s.size():
		var t := float(i) / RATE
		var env := sin(PI * t / dur)
		lp += (_noise() - lp) * k
		lp2 += (lp - lp2) * k
		s[i] = (lp - lp2 * 0.6) * env * env * 1.8
	return s


## Letting a held breath go: shaky, in little pulses.
func _synth_exhale() -> PackedFloat32Array:
	var dur := 1.0
	var s := _buffer(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.07
		var env := minf(t / 0.05, 1.0) * exp(-t * 2.6) * (0.6 + 0.4 * sin(TAU * 9.0 * t))
		s[i] = lp * env * 2.0
	return s


## A gasp: sudden, loud, a rasping inhale with a bit of voice in it.
## Your heart in a chase: lub-dub, low and thick.
func _synth_heartbeat() -> PackedFloat32Array:
	var dur := 0.55
	var s := _buffer(dur)
	for i in s.size():
		var t := float(i) / RATE
		var v := 0.0
		for beat in [[0.0, 52.0, 1.0], [0.19, 44.0, 0.7]]:
			var bt: float = t - float(beat[0])
			if bt >= 0.0:
				v += sin(TAU * float(beat[1]) * bt) * exp(-bt * 20.0) * float(beat[2]) * minf(bt / 0.004, 1.0)
		s[i] = v * 0.95
	return s


func _synth_gasp() -> PackedFloat32Array:
	var dur := 0.65
	var s := _buffer(dur)
	var lp := 0.0
	var ph := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.35
		ph += TAU * (190.0 + 140.0 * t) / RATE
		var env := minf(t / 0.03, 1.0) * exp(-t * 3.5)
		s[i] = (lp * 0.9 + sin(ph) * 0.25) * env
	return s


## Torch click: tiny, dry, satisfying.
func _synth_click() -> PackedFloat32Array:
	var s := _buffer(0.04)
	for i in s.size():
		var t := float(i) / RATE
		s[i] = (sin(TAU * 2300.0 * t) * 0.5 + _noise() * 0.5) * exp(-t * 170.0) * 0.6
	return s


## A channel draining: a deep, rising gurgle and the rush of water, 4 s.
func _synth_drain() -> PackedFloat32Array:
	var dur := 4.2
	var s := _buffer(dur)
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * 0.04
		lp2 += (lp - lp2) * 0.2
		var f := 45.0 + 25.0 * t / dur + 12.0 * sin(TAU * 3.1 * t)
		phase = fposmod(phase + f / RATE, 1.0)
		var glug := sin(TAU * phase) * maxf(0.0, sin(TAU * 1.7 * t + sin(TAU * 0.6 * t) * 2.0))
		var env := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(dur - 1.0, dur, t))
		s[i] = (lp2 * 2.4 + glug * 0.35) * env * 0.6
	return s


## A heavy door slammed: a big wooden boom, the frame rattling after it.
func _synth_slam() -> PackedFloat32Array:
	var dur := 0.9
	var s := _buffer(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * 0.12
		var boom := sin(TAU * (70.0 - 30.0 * t) * t) * exp(-t * 7.0)
		var crack := n * exp(-t * 60.0)
		var buzz := (n - lp) * 0.2 * exp(-t * 5.0) * (0.5 + 0.5 * sin(TAU * 31.0 * t))
		s[i] = (boom * 1.1 + lp * 1.4 * exp(-t * 9.0) + crack * 0.6 + buzz) * 0.8
	return s


## A lock turning: two small metal clicks.
func _synth_lock_click() -> PackedFloat32Array:
	var dur := 0.22
	var s := _buffer(dur)
	for i in s.size():
		var t := float(i) / RATE
		var a := exp(-t * 300.0)
		var b := exp(-maxf(0.0, t - 0.11) * 300.0) if t >= 0.11 else 0.0
		s[i] = (sin(TAU * 2600.0 * t) * 0.4 + _noise() * 0.5) * (a + b * 0.8) * 0.6
	return s


## Wading: a soft slosh (bright = 0.5) or a hard splash (1.0).
func _synth_slosh(dur: float, bright: float) -> PackedFloat32Array:
	var s := _buffer(dur)
	var lp := 0.0
	var lp2 := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * (0.08 + 0.25 * bright)
		lp2 += (lp - lp2) * 0.3
		var env := smoothstep(0.0, 0.04, t) * exp(-t * (9.0 - 3.0 * bright))
		var swell := 0.7 + 0.3 * sin(TAU * 7.0 * t)
		s[i] = (lp2 * 1.6 + (n - lp) * 0.25 * bright) * env * swell
	return s


## Something big swallowing air under the water: a low bubble that drops.
func _synth_gulp() -> PackedFloat32Array:
	var dur := 0.7
	var s := _buffer(dur)
	var phase := 0.0
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 95.0 * exp(-t * 2.2) + 38.0
		phase = fposmod(phase + f / RATE, 1.0)
		lp += (_noise() - lp) * 0.05
		var env := smoothstep(0.0, 0.03, t) * exp(-t * 4.5)
		s[i] = (sin(TAU * phase) * 0.8 + lp * 1.2) * env * 0.8
	return s


## The creature's call: a low, wet click (positional, muffled under water).
func _synth_ping() -> PackedFloat32Array:
	var dur := 0.35
	var s := _buffer(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * 0.3
		var click := lp * exp(-t * 120.0)
		var body := sin(TAU * (190.0 - 60.0 * t) * t) * exp(-t * 14.0)
		var wet := sin(TAU * 620.0 * t) * exp(-t * 40.0) * 0.3
		s[i] = (click * 1.4 + body * 0.8 + wet) * 0.7
	return s


## Zone 4: a footstep in wet tissue: a soft thud and a squelch.
func _synth_wet_step() -> PackedFloat32Array:
	var dur := 0.22
	var s := _buffer(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * 0.18
		var thud := sin(TAU * (70.0 - 30.0 * t) * t) * exp(-t * 30.0)
		var sq := lp * exp(-pow((t - 0.05) / 0.04, 2.0)) * 1.6
		var pop := sin(TAU * (420.0 - 600.0 * t) * t) * exp(-maxf(0.0, t - 0.06) * 60.0) * (1.0 if t > 0.06 else 0.0) * 0.25
		s[i] = (thud * 0.8 + sq + pop) * 0.7
	return s


## Zone 4: a valve opening: a long wet slide, a sucking release.
func _synth_wet_valve() -> PackedFloat32Array:
	var dur := 0.9
	var s := _buffer(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * (0.05 + 0.25 * t / dur)
		var env := sin(clampf(t / dur, 0.0, 1.0) * PI)
		var groan := sin(TAU * (55.0 + 25.0 * t) * t + sin(TAU * 7.0 * t) * 2.0) * 0.5
		var suck := lp * env * 1.3
		var rel := sin(TAU * 260.0 * t) * exp(-maxf(0.0, t - 0.7) * 25.0) * (1.0 if t > 0.7 else 0.0) * 0.4
		s[i] = (groan * env + suck + rel) * 0.6
	return s


## Zone 4: a mucus strand stretching, then snapping wet.
func _synth_mucus_snap() -> PackedFloat32Array:
	var dur := 0.45
	var s := _buffer(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * 0.35
		var stretch := sin(TAU * (180.0 + 400.0 * t) * t) * (1.0 if t < 0.3 else 0.0) * 0.15 * t / 0.3
		var snap := lp * exp(-maxf(0.0, t - 0.3) * 50.0) * (1.0 if t >= 0.3 else 0.0) * 1.8
		s[i] = (stretch + snap) * 0.7
	return s


## The water creature's tell, 1 s before every ring: a wet click from where it
## is. Two quick tongue-clicks with a watery pop, clearly not the ring itself.
func _synth_wet_click() -> PackedFloat32Array:
	var dur := 0.32
	var s := _buffer(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * 0.45
		var c1 := lp * exp(-t * 180.0)
		var t2 := maxf(0.0, t - 0.09)
		var c2 := lp * exp(-t2 * 160.0) * (1.0 if t >= 0.09 else 0.0) * 0.8
		var pop := sin(TAU * (900.0 - 500.0 * t) * t) * exp(-t * 30.0) * 0.35
		var pop2 := sin(TAU * (700.0 - 300.0 * t2) * t2) * exp(-t2 * 34.0) * 0.3 * (1.0 if t >= 0.09 else 0.0)
		s[i] = (c1 * 1.3 + c2 * 1.2 + pop + pop2) * 0.75
	return s


## The tell, 0.3 s before a ping: a tiny tick.
func _synth_tick() -> PackedFloat32Array:
	var s := _buffer(0.03)
	for i in s.size():
		var t := float(i) / RATE
		s[i] = (sin(TAU * 1900.0 * t) * 0.3 + _noise() * 0.2) * exp(-t * 260.0) * 0.5
	return s


## Pulled under: a heavy splash, then everything muffled.
func _synth_pull_under() -> PackedFloat32Array:
	var dur := 1.2
	var s := _buffer(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		var cut := 0.35 if t < 0.25 else 0.03          # under: the highs go
		lp += (n - lp) * cut
		var env := smoothstep(0.0, 0.01, t) * exp(-t * 2.4)
		s[i] = lp * env * 1.3
	return s


## Something brushing past your legs under the water: a soft bump.
func _synth_brush() -> PackedFloat32Array:
	var dur := 0.4
	var s := _buffer(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.04
		var thump := sin(TAU * 60.0 * t) * exp(-t * 18.0)
		s[i] = (lp * 1.5 + thump * 0.6) * smoothstep(0.0, 0.05, t) * exp(-t * 7.0) * 0.7
	return s


## The bottom text's backspace: a soft, dull key tap (no tone: never a beep).
func _synth_key_back() -> PackedFloat32Array:
	var s := _buffer(0.03)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.35
		s[i] = lp * exp(-t * 220.0) * 0.7
	return s


## Footstep on concrete: low thump + short filtered scuff.
func _synth_step() -> PackedFloat32Array:
	var s := _buffer(0.14)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.18
		var thump := sin(TAU * 85.0 * t) * exp(-t * 55.0) * 0.7
		s[i] = (lp * 1.5 + thump) * exp(-t * 32.0) * 0.8
	return s


## Board strain: a wobbling sawtooth groan, used when you start pulling.
func _synth_creak() -> PackedFloat32Array:
	var dur := 0.7
	var s := _buffer(dur)
	var phase := 0.0
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 150.0 + 35.0 * sin(TAU * 3.0 * t) + _rng.randf_range(-8.0, 8.0)
		phase = fposmod(phase + f / RATE, 1.0)
		var saw := phase * 2.0 - 1.0
		lp += (saw - lp) * 0.25
		s[i] = lp * sin(PI * t / dur) * 0.45
	return s


## The same hinge opened very slowly (2 s): a low groan that catches and
## stutters, then lets go at the end.
func _synth_creak_long() -> PackedFloat32Array:
	var dur := 2.0
	var s := _buffer(dur)
	var phase := 0.0
	var lp := 0.0
	var stick := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 95.0 + 30.0 * t / dur + 18.0 * sin(TAU * 1.3 * t) + _rng.randf_range(-6.0, 6.0)
		phase = fposmod(phase + f / RATE, 1.0)
		var saw := phase * 2.0 - 1.0
		lp += (saw - lp) * 0.2
		# The hinge catches: short dips where it sticks and jumps.
		if _rng.randf() < 0.0004:
			stick = 1.0
		stick = maxf(0.0, stick - 1.0 / (0.06 * RATE))
		var env := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(dur - 0.2, dur, t))
		s[i] = lp * env * (1.0 - 0.8 * stick) * 0.5
	return s


## Board ripping free: splintering crackle + a wooden thunk. Loud on purpose.
func _synth_crack() -> PackedFloat32Array:
	var s := _buffer(0.5)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * 0.3
		var hp := n - lp
		var crackle := 0.0
		if _rng.randf() < 0.025 * exp(-t * 6.0):
			crackle = _rng.randf_range(-1.0, 1.0)
		var thunk := sin(TAU * 130.0 * t) * exp(-t * 18.0)
		s[i] = clampf(hp * 0.55 * exp(-t * 22.0) + crackle * 0.7 + thunk * 0.6, -1.0, 1.0) * exp(-t * 4.0)
	return s


## Wedged Thing body: skin dragging over brick. Seamless 1.6 s loop.
func _synth_scrape() -> PackedFloat32Array:
	var dur := 1.6
	var s := _buffer(dur)
	var lp := 0.0
	var lp2 := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.35
		lp2 += (lp - lp2) * 0.35
		var band := lp - lp2 * 0.6
		# 1.25 Hz * 1.6 s = 2 whole cycles, so the loop point is seamless.
		var am := 0.35 + 0.65 * pow(sin(PI * 1.25 * t), 2.0)
		var grain := 0.0
		if _rng.randf() < 0.004:
			grain = _rng.randf_range(-0.6, 0.6)
		s[i] = (band * am * 0.9 + grain) * 0.8
	return s


## Wedged Thing leg tip tapping on concrete.
func _synth_tap() -> PackedFloat32Array:
	var s := _buffer(0.05)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * 0.2
		s[i] = ((n - lp) * exp(-t * 260.0) + sin(TAU * 3100.0 * t) * exp(-t * 380.0) * 0.4) * 0.8
	return s


## Low electrical hum for the tunnels. 2 s loop, whole cycles of 50 Hz.
func _synth_hum() -> PackedFloat32Array:
	var s := _buffer(2.0)
	for i in s.size():
		var t := float(i) / RATE
		s[i] = sin(TAU * 50.0 * t) * 0.28 + sin(TAU * 100.0 * t) * 0.12 \
				+ sin(TAU * 150.0 * t) * 0.05 + _noise() * 0.015
	return s


## Sub-bass drone, 4 s seamless loop: two close low sines beating against each
## other (45 + 52 Hz, whole cycles in 4 s), a quiet octave so small speakers get
## a hint of it, and a slow swell. Felt more than heard.
func _synth_drone() -> PackedFloat32Array:
	var s := _buffer(4.0)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.01
		var swell := 0.75 + 0.25 * sin(TAU * 0.25 * t)
		s[i] = (sin(TAU * 45.0 * t) * 0.45 + sin(TAU * 52.0 * t) * 0.35
				+ sin(TAU * 90.0 * t) * 0.08 + lp * 0.6) * swell
	return s


## A knock in the pipes: a dull thud ringing on in a few inharmonic metal
## partials. False alarms knock two to four times.
func _synth_knock() -> PackedFloat32Array:
	var s := _buffer(0.6)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.2
		var thud := sin(TAU * 95.0 * t) * exp(-t * 30.0) * 0.8 + lp * exp(-t * 60.0) * 0.8
		var ring := (sin(TAU * 412.0 * t) * 0.35 + sin(TAU * 731.0 * t) * 0.22
				+ sin(TAU * 1187.0 * t) * 0.12) * exp(-t * 7.0)
		s[i] = (thud + ring) * 0.7
	return s


## Faint static under the bottom text while it types.
func _synth_hiss() -> PackedFloat32Array:
	var s := _buffer(1.0)
	var lp := 0.0
	for i in s.size():
		var n := _noise()
		lp += (n - lp) * 0.5
		s[i] = (n - lp) * 0.35
	return s


## The camcorder's REC beep: tiny, high, two-tone, from a cheap piezo.
func _synth_cam_beep() -> PackedFloat32Array:
	var s := _buffer(0.16)
	for i in s.size():
		var t := float(i) / RATE
		var f := 2900.0 if t < 0.07 else (0.0 if t < 0.09 else 3400.0)
		var sq := 1.0 if fmod(t * f, 1.0) < 0.5 else -1.0
		var env := 1.0 if f > 0.0 else 0.0
		s[i] = sq * env * 0.11 * (1.0 - smoothstep(0.13, 0.16, t))
	return s


## Tape hiss: bright noise, a mains hum under it, a soft flutter (the wow of an
## old tape) and the odd crackle. 2 s, loops.
func _synth_tape_hiss() -> PackedFloat32Array:
	var dur := 2.0
	var s := _buffer(dur)
	var lp := 0.0
	var hp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := _noise()
		lp += (n - lp) * 0.62
		hp = lp - hp * 0.2
		var wow := 0.8 + 0.2 * sin(TAU * 1.5 * t)               # 1.5 Hz: loops clean over 2 s
		var hum := sin(TAU * 50.0 * t) * 0.05 + sin(TAU * 100.0 * t) * 0.02
		var crackle := (_noise() * 0.6) if _rng.randf() < 0.0009 else 0.0
		s[i] = (hp * 0.16 * wow + hum + crackle) * 0.9
	return s


## Caught: a low falling boom. No scream, no gore.
func _synth_caught() -> PackedFloat32Array:
	var s := _buffer(1.4)
	var phase := 0.0
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := lerpf(75.0, 28.0, minf(t / 1.2, 1.0))
		phase += f / RATE
		lp += (_noise() - lp) * 0.08
		s[i] = (sin(TAU * phase) * exp(-t * 2.5) * 0.9 + lp * exp(-t * 6.0) * 1.2) * 0.9
	return s


## Water drip: a short falling "plink".
func _synth_drip() -> PackedFloat32Array:
	var s := _buffer(0.25)
	var phase := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 1500.0 * exp(-t * 14.0) + 550.0
		phase += f / RATE
		s[i] = sin(TAU * phase) * exp(-t * 22.0) * 0.5
	return s


## Fluorescent tube buzz: Act 0 normality. Its absence after the cut is the point.
## 1 s loop, whole cycles of 100 Hz.
func _synth_buzz() -> PackedFloat32Array:
	var s := _buffer(1.0)
	for i in s.size():
		var t := float(i) / RATE
		var saw := fposmod(t * 100.0, 1.0) * 2.0 - 1.0
		s[i] = saw * 0.18 + sin(TAU * 200.0 * t) * 0.08 + _noise() * 0.02
	return s


## Heavy electrical clunk: the power dying, a breaker that does nothing.
## The torch hitting the floor: an aluminium tube's dull ring, the rattle of
## the batteries inside, a wet slap under it.
func _synth_torch_clatter() -> PackedFloat32Array:
	var s := _buffer(0.7)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.25
		var ring := (sin(TAU * 1180.0 * t) * 0.5 + sin(TAU * 1730.0 * t + 0.7) * 0.35 + sin(TAU * 2610.0 * t) * 0.2) * exp(-t * 9.0)
		var rattle := 0.0
		for k in 5:
			var rt := t - 0.03 - k * 0.045
			if rt > 0.0:
				rattle += _noise() * exp(-rt * 90.0) * (0.6 - k * 0.1)
		var slap := lp * exp(-t * 28.0) * 1.6
		s[i] = (ring * 0.55 + rattle * 0.5 + slap) * 0.8
	return s


## The torch rolling over the wet floor: a soft, uneven clicking rattle.
func _synth_torch_roll() -> PackedFloat32Array:
	var s := _buffer(1.4)
	var next := 0.0
	var amp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		if t >= next:
			next = t + 0.05 + t * 0.06 + _rng.randf() * 0.03
			amp = 0.5 * exp(-t * 1.6)
		amp *= 0.993
		s[i] = (_noise() * amp + sin(TAU * 900.0 * t) * amp * 0.3) * 0.7
	return s


func _synth_clunk() -> PackedFloat32Array:
	var s := _buffer(0.45)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += (_noise() - lp) * 0.12
		s[i] = (sin(TAU * 60.0 * t) * exp(-t * 14.0) + lp * exp(-t * 30.0) * 1.5) * 0.8
	return s


## Electrical crackle: the Cables' signature. 1.2 s loop of sparse sharp pops
## over a thin buzz.
func _synth_crackle() -> PackedFloat32Array:
	var s := _buffer(1.2)
	var pop := 0.0
	for i in s.size():
		var t := float(i) / RATE
		if _rng.randf() < 0.0015:
			pop = _rng.randf_range(0.5, 1.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
		pop *= 0.93
		s[i] = pop * 0.8 + sin(TAU * 120.0 * t) * 0.05 + _noise() * pop * 0.3
	return s


func _to_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
