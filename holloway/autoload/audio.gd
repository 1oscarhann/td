extends Node
## Sound playback and bus fades (autoload "Audio").
##
## Bus layout (default_bus_layout.tres):
##   Master <- World <- Music / Ambience / SFX     (everything "in the world")
##   Master <- Cutscene                            (heartbeat, ringing: survives world fades)
##   Master <- Echo (big reverb)                   (gunshot echoes in flashbacks)
## So "the audio drops to a heartbeat" = fade the World bus down and play the
## heartbeat on Cutscene.
##
## Sounds are referenced by name from SOUNDS, so swapping placeholder audio
## for real audio is a one-line change per sound.

const SOUNDS := {
	"gunshot": preload("res://audio/placeholder/gunshot.wav"),
	"heartbeat": preload("res://audio/placeholder/heartbeat.wav"),
	"ringing": preload("res://audio/placeholder/ringing.wav"),
	"engine": preload("res://audio/placeholder/engine_loop.wav"),
	"ambience_night": preload("res://audio/placeholder/ambience_night.wav"),
	"zombie_groan": preload("res://audio/placeholder/zombie_groan.wav"),
	"hit": preload("res://audio/placeholder/hit.wav"),
	"swing": preload("res://audio/placeholder/swing.wav"),
}
const SILENT_DB := -60.0
const POOL_SIZE := 8

var _pool: Array[AudioStreamPlayer] = []
var _ambience: AudioStreamPlayer
var _loops: Dictionary = {}  # name -> AudioStreamPlayer (named loops, e.g. heartbeat)
var _bus_tweens: Dictionary = {}  # bus name -> Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool.append(player)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = &"Ambience"
	add_child(_ambience)


## One-shot, non-positional (UI, cutscenes).
func play(sound: String, volume_db := 0.0, bus := &"SFX", pitch := 1.0) -> void:
	var stream := get_sound(sound)
	if stream == null:
		return
	var player := _free_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = bus
	player.play()


## One-shot at a world position (falls off with distance, pans left/right).
func play_at(sound: String, position: Vector2, volume_db := 0.0, pitch := 1.0) -> void:
	var stream := get_sound(sound)
	var scene := get_tree().current_scene
	if stream == null or scene == null:
		return
	var player := AudioStreamPlayer2D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = &"SFX"
	player.max_distance = 600.0
	player.global_position = position
	player.finished.connect(player.queue_free)
	scene.add_child(player)
	player.play()


## Starts (or replaces) a named looping sound, e.g. start_loop("heartbeat", "heartbeat", -4, &"Cutscene").
func start_loop(loop_name: String, sound: String, volume_db := 0.0, bus := &"SFX") -> void:
	stop_loop(loop_name)
	var player := AudioStreamPlayer.new()
	player.stream = get_sound(sound)
	player.volume_db = volume_db
	player.bus = bus
	add_child(player)
	player.finished.connect(player.play)  # simple loop, works for any stream type
	player.play()
	_loops[loop_name] = player


func stop_loop(loop_name: String, fade_time := 0.0) -> void:
	var player: AudioStreamPlayer = _loops.get(loop_name)
	if player == null:
		return
	_loops.erase(loop_name)
	if fade_time <= 0.0:
		player.queue_free()
		return
	player.finished.disconnect(player.play)
	var tween := create_tween()
	tween.tween_property(player, "volume_db", SILENT_DB, fade_time)
	tween.tween_callback(player.queue_free)


## Fades a named loop's volume (an engine pulling up, then idling).
func fade_loop(loop_name: String, volume_db: float, duration: float) -> void:
	var player: AudioStreamPlayer = _loops.get(loop_name)
	if player:
		create_tween().tween_property(player, "volume_db", volume_db, maxf(duration, 0.01))


func set_ambience(sound: String, volume_db := -8.0) -> void:
	var stream := get_sound(sound)
	if _ambience.stream == stream and _ambience.playing:
		return
	_ambience.stream = stream
	_ambience.volume_db = volume_db
	if not _ambience.finished.is_connected(_ambience.play):
		_ambience.finished.connect(_ambience.play)
	_ambience.play()


func stop_ambience() -> void:
	_ambience.stop()


# --- Buses -------------------------------------------------------------------

func set_bus_db(bus: StringName, db: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, db)


func get_bus_db(bus: StringName) -> float:
	var index := AudioServer.get_bus_index(bus)
	return AudioServer.get_bus_volume_db(index) if index >= 0 else 0.0


## Fades a bus's volume. fade_bus(&"World", -40, 2.0) = the world goes quiet.
func fade_bus(bus: StringName, target_db: float, duration: float) -> void:
	if _bus_tweens.has(bus):
		(_bus_tweens[bus] as Tween).kill()
	var tween := create_tween()
	# bind() appends its arguments AFTER the tweened value, hence _set_bus_db_tweened(db, bus).
	tween.tween_method(_set_bus_db_tweened.bind(bus), get_bus_db(bus), target_db, maxf(duration, 0.01))
	_bus_tweens[bus] = tween


func _set_bus_db_tweened(db: float, bus: StringName) -> void:
	set_bus_db(bus, db)


## Back to normal (called on scene changes so a cut-short cutscene can't leave the world muted).
func reset() -> void:
	for tween in _bus_tweens.values():
		(tween as Tween).kill()
	_bus_tweens.clear()
	for bus in [&"World", &"Music", &"Ambience", &"SFX", &"Cutscene", &"Echo"]:
		set_bus_db(bus, 0.0)
	for loop_name in _loops.keys():
		stop_loop(loop_name)


func get_sound(sound: String) -> AudioStream:
	if not SOUNDS.has(sound):
		push_warning("Unknown sound '%s'" % sound)
		return null
	return SOUNDS[sound]


func _free_player() -> AudioStreamPlayer:
	for player in _pool:
		if not player.playing:
			return player
	return _pool[0]  # all busy: steal the oldest slot
