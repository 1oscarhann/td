extends Node
## Global game flow (autoload "Game").
## - input locks (cutscenes, title cards, death)
## - a full-screen fader used by scene changes and death
## - new game / scene switching
## - persistent per-object world state (e.g. which zombies are dead)
## - the "cinematic" flag (cutscenes: HUD hidden, zombies frozen)
## - debug keys (debug builds only)

signal input_lock_changed(locked: bool)
signal debug_toggled(enabled: bool)
## System messages ("Progress saved"). Captions are for speech only.
signal notification_posted(text: String)
## Cutscene mode on/off. The HUD hides and every zombie freezes while on.
signal cinematic_changed(on: bool)

const MAIN_MENU := "res://ui/main_menu.tscn"
const WORLD := "res://world/world.tscn"
const DEBUG_CUTSCENE := "res://cutscenes/test_snap.tscn"

## CanvasLayer order: HUD 10 < fader 90 < captions 95 < title card 100.
## Captions sit above the fader so lines can play over a black screen.
const FADER_LAYER := 90

var debug_enabled := false
## Set by SaveManager before switching to the world; the world reads it once.
var loading_from_save := false
## Per-object persistent state, keyed by a stable id, e.g.
## {"chunk_0_1/Z1": {"dead": true}}. Saved with the game.
var world_state: Dictionary = {}
var cinematic := false

var _input_locks: Dictionary = {}  # reason (String) -> true. Used as a set.
var _fader: ColorRect
var _fader_label: Label
var _changing_scene := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_fader()


# --- Input locks ------------------------------------------------------------
# Each system locks with its own reason, so one system unlocking can't
# accidentally free the player while another still needs them frozen.

func lock_input(reason: String) -> void:
	var was_locked := is_input_locked()
	_input_locks[reason] = true
	if not was_locked:
		input_lock_changed.emit(true)


func unlock_input(reason: String) -> void:
	if _input_locks.erase(reason) and not is_input_locked():
		input_lock_changed.emit(false)


func is_input_locked() -> bool:
	return not _input_locks.is_empty()


func clear_input_locks() -> void:
	_input_locks.clear()
	input_lock_changed.emit(false)


func set_cinematic(on: bool) -> void:
	if on != cinematic:
		cinematic = on
		cinematic_changed.emit(on)


# --- Fader ------------------------------------------------------------------

func fade_out(duration := 0.5) -> void:
	await _fade_to(1.0, duration)


func fade_in(duration := 0.5) -> void:
	await _fade_to(0.0, duration)


func set_black(black: bool) -> void:
	_fader.modulate.a = 1.0 if black else 0.0


## Text shown in the middle of the fader (e.g. on death). Empty hides it.
func set_fade_message(text: String) -> void:
	_fader_label.text = text


func _fade_to(alpha: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fader, "modulate:a", alpha, duration)
	await tween.finished


func _build_fader() -> void:
	var layer := CanvasLayer.new()
	layer.layer = FADER_LAYER
	add_child(layer)
	_fader = ColorRect.new()
	_fader.color = Color.BLACK
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fader.modulate.a = 0.0
	layer.add_child(_fader)
	_fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fader_label = Label.new()
	_fader_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fader_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fader_label.add_theme_font_size_override("font_size", 16)
	_fader_label.add_theme_color_override("font_color", Color(0.85, 0.82, 0.78))
	_fader.add_child(_fader_label)
	_fader_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# --- Scene flow -------------------------------------------------------------

func new_game() -> void:
	loading_from_save = false
	world_state.clear()
	ChapterManager.reset()
	CaptionManager.reset()
	await change_scene(WORLD)


## Called by SaveManager once it has pushed the save data into the autoloads.
func enter_world_from_save() -> void:
	loading_from_save = true
	await change_scene(WORLD)


func go_to_main_menu() -> void:
	await change_scene(MAIN_MENU)


func change_scene(path: String) -> void:
	if _changing_scene:
		return
	_changing_scene = true
	await fade_out(0.4)
	# Clean up anything the old scene left running before it disappears.
	# (CaptionManager.clear() tells any waiting scripts their lines were cut.)
	CaptionManager.clear()
	clear_input_locks()
	set_cinematic(false)
	# A cutscene cut short (death, load) must not leave the screen grey or the world muted.
	ScreenFX.reset()
	Audio.reset()
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	# change_scene_to_file is deferred: give the new scene a couple of frames to enter the tree.
	await get_tree().process_frame
	await get_tree().process_frame
	set_fade_message("")
	_changing_scene = false
	await fade_in(0.6)


func is_in_world() -> bool:
	return get_tree().get_first_node_in_group("world") != null


func player_died() -> void:
	lock_input("death")
	CaptionManager.clear()
	await get_tree().create_timer(1.2).timeout
	await fade_out(1.5)
	set_fade_message("You were bitten.")
	await get_tree().create_timer(2.0).timeout
	if not SaveManager.load_latest():
		await go_to_main_menu()


## Shows a small system message in the HUD.
func notify(text: String) -> void:
	notification_posted.emit(text)


# --- Persistent world-object state -----------------------------------------

func set_object_state(id: String, key: String, value: Variant) -> void:
	if not world_state.has(id):
		world_state[id] = {}
	world_state[id][key] = value


func get_object_state(id: String, key: String, fallback: Variant = null) -> Variant:
	if world_state.has(id):
		return world_state[id].get(key, fallback)
	return fallback


func get_save_data() -> Dictionary:
	return {"objects": world_state.duplicate(true)}


func load_save_data(data: Dictionary) -> void:
	var objects: Variant = data.get("objects", {})
	world_state = objects.duplicate(true) if objects is Dictionary else {}


# --- Debug keys (debug builds only) ----------------------------------------
# F2 caption test | F3 debug overlay | F4 Ch7 "snap" effect demo | F5 quick save
# F7 loud noise | F9 load latest

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F3:
			debug_enabled = not debug_enabled
			debug_toggled.emit(debug_enabled)
			notify("Debug overlay %s" % ("ON" if debug_enabled else "OFF"))
		KEY_F2:
			if is_in_world():
				CaptionManager.play("test/caption_test")
		KEY_F4:
			var world := get_tree().get_first_node_in_group("world")
			if world and not world.is_cutscene_playing() and not is_input_locked():
				world.play_cutscene(DEBUG_CUTSCENE)
		KEY_F5:
			if is_in_world() and SaveManager.save_game(SaveManager.MANUAL):
				notify("Quick-saved (debug)")
		KEY_F7:
			var player := get_tree().get_first_node_in_group("player") as Node2D
			if player:
				NoiseBus.emit(get_tree(), player.global_position, 260.0, player)
				notify("BANG (debug noise, 260px)")
		KEY_F9:
			if not SaveManager.load_latest():
				notify("No save to load")
