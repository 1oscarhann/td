extends Node2D
## Main: wires the level, the player and the UI together, and runs the
## death / respawn and ending sequences.
##
## Death (open question in the doc): checkpoint restart. Cut to black the
## instant it has you, the caught sting, then two full seconds of total silence
## in the black. No gore. Back at the last checkpoint, creatures reset.

const START_LINE_DELAY := 0.8
## The sting plays out over the black, then this much silence.
const DEATH_STING_TIME := 2.2
const DEATH_SILENCE := 2.0

@onready var level = $Level
@onready var player: Player = $Player
@onready var ui = $UI

var _dying := false


func _ready() -> void:
	AudioDirector.silence_all(false)        # (the ending's last second mutes everything)
	var loading := SaveStates.is_loading()      # (a continue: no opening line)
	GameState.reset_run()
	Narrator.reset()
	# The level read GameState.zone in its own _ready (before this reset), so
	# re-apply: matters when the ending reloads the scene from a deeper zone.
	level._apply_zone(GameState.zone, true)
	GameState.player = player
	GameState.torch = player.torch
	player.global_position = level.player_start
	GameState.checkpoint = level.player_start
	level.apply_camera_limits(player.camera)
	player.snap_camera()
	# Act 0: the torch is under the counter until the power goes.
	player.torch.set_available(false)
	# The CCTV figure lives on visibility layer 2: only the CCTV feeds draw it.
	get_viewport().set_canvas_cull_mask_bit(1, false)
	var cctv: CCTVView = ui.get_node("CCTV")
	cctv.setup(level.cctv_feeds())
	cctv.closed.connect(func(n: int):
		if n == 1:
			Narrator.say("see_nothing"))
	GameState.player_caught.connect(_on_player_caught)
	level.ending_reached.connect(_on_ending_reached)
	# Beta-test savestates (F5/F9/F6): keys the level's nodes, finishes a load.
	SaveStates.register_level(level)
	# Esc: pause menu (Resume / Restart from checkpoint).
	_pause = PAUSE_MENU.new()
	ui.add_child(_pause)
	_pause.restart_requested.connect(restart_from_checkpoint)
	_pause.quit_requested.connect(quit_to_title)
	level.descent.ending_started.connect(func(): _ending = true)

	ui.fade_to(0.0, 2.0)
	await get_tree().create_timer(START_LINE_DELAY, false).timeout
	if not loading and not _ending:
		Narrator.say("alone_tonight")


const DEBUG_GIZMOS := preload("res://scenes/ui/debug_gizmos.gd")
const PAUSE_MENU := preload("res://scenes/ui/pause_menu.gd")
var _gizmos: Node2D = null
var _pacing_debug := false
var _pause: Control = null
var _ending := false


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode == KEY_F3:
			GameState.debug = not GameState.debug
			ui.set_debug(GameState.debug)
			if GameState.debug and _gizmos == null:
				_gizmos = DEBUG_GIZMOS.new()
				_gizmos.level = level
				level.add_child(_gizmos)
		elif GameState.debug and debug_jumps_allowed() and key.keycode >= KEY_1 and key.keycode <= KEY_7:
			# F3 on, debug builds only: 1-6 jump to the zone 4 rooms, 7 to the ending.
			debug_jump(int(key.keycode - KEY_0))
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_F4:
			_pacing_debug = not _pacing_debug
			ui.set_pacing_debug(_pacing_debug)
		elif event.is_action_pressed("pause"):
			# (The CCTV screen uses Esc to close itself.)
			var cctv: CCTVView = ui.get_node("CCTV")
			var tape_on: bool = level.get("camcorder") != null and is_instance_valid(level.camcorder) and level.camcorder.is_playing()
			if not cctv.is_open and not tape_on and not _ending and _pause != null and not _pause.is_open():
				_pause.open()
				get_viewport().set_input_as_handled()


## The debug jumps only exist in debug builds (the editor, debug exports):
## a release export (OS.is_debug_build() false) never has them.
static func debug_jumps_allowed() -> bool:
	return OS.is_debug_build()


## The zone 4 rooms, in order (the zone 4 sections, left to right).
func zone4_rooms() -> Array:
	var out := []
	for s: Dictionary in level.SECTIONS:
		if int(s.zone) == 4:
			out.append(s)
	out.sort_custom(func(a, b): return int(a.x0) < int(b.x0))
	return out


