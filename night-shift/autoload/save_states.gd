extends Node
## SaveStates (autoload): the game's save, and the beta savestates.
##
## THE SAVE (one slot, user://save.json): written at every checkpoint
## (GameState.set_checkpoint -> autosave, as soon as nothing is mid-fade).
## "continue" on the title loads it and puts you at that checkpoint the way a
## death would (creatures back where they start). It keeps everything below,
## plus the doors that lock behind you, the return routes used, the screams
## used, the flooded section's beats and the voice's reactive lines, so
## nothing that already happened happens again.
##
## BETA SAVESTATES (testing only; ENABLED = false ships without the keys):
##   F5  save to the current slot
##   F9  load the current slot
##   F6  next slot (1-5)
##
## A savestate is a readable JSON file in user://savestates/slot_N.json, so a
## tester can attach it to a bug report and you can load their exact spot (put
## the file in your own user://savestates/ and press F9).
##
## How it works: loading reloads the whole scene (a clean world), then puts
## the run back:
##   - where you are: zone, return trips, checkpoint, position, facing,
##     stamina, torch, the hiding spot you're in
##   - what's done: the shop jobs, the power cut, the panel's boards, the
##     levers and the doors they opened, every one-shot trigger (lines, hushes,
##     checkpoints, zone marks, the climax), the voice's spoken lines, the shop
##     and landing changes per trip, the CCTV man
##   - what's used up: Lures that showed themselves, the leg, the glimpses, the
##     hiding lesson, the tape (a watched camcorder comes back a dead prop)
##   - the Wedged Thing: where it is, awake or not, patrolling / searching /
##     hunting you, its anger, the climax speed
##   - pacing: time since the last encounter, tension, the encounter log (F4)
## Not kept (they restart clean, like after a death): Ceiling Arms, Cables,
## spiders mid-move, anything mid-animation. The C4 timed door comes back
## shut with its lever reset: pull it again.
## Saving is refused while the screen is fading (doors, stairs, death, the
## ending).

const ENABLED := true
const SLOTS := 5
const DIR := "user://savestates"
const VERSION := 1

const SAVE_PATH := "user://save.json"
const MAIN_SCENE := "res://scenes/main.tscn"

var slot := 1
## The checkpoint autosave is waiting for a quiet moment.
var autosave_pending := false
## Shown in F3: the last autosave.
var last_autosave := ""
var autosaves := 0
## Shown in F3: what was last loaded.
var last_loaded := ""

## A continue has been put back (main waits for it).
signal continued

var _level = null
var _keyed: Dictionary = {}      # key -> node, from a fresh build
var _all_keys: Array = []
var _pending: Dictionary = {}    # a savestate waiting for the reloaded scene
var _toast: Label
var _toast_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.checkpoint_reached.connect(func(_p): request_autosave())
	if not ENABLED:
		return
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 11)        # Pixelify Sans (the theme font)
	_toast.add_theme_color_override("font_color", Color(0.85, 0.95, 0.85))
	_toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	# Bottom right: clear of F3 (top left), F4 (top right) and the voice
	# (bottom centre).
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toast.size = Vector2(360, 12)
	_toast.position = Vector2(640 - 4 - 360, 360 - 14)
	_toast.modulate.a = 0.0
	layer.add_child(_toast)


func _process(delta: float) -> void:
	if autosave_pending and not get_tree().paused and _cant_save() == "":
		autosave_pending = false
		write_autosave()
	if _toast == null:
		return
	_toast_t = maxf(0.0, _toast_t - delta)
	_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not ENABLED:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F5:
			save_slot(slot)
		KEY_F9:
			load_slot(slot)
		KEY_F6:
			slot = slot % SLOTS + 1
			_say("savestate slot %d%s" % [slot, "  (%s)" % _describe_file(slot) if FileAccess.file_exists(_path(slot)) else "  (empty)"])


func _say(text: String) -> void:
	if _toast == null:
		return
	_toast.text = "[beta] " + text
	_toast_t = 3.0


func _path(n: int) -> String:
	return "%s/slot_%d.json" % [DIR, n]


func _describe_file(n: int) -> String:
	var d = JSON.parse_string(FileAccess.get_file_as_string(_path(n)))
	return str(d.get("where", "?")) + ", " + str(d.get("saved_at", "")) if d is Dictionary else "unreadable"


## One line for the F3 overlay.
func debug_line() -> String:
	var save := "SAVE: %s%s" % [("autosaved %dx this run, last at %s" % [autosaves, last_autosave]) if autosaves > 0 else "no autosave this run",
			"  [waiting for a quiet moment]" if autosave_pending else ""]
	if not ENABLED:
		return save
	return save + "\nSAVESTATES (beta): F5 save, F9 load, F6 slot [%d]%s" % [slot, ("   last loaded: " + last_loaded) if last_loaded != "" else ""]


# ---------------------------------------------------------------- the save

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


## The save, read (empty if there's none or it can't be read).
func read_save() -> Dictionary:
	if not has_save():
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (d is Dictionary) or int(d.get("version", 0)) != VERSION:
		return {}
	return d


## The title's "new shift": the old save goes, a fresh run starts.
func new_game() -> void:
	delete_save()
	_pending = {}
	autosave_pending = false
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_SCENE)


## The title's "continue": the last checkpoint.
func continue_game() -> bool:
	var d := read_save()
	if d.is_empty():
		return false
	d["continue"] = true
	_pending = d
	last_loaded = "the save, %s (saved %s)" % [d.get("where", "?"), d.get("saved_at", "")]
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_SCENE)
	return true


## True while main is starting up from a save (no opening line, etc.).
func is_loading() -> bool:
	return not _pending.is_empty()


func request_autosave() -> void:
	if _level == null or not is_instance_valid(_level):
		return
	autosave_pending = true


## The checkpoint save: everything as it is now, with you at the checkpoint.
func write_autosave() -> bool:
	if _level == null or not is_instance_valid(_level) or GameState.player == null:
		return false
	var data := _capture()
	data.player.pos = _v(GameState.checkpoint)
	data.player.hidden_in = ""
	data.player.seen_going_in = false
	data["autosave"] = true
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	autosaves += 1
	last_autosave = str(data.where)
	return true


# ------------------------------------------------------------------ registry

## Main calls this once the level is built. Gives every stateful node a key
## that's the same on every fresh build (its script + its order in the tree),
## then finishes a pending load.
func register_level(level) -> void:
	_level = level
	autosave_pending = false
	_keyed.clear()
	_all_keys.clear()
	var counts := {}
	for n in _walk(level):
		var sc = n.get_script()
		if sc == null:
			continue
		var kind: String = (sc as Script).resource_path.get_file().get_basename()
		if not kind in ["shop_task", "level_trigger", "lever_switch", "heavy_door", "boarded_panel", "lure",
				"leg_tip", "thing_glimpse", "thing_lesson", "hiding_spot", "fuse_sign", "cctv_figure", "camcorder"]:
			continue
		var i: int = counts.get(kind, 0)
		counts[kind] = i + 1
		var key := "%s#%d" % [kind, i]
		n.set_meta("ss_key", key)
		_keyed[key] = n
		_all_keys.append(key)
	if not _pending.is_empty():
		var data := _pending
		_pending = {}
		if int(data.get("signature", 0)) != _signature():
			# Saved on a build with a different level: start fresh instead.
			push_warning("SaveStates: the save is from a different level build; starting a new shift")
			last_loaded = "the save couldn't be used (different level build): a new shift"
			return
		_apply.call_deferred(data)


func _walk(root: Node) -> Array:
	var out := []
	for c in root.get_children():
		out.append(c)
		out.append_array(_walk(c))
	return out


func _signature() -> int:
	return hash(",".join(_all_keys))


# ---------------------------------------------------------------------- save

func save_slot(n: int) -> bool:
	var why := _cant_save()
	if why != "":
		_say("can't save now: " + why)
		return false
	var data := _capture()
	data["slot"] = n
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(_path(n), FileAccess.WRITE)
	if f == null:
		_say("couldn't write " + _path(n))
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	_say("saved slot %d: %s" % [n, data.where])
	return true