## F3 debug: n = 1..6 a zone 4 room (its start), 7 the ending.
func debug_jump(n: int) -> void:
	var rooms := zone4_rooms()
	if rooms.is_empty():
		return
	get_tree().paused = false
	if level.act0.power_on:
		level.act0._cut_started = true
		level.act0.power_on = false
		level.act0.power_changed.emit(false)
		for pw in get_tree().get_nodes_in_group("powered"):
			pw.set_power(false)
	player.torch.set_available(true)
	GameState.trips = maxi(GameState.trips, 3)
	GameState.thing_stalking = true
	level.thing.stalking = true
	var sec: Dictionary = rooms[clampi(n - 1, 0, rooms.size() - 1)]
	var x := (float(sec.x0) + 3.5) * 16.0
	if n >= 7:
		var last: Dictionary = rooms[rooms.size() - 1]
		x = (float(last.x1) - 3.5) * 16.0
	player.stop_climbing()
	player.global_position = Vector2(x, (float(sec.floor) + 1.0) * 16.0 - 2.0)
	player.velocity = Vector2.ZERO
	player.input_locked = false
	GameState.set_zone(4)
	level._apply_zone(4, true)
	GameState.checkpoint = player.global_position
	player.snap_camera()
	level.thing.relocate((rooms[0].x0 - 40) * 16.0 * Vector2(1, 0) + Vector2(0, 320), false)
	_debug_jumped = "jumped to %s" % ("the ending" if n >= 7 else "zone 4 room %d (%s)" % [n, sec.id])
	if n >= 7 and level.has_method("debug_ending"):
		level.debug_ending()


var _debug_jumped := ""


func _process(_delta: float) -> void:
	if GameState.debug:
		ui.set_debug(true, _debug_text())
	if _pacing_debug:
		ui.set_pacing_debug(true, _pacing_text())


func _on_player_caught(_by: Node) -> void:
	if _dying:
		return
	_dying = true
	player.input_locked = true
	ui.cut_to_black()
	AudioDirector.set_world_silent(true)
	AudioDirector.play_ui("caught", -4.0)
	AudioDirector.play_ui("caught_hit", -3.0)
	await get_tree().create_timer(DEATH_STING_TIME + DEATH_SILENCE, false).timeout
	player.respawn(GameState.checkpoint)
	level.reset_creatures()
	level.on_respawn()
	await get_tree().create_timer(0.4, false).timeout
	AudioDirector.set_world_silent(false)
	ui.release_black()
	ui.fade_to(0.0, 1.5)
	player.input_locked = false
	_dying = false


## Pause menu: back to the last checkpoint without dying. The way out of
## anything you're ever stuck in.
func restart_from_checkpoint() -> void:
	if _dying or _ending:
		return
	_dying = true
	player.input_locked = true
	ui.cut_to_black()
	var cctv: CCTVView = ui.get_node("CCTV")
	if cctv.is_open:
		cctv.close()
		player.input_locked = true
	if level.get("camcorder") != null and is_instance_valid(level.camcorder) and level.camcorder.is_playing():
		level.camcorder.abort()
		player.input_locked = true
	# Doors and stairs mid-fade stop where they are (see TestLevel._interrupted).
	level._door_busy = false
	level.descent._busy = false
	await get_tree().create_timer(0.5, false).timeout
	player.respawn(GameState.checkpoint)
	level.reset_creatures()
	level.on_respawn()
	await get_tree().create_timer(0.3, false).timeout
	ui.release_black()
	ui.fade_to(0.0, 1.0)
	player.input_locked = false
	_dying = false


## Pause menu: back to the title. (The game saves itself at every checkpoint;
## "continue" puts you back at the last one.)
func quit_to_title() -> void:
	ui.cut_to_black()
	AudioDirector.set_world_silent(true)
	get_tree().paused = false
	player.input_locked = true
	await get_tree().process_frame
	AudioDirector.set_world_silent(false)
	AudioDirector.hush_drone(0.0)
	get_tree().change_scene_to_file("res://scenes/title/title.tscn")


## End of the slice. The basement doesn't stop: it just goes dark.
func _on_ending_reached() -> void:
	_ending = true
	await get_tree().create_timer(6.0, false).timeout
	player.input_locked = true
	await ui.fade_to(1.0, 3.0).finished
	ui.show_card("it's warm down here")
	await get_tree().create_timer(6.0, false).timeout
	get_tree().reload_current_scene()


func _debug_text() -> String:
	var lines := PackedStringArray()
	# The Thing first, in plain words.
	var thing: WedgedThing = level.thing
	if thing != null and is_instance_valid(thing):
		var d: Dictionary = thing.debug_info()
		var st_col := {"Asleep": "#9a9a9a", "Patrolling": "#e8e8e0", "Noticed you": "#ffa040",
				"Chasing": "#ff4a3a", "Enraged": "#ff2020", "Searching": "#ffd84a", "Frozen (lit)": "#7fd8ff"}
		var knows_col: String = ["#5dff7a", "#ffd84a", "#ff4a3a"][int(d.knows_level)]
		lines.append("[b]THING:[/b] [color=%s]%s[/color]" % [st_col.get(d.state, "#ffffff"), d.state])
		lines.append("[color=%s]KNOWS WHERE YOU ARE: %s[/color]" % [knows_col, d.knows])
		lines.append("WHY: %s" % d.why)
		lines.append("CAN SEE YOU: %s   CAN HEAR YOU: %s   DISTANCE: %d px" % [
				"yes" if d.can_see else "no", "yes" if d.can_hear else "no", int(d.distance)])
		lines.append("NEXT: %s" % d.next)
	# One line each for the other creatures (the nearest of each kind).
	lines.append("[color=#9fb4c8]%s[/color]" % _creature_lines())
	var wl := _water_line()
	if wl != "":
		lines.append(wl)
	lines.append("fps %d  zone %d  stamina %.1f%s   door adrenaline (+15%%): %s" % [Engine.get_frames_per_second(), GameState.zone,
			player.stamina, " EXHAUSTED" if player.exhausted else "",
			"ready" if player.adrenaline_cd <= 0.0 else "in %.0f s" % player.adrenaline_cd])
	lines.append("first door after the lesson, 2 s creak: %s" % ["lesson not done yet", "[color=#ffd84a]armed[/color]", "used"][GameState.long_creak])
	var sec: Dictionary = level.section_at(player.global_position)
	if not sec.is_empty():
		var doors := PackedStringArray()
		for d: BackDoor in level._back_doors.values():
			if level.section_at(d.global_position).get("id", "") == sec.id:
				var to: BackDoor = level.back_door(d.target)
				var where: String = level.section_at(to.global_position).get("id", "?") if to != null else ("sealed" if d.is_locked() else "?")
				if d.door_id == "deeper":
					where = "next zone" if level.descent.can_go_deeper() else "sealed"
				doors.append("%s -> %s%s" % [d.door_id, where, " (tight: it's %.1f s behind you)" % WedgedThing.TIGHT_DOOR if d.tight else ""])
		lines.append("SECTION %s (zone %d)  doors: %s" % [sec.id, int(sec.zone), ", ".join(doors) if doors.size() > 0 else "none"])
	lines.append("torch %s" % ["on" if player.torch.is_on else "off"])
	if level.get("temperature") != null:
		lines.append("[color=#c8b49a]%s[/color]" % level.temperature.debug_line())
	if level.get("zone4") != null and level.zone4.life != null:
		var z4: String = level.zone4.life.debug_line()
		if z4 != "":
			lines.append("[color=#ff9a9a]%s[/color]" % z4)
	if level.get("descent") != null and level.descent.get("ending") != null and is_instance_valid(level.descent.ending):
		lines.append("[color=#ff6a6a]%s[/color]" % level.descent.ending.debug_line())
	if level.get("camcorder") != null and is_instance_valid(level.camcorder) and GameState.zone in [1, 2]:
		lines.append("[color=#a8c8ff]%s[/color]" % level.camcorder.debug_line())
	lines.append("[color=#d8c8a0]%s[/color]" % Narrator.debug_line())
	if SaveStates.ENABLED:
		lines.append("[color=#9fd89f]%s[/color]" % SaveStates.debug_line())
		if debug_jumps_allowed():
			lines.append("[color=#ffb070]ZONE 4 JUMP (debug builds only): 1-%d the rooms, 7 the ending%s[/color]" % [zone4_rooms().size(),
					("   (" + _debug_jumped + ")") if _debug_jumped != "" else ""])
	if player.is_hidden and player.hiding_spot != null:
		var seen: bool = player.hiding_spot.seen_going_in
		lines.append("[color=#7fd8ff]HIDDEN: yes (%s)[/color]   HOLDING BREATH: %s   SAW YOU GO IN: %s   breathing heard within %d px" % [
				player.hiding_spot.kind,
				("%.1f / 4 s" % player.breath_held) if player.holding_breath else ("no (%.1f of 4 s used, refilling)" % player.breath_held if player.breath_held > 0.05 else "no"),
				"[color=#ff4a3a]yes[/color]" if seen else "[color=#5dff7a]no[/color]",
				int(player.hearing_radius())])
	else:
		lines.append("HIDDEN: no")
	if thing != null and is_instance_valid(thing):
		lines.append("[color=#8a8a8a]%s  lit %s %.1fs[/color]" % [thing.debug_text(),
				GameState.is_lit(thing), GameState.get_lit_time(thing)])
	return "\n".join(lines)