func _cant_save() -> String:
	if _level == null or not is_instance_valid(_level) or GameState.player == null:
		return "no game running"
	var p = GameState.player
	var main = _level.get_parent()
	if p.input_locked or p.held or (main != null and main.get("_dying")):
		return "busy (fading, dying or held)"
	if _level._door_busy or _level.descent._busy:
		return "going through a door or up the stairs"
	return ""


func _v(p: Vector2) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01)]


func _vec(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _capture() -> Dictionary:
	var lv = _level
	var p = GameState.player
	var sec: Dictionary = lv.section_at(p.global_position)
	var where := "%s (zone %d, trip %d)" % [sec.get("id", "shop"), GameState.zone, GameState.trips]
	# Nodes: what's used up, and the state of what's left.
	var gone := []
	var nodes := {}
	for key: String in _all_keys:
		var n = _keyed.get(key)
		if n == null or not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
			gone.append(key)
			continue
		var st := _node_state(key, n)
		if not st.is_empty():
			nodes[key] = st
	var enc := []
	for e in GameState.encounters:
		enc.append({"kind": e.kind, "ago": GameState.clock - float(e.t)})
	var pc = lv.pacing
	var narr: Array = Narrator._played.keys()
	return {
		"version": VERSION,
		"signature": _signature(),
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"where": where,
		"run": {"zone": GameState.zone, "trips": GameState.trips, "checkpoint": _v(GameState.checkpoint),
				"changed": GameState.changed, "false_alarms": GameState.false_alarms, "encounters": enc},
		"player": {"pos": _v(p.global_position), "facing": p.facing, "stamina": p.stamina,
				"torch_available": p.torch.available, "torch_on": p.torch.is_on,
				"hidden_in": p.hiding_spot.get_meta("ss_key", "") if p.is_hidden and p.hiding_spot != null else "",
				"seen_going_in": p.hiding_spot.seen_going_in if p.is_hidden and p.hiding_spot != null else false},
		"act0": {"power_cut": lv.act0._cut_started and not lv.act0.power_on, "tasks_done": lv.act0._tasks_done,
				"shift_time": lv.act0._shift_time},
		"descent": {"pending": lv.descent._pending, "said_lie": lv.descent._said_lie, "max_x": lv.descent._max_x},
		"pacing": {"since": pc._since_encounter, "gap_roll": pc._gap_roll, "tension": pc.tension,
				"alarm_timer": pc._alarm_timer},
		"narrator": narr,
		"thing": _thing_state(lv.thing),
		"drained": _drained_bodies(lv),
		"gone": gone,
		"nodes": nodes,
		"extra": _extra_state(lv),
	}


## What else must never happen twice: the doors that lock behind you, the
## return routes, the screams, the flooded section's beats, the voice's
## reactive lines, and the run's counts.
func _extra_state(lv) -> Dictionary:
	var ex := {"game": {"cable_grabs": GameState.cable_grabs, "thing_stalking": GameState.thing_stalking,
			"flood_water_time": GameState.flood_water_time, "flood_rings_survived": GameState.flood_rings_survived,
			"flood_caught_moving": GameState.flood_caught_moving, "flood_deaths": GameState.flood_deaths}}
	var bd = lv.get("basement_door")
	if bd != null:
		ex["basement_door"] = {"locked": bd.locked, "armed": bd.armed, "for_good": bd.for_good, "slams": bd.slams}
	var routes := {}
	for trip in lv.descent.return_routes:
		routes[str(trip)] = lv.descent.return_routes[trip].used
	ex["return_routes"] = routes
	if lv.get("screams") != null:
		ex["screams"] = {"used": lv.screams.used.duplicate(), "since": lv.screams._since}
	var fd = lv.get("flood_director")
	if fd != null:
		ex["flood_director"] = {"taught": fd.taught, "thing_came": fd.thing_came, "mid_reached": fd.mid_reached,
				"channel_started": fd.channel_started, "far_side_done": fd.far_side_done}
	var vd = lv.get("voice")
	if vd != null:
		ex["voice"] = {"reactive_said": vd._reactive_said, "hide_kinds": vd._hide_kinds.duplicate(),
				"lure_death": vd._lure_death, "was_stalking": vd._was_stalking}
	return ex


func _apply_extra(lv, ex: Dictionary) -> void:
	var g: Dictionary = ex.get("game", {})
	GameState.cable_grabs = int(g.get("cable_grabs", 0))
	GameState.flood_water_time = float(g.get("flood_water_time", 0.0))
	GameState.flood_rings_survived = int(g.get("flood_rings_survived", 0))
	GameState.flood_caught_moving = int(g.get("flood_caught_moving", 0))
	GameState.flood_deaths = int(g.get("flood_deaths", 0))
	var bd = lv.get("basement_door")
	if bd != null and ex.has("basement_door"):
		var b: Dictionary = ex.basement_door
		bd.locked = bool(b.locked)
		bd.armed = bool(b.armed)
		bd.for_good = bool(b.for_good)
		bd.slams = int(b.slams)
		bd.queue_redraw()
		lv.descent.main_stairs.top_blocked = bd.locked
	for trip in lv.descent.return_routes:
		if bool(ex.get("return_routes", {}).get(str(trip), false)):
			lv.descent.return_routes[trip].used = true
			lv.descent.return_routes[trip].queue_redraw()
	if lv.get("screams") != null and ex.has("screams"):
		lv.screams.used = (ex.screams.used as Array).duplicate()
		lv.screams._since = float(ex.screams.since)
	var fd = lv.get("flood_director")
	if fd != null and ex.has("flood_director"):
		for k in ["taught", "thing_came", "mid_reached", "channel_started", "far_side_done"]:
			fd.set(k, bool(ex.flood_director.get(k, false)))
	var vd = lv.get("voice")
	if vd != null and ex.has("voice"):
		vd._reactive_said = int(ex.voice.reactive_said)
		vd._hide_kinds = (ex.voice.hide_kinds as Dictionary).duplicate()
		vd._lure_death = bool(ex.voice.lure_death)
		vd._was_stalking = bool(ex.voice.was_stalking)


func _node_state(key: String, n: Node) -> Dictionary:
	match key.get_slice("#", 0):
		"shop_task":
			return {"done": n.done, "enabled": n.enabled}
		"level_trigger":
			return {"fired": n._fired, "armed": n.armed}
		"lever_switch":
			return {"on": n.is_on}
		"heavy_door":
			return {"open": n.is_open, "stay_open": n.stay_open}
		"boarded_panel":
			return {"boards_left": n.boards_left}
		"lure":
			return {"done": n._done, "told": n._told}
		"thing_lesson":
			return {"done": n.step == n.Step.DONE, "outcome": n.outcome}
		"cctv_figure":
			return {"trip_seen": n._trip_seen, "checks": n._checks_this_trip, "visible": n.visible,
					"pos": _v(n.position), "pose": n._pose}
		"camcorder":
			return {"watched": n.watched}
	return {}


func _thing_state(t) -> Dictionary:
	if t == null or not is_instance_valid(t):
		return {}
	var pos: Vector2 = t.global_position
	var state: int = t.state
	var fd = t.following_door()
	if fd != null:
		pos = fd.global_position                     # behind a door: out of it, hunting
		state = WedgedThing.State.CHASE
	return {"pos": _v(pos), "spawn": _v(t._spawn), "active": t._active, "state": state, "stalking": t.stalking,
			"long_creak": GameState.long_creak,
			"wake_left": t._wake_left, "wake_chase": t._wake_chase, "anger": t._anger,
			"seen_once": t._seen_once, "flickered": t._flickered, "chase_speed": t.chase_speed,
			"last_known": _v(t._last_known)}


# ---------------------------------------------------------------------- load

func load_slot(n: int) -> bool:
	if not FileAccess.file_exists(_path(n)):
		_say("slot %d is empty" % n)
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(_path(n)))
	if not (data is Dictionary) or int(data.get("version", 0)) != VERSION:
		_say("slot %d: unreadable or from another version" % n)
		return false
	if _level != null and is_instance_valid(_level) and int(data.get("signature", 0)) != _signature():
		_say("slot %d was saved on an older build of the level: can't load it" % n)
		return false
	_pending = data
	last_loaded = "slot %d, %s (saved %s)" % [n, data.where, data.saved_at]
	get_tree().paused = false             # (loaded from the pause menu's pause)
	get_tree().reload_current_scene()
	return true


## The fresh scene is up: put the run back.
func _drained_bodies(lv) -> Array:
	var out := []
	if lv.get("flood") == null:
		return out
	for id in lv.flood.bodies:
		var b: Dictionary = lv.flood.bodies[id]
		if float(b.full) >= 0.0 and not lv.flood.is_full(str(id)):
			out.append(id)
	return out


func _apply(data: Dictionary) -> void:
	# Two physics frames: tile collision and the creatures' first measurements.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var lv = _level
	if lv == null or not is_instance_valid(lv):
		return
	var p = GameState.player
	var run: Dictionary = data.run
	# Act 0: the power cut, at once (no flicker, no line).
	var a0: Dictionary = data.act0
	if bool(a0.power_cut):
		lv.act0._cut_started = true
		lv.act0.power_on = false
		lv.act0.power_changed.emit(false)
		for pw in get_tree().get_nodes_in_group("powered"):
			pw.set_power(false)
		for id in ["torch", "breaker"]:
			if lv.act0._tasks.has(id):
				lv.act0._tasks[id].enabled = true
		if lv.act0._panel != null:
			lv.act0._panel.enabled = true
	lv.act0._tasks_done = int(a0.tasks_done)
	lv.act0._shift_time = float(a0.shift_time)
	# The flooded section: what's been drained stays drained.
	if lv.get("flood") != null:
		for id in data.get("drained", []):
			lv.flood.set_drained(str(id))
	# Return trips: the shop and the landing as they were.
	GameState.trips = int(run.trips)
	if GameState.trips >= 1:
		lv.descent.main_stairs.extra_loops = GameState.trips * 4
		lv.apply_shop_changes(GameState.trips)
	var ds: Dictionary = data.descent
	lv.descent._pending = int(ds.pending)
	lv.descent._said_lie = bool(ds.said_lie)
	lv.descent._max_x = float(ds.max_x)
	# Used up: gone again.
	for key in data.gone:
		var n = _keyed.get(key)
		if n != null and is_instance_valid(n):
			n.queue_free()
	# Everything else that remembers something.
	var nodes: Dictionary = data.nodes
	for key: String in nodes:
		var n = _keyed.get(key)
		if n != null and is_instance_valid(n):
			_apply_node(key, n, nodes[key])
	# The voice: lines already spoken stay spoken.
	for id in data.narrator:
		Narrator._played[id] = true
	# Where you are.
	GameState.checkpoint = _vec(run.checkpoint)
	GameState.changed = bool(run.changed)
	GameState.false_alarms = int(run.false_alarms)
	GameState.encounters.clear()
	for e in run.encounters:
		GameState.encounters.append({"t": GameState.clock - float(e.ago), "kind": e.kind})
	GameState.set_zone(int(run.zone))
	lv._apply_zone(int(run.zone), true)
	var pd: Dictionary = data.player
	p.global_position = _vec(pd.pos)
	p.velocity = Vector2.ZERO
	p.facing = int(pd.facing)
	p.stamina = float(pd.stamina)
	p.torch.set_available(bool(pd.torch_available))
	p.torch.set_on(bool(pd.torch_on), false)
	p.snap_camera()
	# Pacing.
	var pcd: Dictionary = data.pacing
	var pc = lv.pacing
	pc._since_encounter = float(pcd.since)
	pc._gap_roll = float(pcd.gap_roll)
	pc.tension = float(pcd.tension)
	GameState.tension = pc.tension
	pc._alarm_timer = float(pcd.alarm_timer)
	_apply_extra(lv, data.get("extra", {}))
	# The Thing last: it reacts to where you are.
	_apply_thing(lv.thing, data.thing)
	if bool(data.get("continue", false)):
		# Continue: back at the checkpoint the way a death puts you there.
		lv.reset_creatures()
		lv.on_respawn()
		p.snap_camera()
		continued.emit()
		return
	# Back in your hiding spot.
	var hk: String = pd.hidden_in
	if hk != "" and _keyed.has(hk):
		var spot = _keyed[hk]
		p.hide_in(spot)
		spot.seen_going_in = bool(pd.seen_going_in)
	_say("loaded slot %d: %s" % [int(data.get("slot", slot)), data.where])