## The nearest Ceiling Arm, Cable and Lure, one short line each.
## F3, in the flooded section: the thing under the water and you in it.
func _water_line() -> String:
	var wc = level.get("water_creature")
	var fl = GameState.flood
	if wc == null or fl == null or not fl.in_flood(player.global_position):
		return ""
	var nearest := -1.0
	for r in fl.rings:
		if r.owner == wc:
			var d := absf(player.global_position.x - float(r.x)) - float(r.radius)
			if nearest < 0.0 or (d >= 0.0 and d < nearest): nearest = d
	var sp := absf(player.velocity.x)
	var moving: bool = sp > WaterCreature.MOVE_THRESHOLD or (player.interacting and wc.lever_pulling)
	return "[color=#7fd8ff]WATER: %s\n  next ping in %.1f s   ring: %s   last ring found you: %s\n  you: %s, speed %.0f vs %.0f (%s)%s[/color]" % [
			wc.debug_text(), maxf(0.0, wc._next_ping),
			("%.0f px from you" % nearest) if nearest >= 0.0 else "none coming",
			wc.last_ring_result if wc.last_ring_result != "" else "-",
			fl.depth_name(player.depth_class), sp, WaterCreature.MOVE_THRESHOLD,
			"[color=#ff4a3a]MOVING[/color]" if moving else "[color=#5dff7a]still[/color]",
			("   the Thing: watching from the edge" if level.thing.watching_water else "")]


func _creature_lines() -> String:
	var best := {}
	for c in level.get_node("Creatures").get_children():
		var kind := ""
		if c is CeilingArm:
			kind = "arm"
		elif c is CableCreature:
			kind = "cable"
		elif c is Lure and c.mode != "real":
			kind = "lure"
		if kind == "":
			continue
		var d: float = (c as Node2D).global_position.distance_to(player.global_position)
		if not best.has(kind) or d < float(best[kind][1]):
			best[kind] = [c, d]
	var out := PackedStringArray()
	for ls in get_tree().get_nodes_in_group("thing_lesson"):
		if ls.is_running() or ls.outcome != "":
			out.append(ls.debug_line())
	if best.has("arm"):
		var a: CeilingArm = best.arm[0]
		var words := ["idle", "scratching", "reaching", "retracting"]
		out.append("Ceiling Arm: %s%s (%d px)" % [words[a.state], " [floor]" if a.from_floor else "", int(best.arm[1])])
	if best.has("cable"):
		var cb: CableCreature = best.cable[0]
		var words := ["disguised", "slithering", "HAS YOU", "retreating"]
		var extra := ""
		if cb.state == CableCreature.State.GRAB:
			extra = " escape %d%%, held %.1f s (max %.0f), gap %d px, dragging %.0f px/s" % [int(cb.escape * 100.0), cb._state_time,
					CableCreature.HOLD_MAX, int(absf(cb.gap_position().x - player.global_position.x)), cb.drag_speed]
		out.append("Cable: %s%s (%d px)" % [words[cb.state], extra, int(best.cable[1])])
	if best.has("lure"):
		var l: Lure = best.lure[0]
		out.append("Lure: %s [%s]%s (%d px)" % ["revealed" if l._done else "waiting", l.mode,
				" tell shown" if l._told else "", int(best.lure[1])])
	return "   ".join(out) if out.size() > 0 else "no other creatures nearby"