func _apply_node(key: String, n: Node, st: Dictionary) -> void:
	match key.get_slice("#", 0):
		"shop_task":
			n.done = bool(st.done)
			n.enabled = bool(st.enabled)
			n.queue_redraw()
		"level_trigger":
			n._fired = bool(st.fired)
			n.armed = bool(st.armed)
		"lever_switch":
			# A lever whose door shuts again by itself (C4) comes back unpulled:
			# the door can't be put back mid-open.
			var door = _level._doors.get(n.switch_id)
			if bool(st.on) and not (door != null and door.open_seconds > 0.0):
				n.is_on = true
				n.queue_redraw()
				if n.kills_light != "" and _level._worklights.has(n.kills_light):
					_level._worklights[n.kills_light].set_power(false)
		"heavy_door":
			if bool(st.get("stay_open", false)):
				n.lock_open()
			elif bool(st.open) and n.open_seconds <= 0.0:
				n.is_open = true
				n._lift = n.height - 8.0
				n._shape.set_deferred("disabled", true)
				n._occluder.visible = false
				n._occluder.occluder = null
				n.queue_redraw()
		"boarded_panel":
			var left := int(st.boards_left)
			while n.boards_left > left and n._boards.size() > 0:
				n._boards.pop_front()
				n.boards_left -= 1
			if n.boards_left == 0:
				n.get_node("Blocker/Shape").set_deferred("disabled", true)
				n.get_node("Occluder").occluder = null
			n.queue_redraw()
		"lure":
			n._told = bool(st.told)
			if bool(st.done):
				n._done = true
				n._retract = 1.0
				n._light.enabled = false
				n._buzz.stop()
		"thing_lesson":
			if bool(st.done):
				n.outcome = str(st.outcome)
				n.step = n.Step.DONE
				n.visible = false
				n.set_physics_process(false)
		"camcorder":
			# THE TAPE plays once: after a reload it's just a dead prop.
			if bool(st.get("watched", false)):
				n.set_dead()
		"cctv_figure":
			n._trip_seen = int(st.trip_seen)
			n._checks_this_trip = int(st.checks)
			n.visible = bool(st.visible)
			n.position = _vec(st.pos)
			n._pose = str(st.pose)
			n.queue_redraw()