## F4: the pacing director.
func _pacing_text() -> String:
	var pc: Pacing = level.pacing
	var lines := PackedStringArray()
	if pc == null:
		return "no pacing here"
	var t := pc.tension
	var bar := "|".repeat(int(round(t * 20.0)))
	var col := "#5dff7a" if t < 0.35 else ("#ffd84a" if t < 0.7 else "#ff4a3a")
	lines.append("[b]TENSION:[/b] [color=%s]%.2f %s[/color]" % [col, t, bar])
	var dl: Array = AudioDirector.drone_levels()
	lines.append("DRONES (ObsydianX): low %s, high %s   STINGS: %d%s" % [
			"off" if dl[0] <= -79.0 else "%.0f dB" % dl[0], "off" if dl[1] <= -79.0 else "%.0f dB" % dl[1],
			AudioDirector.stings, " (next in %.0f s)" % dl[2] if dl[2] > 0.0 else ""])
	lines.append("SINCE LAST ENCOUNTER: %.0f s" % pc.seconds_since_encounter())
	var alarm := ""
	if GameState.zone < 1:
		alarm = "off (the shop)"
	elif pc.in_safe:
		alarm = "paused (safe room)"
	elif pc.is_silent():
		alarm = "paused (silence, %.1f s)" % pc._silent_left
	elif pc.seconds_since_encounter() < pc.quiet_after_encounter:
		alarm = "paused (just after an encounter, %.1f s)" % (pc.quiet_after_encounter - pc.seconds_since_encounter())
	elif pc._thing_near(player, 320.0) > 0.0:
		alarm = "paused (the Thing is within 320 px)"
	else:
		alarm = "in %.1f s" % maxf(0.0, pc._alarm_timer)
	lines.append("NEXT FALSE ALARM: %s" % alarm)
	var gap := pc.encounter_gap()
	var which := "glimpses only (eye, silhouette, leg); teaching encounters always fire" if GameState.zone in [1, 2] else "everything"
	if gap <= 0.0:
		lines.append("ENCOUNTER GATE: none in this zone")
	elif pc.encounter_ready("glimpse"):
		lines.append("ENCOUNTER GATE: [color=#5dff7a]open[/color] (gap was %.0f s; gates %s)" % [gap, which])
	else:
		lines.append("ENCOUNTER GATE: [color=#ffd84a]shut, %.0f s left[/color] (gap %.0f s; gates %s)" % [pc.gap_left(), gap, which])
	lines.append("ZONE: %d" % GameState.zone)
	lines.append("DOOR ADRENALINE: %d rush(es) this run (+15%% stamina, once per 10 s)" % player.adrenaline_rushes)
	var cam = level.get("camcorder")
	if cam != null and is_instance_valid(cam):
		var tape_st := "not played"
		if cam.dead:
			tape_st = "watched (a dead prop since the reload)"
		elif cam.is_playing():
			tape_st = "[color=#a8c8ff]PLAYING: everything's on hold (silence), its room barred to the Thing[/color]"
		elif cam.watched:
			tape_st = "watched; after: %s%s" % [cam.after_step if cam.after_step != "" else "waiting for REC",
					" (counted as an encounter)" if cam.after_step in ["creak", "done"] else ""]
		lines.append("THE TAPE: %s" % tape_st)
	if level.get("screams") != null:
		lines.append(level.screams.debug_line())
	var wc = level.get("water_creature")
	if wc != null and GameState.flood != null and GameState.flood.in_flood(player.global_position):
		lines.append("[color=#7fd8ff]THE WATER: %.0f s in it, rings survived %d, caught moving %d, deaths here %d, pressure %.2f%s[/color]" % [
				GameState.flood_water_time, GameState.flood_rings_survived, GameState.flood_caught_moving, GameState.flood_deaths,
				wc.pressure(), ("\n  after the last death: " + level.flood_director.last_shifted) if level.flood_director.last_shifted != "" else ""])
	return "\n".join(lines)