func _apply_thing(t, st: Dictionary) -> void:
	if t == null or st.is_empty():
		return
	var state: int = int(st.state)
	var active: bool = bool(st.active)
	t.stalking = bool(st.get("stalking", false))
	GameState.thing_stalking = t.stalking
	GameState.long_creak = int(st.get("long_creak", GameState.long_creak))
	t.relocate(_vec(st.pos), active, maxf(float(st.wake_left), 0.01) if active else 0.0, bool(st.wake_chase))
	t._spawn = _vec(st.spawn)
	t._anger = int(st.anger)
	t._seen_once = bool(st.seen_once)
	t._flickered = bool(st.flickered)
	t.chase_speed = float(st.chase_speed)
	t._set_last_known(_vec(st.last_known))
	if state == WedgedThing.State.DORMANT:
		return                                       # asleep (or waking on its timer)
	# Awake: straight into what it was doing (hunting comes back as a chase).
	t._active = true
	t._wake_left = 0.0
	t._wake_chase = false
	t._nudge_left = randf_range(t.nudge_min, t.nudge_max)
	match state:
		WedgedThing.State.PATROL:
			t._enter(WedgedThing.State.PATROL)
			t._pick_patrol_point(false)
		WedgedThing.State.SEARCH:
			t._enter(WedgedThing.State.SEARCH)
			t._sniffing = false
			t._sniff_time = 0.0
		_:
			t._enter(WedgedThing.State.CHASE)
			t._unseen = 0.0
			if GameState.player != null:
				t._set_last_known(GameState.player.global_position)
