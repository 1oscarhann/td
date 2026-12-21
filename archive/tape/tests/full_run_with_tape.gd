extends SceneTree
## Phase 5: plays the WHOLE route headless, like a careful player, and reports
## the pacing: time to finish, time between real encounters, false alarms,
## deaths. Real inputs for moving, crouching, running, stairs and E; the torch
## aim is steered by script (no mouse). Run with --fixed-fps 30.
##
## How it plays:
##  - walks; crouches under low ceilings; holds E on jobs, boards, levers
##  - lights Ceiling Arms (above) and floor grates (below) when it gets close,
##    and holds the light on a Cable that grabs it
##  - zone 3+: torch off by default. The Wedged Thing:
##      patrolling and close ahead -> crouch, stay still, let it pass over
##      noticed / hunting -> run back the way it came, then crouch in the dark
##    It never uses knowledge a player couldn't get by listening, except
##    where the Thing is (a player hears that).
##  - if it dies 4 times in one section it gives up sneaking there and turns the
##    Thing harmless for that section ("ghost"), and says so in the report.
## START=act0 (default) | z3a | z3b | z4 to start later (for quick checks).

var main; var player; var level; var gs
var t := 0.0
var phase := ""
var step_t := 0.0
var start_under := -1.0
var deaths := {}
var ghosted := []
var events := []
var enc_snapshot: Array = []
var fa_snapshot := 0
var zone_times := {}
var hide_t := 0.0
var finished := false
var ending_t := -1.0
var target_x := 0.0
var trip_target := 0
var down_x := 0.0
var mode := "go"            # go / hide / flee / wait
var flee_dir := -1.0
var light_target = null     # Vector2 world point the torch should be on, or null
var arm_watch = null

func ev(s: String) -> void:
	var px := int(player.global_position.x) if is_instance_valid(player) else -1
	var line := "EV t=%.1f x=%d z=%d %s" % [t, px, gs.zone, s]
	events.append(line)
	print(line)

func _initialize() -> void:
	seed(11)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main); current_scene = main
	player = main.get_node("Player"); level = main.get_node("Level"); gs = root.get_node("GameState")
	gs.encounter.connect(func(k): ev("ENCOUNTER " + k))
	gs.player_caught.connect(_on_caught)
	gs.zone_changed.connect(func(z): ev("ZONE -> %d" % z); zone_times[z] = t)
	root.get_node("Narrator").line_started.connect(func(_id, text): ev("VOICE " + text))

func _on_caught(by: Node) -> void:
	var sec := _section()
	if gs.zone == 2: _log_z2_catch(by)
	if player.is_hidden and cur_new: new_caught += 1
	door_spot = null
	if player.is_hidden:
		hide_caught += 1
		ev("CAUGHT WHILE HIDDEN in the %s (%s; it noticed: %s; spot seen: %s; holding %s, %.1f s used)" % [player.hiding_spot.kind, by.get("notice_why") if by.get("notice_why") != null else "?", str(by.get("notice_reason")), player.hiding_spot.seen_going_in, player.holding_breath, player.breath_held])
	cur_spot = null; hide_close = false; hide_clear_t = 0.0
	if phase == "up": phase = "route"              # (caught on the way up the stairs)
	if by is WedgedThing: thing_catches += 1
	else: other_catches += 1
	deaths[sec] = int(deaths.get(sec, 0)) + 1
	ev("CAUGHT by %s (deaths in %s: %d)" % [by.name if by else "?", sec, deaths[sec]])
	mode = "go"
	release_all()
	if int(deaths[sec]) >= 4 and not ghosted.has(sec):
		ghosted.append(sec)
		ev("GHOST: %s - the Thing is made harmless here so the run can finish" % sec)

func _section() -> String:
	if gs.zone <= 2: return "z%d" % gs.zone
	if gs.zone == 3: return "z3a" if gs.trips <= 1 else "z3b"
	return "z4"

# ------------------------------------------------------------------ helpers
func release_all() -> void:
	for a in ["move_left", "move_right", "run", "crouch", "interact", "move_up", "move_down"]:
		Input.action_release(a)

func task(id: String):
	for tk in level._tasks:
		if tk.task_id == id: return tk
	return null

func is_a(n: Node, cls_name: String) -> bool:
	return n.get_script() != null and n.get_script().get_global_name() == cls_name

func upstair(trip: int):
	for n in level.get_node("Props").get_children():
		if is_a(n, "Stairs") and n.exit_up and n.trip == trip: return n
	return null

func section_bounds() -> Vector2:
	# The span of open floor around the player (walls end a section).
	var space = player.get_world_2d().direct_space_state
	var y: float = player.global_position.y - 20.0
	var l = space.intersect_ray(PhysicsRayQueryParameters2D.create(Vector2(player.global_position.x, y), Vector2(player.global_position.x - 4000, y), 1))
	var r = space.intersect_ray(PhysicsRayQueryParameters2D.create(Vector2(player.global_position.x, y), Vector2(player.global_position.x + 4000, y), 1))
	return Vector2(l.position.x if not l.is_empty() else -1e9, r.position.x if not r.is_empty() else 1e9)

func ceiling_gap(x: float) -> float:
	var space = player.get_world_2d().direct_space_state
	var from := Vector2(x, player.global_position.y - 4)
	var hit = space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + Vector2(0, -200), 1 | 64))
	return 200.0 if hit.is_empty() else from.y - hit.position.y + 4.0

func walk_to(tx: float, run := false, force_crouch := false) -> bool:
	var px: float = player.global_position.x
	var d := tx - px
	Input.action_release("move_left"); Input.action_release("move_right")
	if absf(d) <= 3.0:
		Input.action_release("crouch"); Input.action_release("run")
		return true
	var low := ceiling_gap(px + signf(d) * 14.0) < 46.0 or ceiling_gap(px) < 46.0
	if low or force_crouch:
		Input.action_press("crouch"); Input.action_release("run")
	else:
		Input.action_release("crouch")
		if run: Input.action_press("run")
		else: Input.action_release("run")
	Input.action_press("move_right" if d > 0 else "move_left")
	return false

func set_torch(on: bool) -> void:
	if player.torch.available and player.torch.is_on != on:
		player.torch.set_on(on)

# ------------------------------------------------------- threats: arms, cables
## Returns true while it's dealing with something (and has set the torch).
func handle_threats(dir: float) -> bool:
	var px: float = player.global_position.x
	# A Cable has your leg: hold the light on its head.
	if player.held:
		var cab = null
		for c in level.get_node("Creatures").get_children():
			if c.has_method("_build_slither") and c.state == 2: cab = c
		if cab != null:
			set_torch(true)
			player.torch.force_aim((cab.to_global(cab._tip) - player.torch.global_position).normalized())
		release_all()
		return true
	# Ceiling Arms and floor grates within reach ahead: light them, then pass.
	for a in level.get_node("Creatures").get_children():
		if not is_a(a, "CeilingArm"):
			continue
		var dx: float = (a.global_position.x - px) * dir
		if dx < -14.0 or dx > 120.0 or absf(a.global_position.y - player.global_position.y) > 220.0:
			continue
		if a.state == 0 and a._cooldown > 0.0:
			continue                                     # just lit: it stays in a while
		if OS.get_environment("LATE_LIGHT") != "" and (a.state == 1 or a.state == 2) \
				and a.length < a.max_length * (0.75 if a.harmless else 0.42):
			release_all()                                # clip mode: let it come out first
			player.torch.force_aim(Vector2(dir, -0.2).normalized())
			return true
		if OS.get_environment("LATE_LIGHT") != "" and a.state == 0:
			continue                                     # clip mode: walk on under it
		set_torch(true)
		var aim_at: Vector2 = a.get_node("Tip").global_position if a.length > 6.0 else a.global_position + Vector2(0, (-8.0 if a.from_floor else 10.0))
		player.torch.force_aim((aim_at - player.torch.global_position).normalized())
		if a.state == 0 or a.state == 3:
			return false                                 # in or going in: keep walking, light on it
		release_all()
		return true                                      # out or scratching: stop and light it
	# Nothing grabbing: look ahead like a player does, and glance at spiders /
	# the odd thing at the vents when they're right there.
	var look := Vector2(1, -0.2).normalized() * dir
	for c in level.get_node("Creatures").get_children():
		if (is_a(c, "LegTip") or is_a(c, "Spider")) and is_instance_valid(c) and c.visible:
			var cdx: float = (c.global_position.x - px) * dir
			if cdx > 30.0 and cdx < 130.0 and absf(c.global_position.y - player.global_position.y) < 120.0:
				look = (c.global_position + Vector2(0, 3) - player.torch.global_position).normalized()
				break
	player.torch.force_aim(look)
	return false

# ----------------------------------------------------------------- the Thing
var quiet_t := 0.0          # after it passes: stay still this long at least
var froze_once := false
var peek_t := 0.0

## The nearest door out of this room that isn't past the Thing (we don't run
## through it to get there). The one we're at counts.
func escape_door(px: float, tx: float):
	var best = null
	for dd in level._back_doors.values():
		# (A door it can't follow through, like the climax's, is the best one.)
		if dd.is_locked() or level.back_door(dd.target) == null:
			continue
		if str(level.section_at(dd.global_position).get("id", "")) != sec_id():
			continue
		var ddx: float = dd.global_position.x - px
		var behind_it: bool = signf(ddx) == signf(tx - px) and absf(ddx) > absf(tx - px) - 16.0
		if absf(ddx) > 24.0 and behind_it:
			continue
		if absf(ddx) > 24.0 and signf(ddx) == signf(tx - px) and absf(tx - px) < 60.0:
			continue                                  # it's between us and that door, close
		if best == null or absf(ddx) < absf(best.global_position.x - px):
			best = dd
	return best


func thing_close() -> float:
	var thing = level.thing
	if thing == null or thing.state == 0 or ghosted.has(_section()):
		return 1e9
	return absf(thing.global_position.x - player.global_position.x)

# ------------------------------------------------------------- hiding spots (phase 4)
var hides := 0
var hide_saved := 0
var hide_caught := 0
var hide_clear_t := 0.0
var e_frames := 0
var cur_spot = null
var hide_cd := 0.0
var hide_close := false
var hide_idle := 0

func near_spot(px: float, thing_x: float, reach := 130.0):
	var best = null
	for sp in root.get_tree().get_nodes_in_group("hiding_spots"):
		if sp.occupied or absf(sp.global_position.y - player.global_position.y) > 30.0:
			continue
		var ds := absf(sp.global_position.x - px)
		if ds > reach:
			continue
		# Not on its side of us, past where it is.
		if signf(sp.global_position.x - px) == signf(thing_x - px) and ds > absf(thing_x - px) - 60.0:
			continue
		if best == null or ds < absf(best.global_position.x - px):
			best = sp
	return best

## The scripted hiding lesson (zone 2), if it's running right now.
func lesson_running():
	for n in root.get_tree().get_nodes_in_group("thing_lesson"):
		if n.is_running(): return n
	return null

var lesson_seen = null
var thing_follows := 0
var chases := 0
var thing_catches := 0
var other_catches := 0
var follow_hides := 0
var _was_following := false

## Inside: hold your breath when it's right there, get out when it's gone.
## `thing`: the Wedged Thing, or the hiding lesson's Thing.
func hidden_logic(thing = null) -> bool:
	if thing == null: thing = level.thing
	var is_lesson: bool = thing != level.thing
	if cur_spot != player.hiding_spot:
		cur_spot = player.hiding_spot; hides += 1; hide_clear_t = 0.0
		door_spot = null
		cur_new = is_new_spot(cur_spot)
		if cur_new: new_hides += 1
		if level.thing.following_door() != null: follow_hides += 1
		Input.action_release("interact")     # still held from getting in: the exit press needs a fresh press
		ev("hiding in the %s (thing %d px away, %s)" % [cur_spot.kind, int(absf(thing.global_position.x - player.global_position.x)), "IT SAW" if cur_spot.seen_going_in else "unseen"])
	var d := absf(thing.global_position.x - player.global_position.x)
	if OS.get_environment("HIDEDBG") != "" and int(t * 30.0) % 10 == 0 and not is_lesson:
		print("  HD t=%.1f d=%d st=%d goal=%d pause=%.1f stop=%.1f sniff=%s hold=%s used=%.1f cd=%.1f breath_r=%.0f tension=%.2f" % [t, int(d), thing.state, int(thing._patrol_goal), thing._patrol_pause, thing._stop_outside, thing._sniffing, player.holding_breath, player.breath_held, player._gasp_cd, lerpf(8.0, 36.0, gs.tension), gs.tension])
	var close: bool = (thing.visible if is_lesson else (thing.state != 0 and thing.following_door() == null)) and d < 46.0
	if close: hide_close = true
	# Hold only when it's within earshot of our breathing (you hear yourself
	# getting louder as you panic): every second of breath counts.
	var earshot: bool = d < lerpf(8.0, 36.0, gs.tension) + 10.0
	if close and earshot and player.breath_held < 3.6 and player._gasp_cd <= 0.0:
		Input.action_press("run")
	else:
		Input.action_release("run")
	var leaving: bool = signf(thing.target_x - thing.global_position.x) != signf(player.global_position.x - thing.global_position.x)
	var gone: bool = thing.state == 0 or (thing.state == 1 and (d > 240.0 or (leaving and d > 110.0)))
	if is_lesson:
		gone = not thing.is_running()
	elif thing.following_door() != null:
		gone = false                                 # it's coming through the door: stay put
	hide_clear_t = hide_clear_t + 1.0 / 30.0 if gone else 0.0
	if hide_clear_t > 2.0:
		Input.action_release("run")
		# A real key event (an action_press from here lands after the physics step).
		var ev_e := InputEventAction.new(); ev_e.action = "interact"; ev_e.pressed = true
		Input.parse_input_event(ev_e)
		e_frames = 2
		if hide_close: hide_saved += 1
		else: hide_idle += 1
		if cur_new:
			if hide_close: new_saved += 1
			else: new_idle += 1
		hide_close = false
		hide_clear_t = 0.0; hide_cd = 10.0
		ev("out of the %s: it went past" % (cur_spot.kind if cur_spot != null else "spot"))
		cur_spot = null
	return true

func handle_thing(dir: float) -> bool:
	var thing = level.thing
	# The flooded section: in the water (or on the Edge) the way out is through
	# the water; the Thing won't follow you in.
	var flw = gs.flood
	if flw != null and flw.in_flood(player.global_position) and (player.depth_class >= 1 or sec_id() == "F1"):
		return false
	var ls = lesson_running()
	if ls != null and lesson_seen == null:
		lesson_seen = ls; ev("HIDING LESSON started (%s)" % ls.debug_line())
	if player.is_hidden:
		return hidden_logic(ls if ls != null else thing)
	if ls != null and sec_id() == str(level.section_at(ls.global_position).get("id", "")):
		# The lesson: taps and the drag, the voice says hide. Into the spot by us.
		var lsp = null
		for sp in root.get_tree().get_nodes_in_group("hiding_spots"):
			if not sp.occupied and absf(sp.global_position.x - player.global_position.x) < 130.0 and absf(sp.global_position.y - player.global_position.y) < 30.0:
				lsp = sp
		set_torch(false)
		if lsp != null and (not ls.visible or absf(ls.global_position.x - player.global_position.x) > 60.0):
			if walk_to(lsp.global_position.x, false, true):
				Input.action_press("interact")
			return true
		release_all(); Input.action_press("crouch")
		return true
	# The Thing went behind a door after us: it comes out in 2-4 s.
	var fd = thing.following_door() if thing != null else null
	# Only a door we just came out of: it's coming after US. (It uses doors on
	# its own too; that's just it arriving.)
	if fd != null and (sec_id() != str(level.section_at(fd.global_position).get("id", "")) \
			or absf(fd.global_position.x - player.global_position.x) > 100.0) and door_spot == null:
		fd = null
	if fd != null and not _was_following:
		thing_follows += 1; ev("THING FOLLOWING through the door (out in %.1f s)" % thing._follow_left)
		if gs.zone == 2: _log_z2_follow(fd)
	_was_following = fd != null
	if fd != null and not ghosted.has(_section()):
		set_torch(false)
		# Through the door, break its line of sight, hide: a spot out of sight
		# of the door we came out of, if there's one in sprinting range.
		var fsp = door_spot if door_spot != null else _door_spot(fd)
		if fsp != null:
			if door_spot == null: ev("door -> sprinting for the %s %d px away (out of sight of the door: %s)" % [fsp.kind, int(absf(fsp.global_position.x - fd.global_position.x)), not _seen_from(fd, fsp)])
			door_spot = fsp
			if walk_to(fsp.global_position.x, true):
				Input.action_press("interact")
			return true
		walk_to(player.global_position.x + signf(player.global_position.x - fd.global_position.x + 0.01) * 200.0, player.stamina > 0.3)
		return true
	# Still on the way to that spot after it's come out: keep going unless it's
	# seen us (folded in the doorway / bent under the beam it can't).
	if door_spot != null:
		if door_spot.occupied or sec_id() != str(level.section_at(door_spot.global_position).get("id", "")) or ghosted.has(_section()):
			door_spot = null
		elif thing != null and thing.state == 3 and not thing.is_ducking() \
				and absf(thing.global_position.x - player.global_position.x) < 40.0:
			ev("it's on us before we got to the %s" % door_spot.kind); door_spot = null
		else:
			set_torch(false)
			if walk_to(door_spot.global_position.x, true):
				Input.action_press("interact")
			return true
	if thing == null or thing.state == 0 or ghosted.has(_section()):
		mode = "go"
		return false
	# A hiding spot close by, and it's coming (unaware, searching, or hunting
	# but lost track of us): get in.
	var tdx: float = thing.global_position.x - player.global_position.x
	hide_cd = maxf(0.0, hide_cd - 1.0 / 30.0)
	var heading_our_way: bool = signf(thing.target_x - thing.global_position.x) == signf(-tdx) or absf(thing.target_x - thing.global_position.x) <= 3.0
	var coming_at_us: bool = (thing.state == 1 and heading_our_way and absf(tdx) < 200.0) or (thing.state == 5 and absf(tdx) < 160.0)
	var lost_us: bool = thing.state == 3 and not thing._perceived
	if (coming_at_us or lost_us) and absf(tdx) > 60.0 and hide_cd <= 0.0:
		var sp = near_spot(player.global_position.x, thing.global_position.x)
		if sp != null:
			set_torch(false)
			if walk_to(sp.global_position.x, false, true):
				Input.action_press("interact")
				if player.is_hidden:
					Input.action_release("interact")
			return true
	var px: float = player.global_position.x
	var d: float = thing.global_position.x - px
	var ad := absf(d)
	match thing.state:
		2, 3:         # noticed / hunting
			if mode != "flee":
				mode = "flee"; froze_once = false; chases += 1
				flee_dir = -signf(d) if ad > 1.0 else -dir
				# Not into a dead end: the nearest door that isn't behind it (the
				# one we're standing at counts: back through it).
				var esc = escape_door(px, thing.global_position.x)
				if esc != null and absf(esc.global_position.x - px) > 4.0:
					flee_dir = signf(esc.global_position.x - px)
				ev("THING HUNTING (%s) at %d px, fleeing %s" % [thing.notice_reason, int(ad), "left" if flee_dir < 0 else "right"])
			# Its lunge wind-up: sprint, now.
			if thing._lunge == 1:
				set_torch(false)
				walk_to(px + flee_dir * 200.0, true)
				return true
			# Any door the way we're running (not just the route's): through it,
			# then hide on the other side before it comes out (stalker rule:
			# it didn't see us go in, so it searches and moves on).
			var best_door = escape_door(px, thing.global_position.x)
			# Right on us and the door's not here: freeze it with the light first.
			if ad < 70.0 and thing._immune_left <= 0.0 and thing.state == 3 \
					and (best_door == null or absf(best_door.global_position.x - px) > 30.0):
				set_torch(true)
				player.torch.force_aim((thing.global_position + Vector2(0, -40) - player.torch.global_position).normalized())
				release_all()
				return true
			if best_door != null:
				set_torch(false)
				if walk_to(best_door.global_position.x, player.stamina > 0.3 or player.exhausted):
					pulse_w()
					if not door_flee: ev("ran for the door %s" % best_door.door_id)
					door_flee = true
				return true
			# The way out: an up-stair in the direction we're running.
			var up = upstair(gs.trips + 1) if gs.trips < 3 else null
			if up != null and signf(up.center_x - px) == flee_dir and absf(up.center_x - px) < 500.0:
				set_torch(false)
				if walk_to(up.center_x, player.stamina > 0.3):
					phase = "up"; trip_target = gs.trips + 1; step_t = 0.0
					ev("ran for the stairs, climbing out")
				return true
			# Close and not immune: light it. It freezes; we run.
			if ad < 120.0 and thing._immune_left <= 0.0 and thing.state == 3:
				set_torch(true)
				player.torch.force_aim((thing.global_position + Vector2(0, -40) - player.torch.global_position).normalized())
				release_all()
				return true
			set_torch(false)
			var b := section_bounds()
			var room := (b.y - px) if flee_dir > 0.0 else (px - b.x)
			if room < 30.0:
				release_all(); Input.action_press("crouch")      # cornered: dark, still, pray
			elif ad > 420.0:
				walk_to(px + flee_dir * 200.0, false, true)       # out of its sight: creep, quiet
			else:
				walk_to(px + flee_dir * 200.0, true)              # sprint (then the jog)
			return true
		4:            # frozen in the light: torch off, RUN
			if not froze_once: froze_once = true; ev("froze it with the torch, running")
			set_torch(false)
			walk_to(px + flee_dir * 200.0, player.stamina > 0.2)
			return true
		5:            # searching: stay dark and still unless it's far
			set_torch(false)
			if ad < 200.0:
				release_all(); Input.action_press("crouch")
				return true
			if mode == "flee": ev("it's searching %d px away, creeping on" % int(ad)); mode = "go"
			return false
		1:            # patrolling
			if mode == "flee":
				ev("lost it, back to sneaking"); mode = "go"
			if ad < 450.0: set_torch(false)
			var ahead := d * dir
			var coming: bool = signf(thing.target_x - thing.global_position.x) == -signf(d) or absf(thing.target_x - thing.global_position.x) < 3.0
			if mode == "hide":
				hide_t += 1.0 / 30.0
				if hide_t > 60.0 and not ghosted.has(_section()):
					ghosted.append(_section()); ev("GHOST: stuck hiding 60 s in %s" % _section())
				# Stay down until it's gone over and away, or well ahead and leaving.
				if OS.get_environment("PEEK") != "" and ahead < -40.0 and ahead > -110.0 and peek_t < 0.7:
					# Clip mode: a quick look at its back as it goes (under 1.5 s, it won't notice).
					peek_t += 1.0 / 30.0
					set_torch(true)
					player.torch.force_aim((thing.global_position + Vector2(0, -50) - player.torch.global_position).normalized())
					release_all(); Input.action_press("crouch")
					return true
				if (ahead < -60.0) or (ahead > 230.0 and not coming):
					ev("it passed (%s), creeping on" % ("over us" if ahead < 0.0 else "away")); mode = "go"; peek_t = 0.0
				else:
					release_all(); Input.action_press("crouch")
					return true
			if ahead > -30.0 and ahead < 200.0:
				if ceiling_gap(px) < 60.0:
					walk_to(px - dir * 60.0, false, true)      # no room under it here: back off, quietly
					return true
				release_all(); Input.action_press("crouch")
				mode = "hide"; hide_t = 0.0; ev("hiding: thing %d px ahead (%s)" % [int(ahead), "coming" if coming else "leaving"])
				return true
	return false

# --------------------------------------------------------------------- main
func _process(delta: float) -> bool:
	t += delta; step_t += delta
	if through_on():
		if _through(delta): return true
		if _through_stage != "": return false    # past the ending: the bot's done driving
	if finished or not is_instance_valid(player):
		if not finished: _report()
		return true
	if gs.encounters.size() != enc_snapshot.size():
		enc_snapshot = gs.encounters.duplicate(true)
	fa_snapshot = maxi(fa_snapshot, gs.false_alarms)
	if level.thing != null and (ghosted.size() > 0 or level.thing.puppet):
		level.thing.puppet = ghosted.has(_section())     # harmless only in a ghosted section
	if t < 0.5: return false
	if phase == "":
		level.descent.ending_started.connect(func():
			ending_t = t
			ev("ENDING STARTED")
			if through_on():
				_through_stage = "ending"; _through_t = 0.0
				release_all()
			elif OS.get_environment("STOP") == "": _report())
		_start(OS.get_environment("START"))
	if player.input_locked:
		release_all()
		return _timeouts()
	if player.torch.available and player.torch._forced_dir == Vector2.ZERO:
		player.torch.force_aim(Vector2(1, -0.2).normalized())
	match phase:
		"jobs":
			var ids := ["shelf", "mop", "fridge"]
			var next = null
			for id in ids:
				if not task(id).done: next = task(id); break
			if next == null:
				phase = "wait_power"; step_t = 0.0
			elif walk_to(next.global_position.x):
				Input.action_press("interact")
		"wait_power":
			Input.action_release("interact")
			if not level.act0.power_on and root.get_node("Narrator").has_played("torch_under_till"):
				phase = "torch"
		"torch":
			if walk_to(task("torch").global_position.x):
				Input.action_press("interact")
				if task("torch").done: Input.action_release("interact"); phase = "stairs"; ev("got the torch")
		"stairs":
			if walk_to(level._main_stairs.center_x): phase = "down"; step_t = 0.0; down_x = player.global_position.x
		"down":
			Input.action_press("move_down")
			if player.global_position.y >= 318.0 and step_t > 2.0:
				Input.action_release("move_down")
				if start_under < 0.0: start_under = t; ev("UNDERGROUND")
				phase = "route"; step_t = 0.0
				ev("down on the landing (trip %d)" % gs.trips)
		"route":
			_route(delta)
		"up":
			Input.action_press("move_up")
			if gs.trips >= trip_target and gs.zone == 1:
				release_all(); ev("TRIP %d: back in the shop" % trip_target)
				phase = "stairs"
	return _timeouts()

func _timeouts() -> bool:
	if OS.get_environment("FLOOD_ONLY") != "" and sec_id() == "C2":
		ev("FLOOD DONE"); _report(); return true
	if OS.get_environment("ZONE2_ONLY") != "" and gs.trips >= 1 and start_under >= 0.0:
		ev("ZONE 2 DONE (%.0f s in zone 2)" % (t - start_under)); _report(); return true
	var stop := float(OS.get_environment("STOP")) if OS.get_environment("STOP") != "" else 0.0
	if stop > 0.0 and t - maxf(start_under, 0.0) > stop:
		ev("STOP (clip done)"); _report(); return true
	if t > 3600.0:
		ev("TIMEOUT phase %s" % phase); _report(); return true
	return false

func bits_clip(which: String) -> bool:
	return which.split(":").size() >= 3

func _start(which: String) -> void:
	if which == "" or which == "act0":
		phase = "jobs"
		return
	if bits_clip(which):
		# Clip: lights out without the power-cut scene (no "torch is under the counter").
		level.act0._cut_started = true
		level.act0.power_on = false
		for pw in root.get_tree().get_nodes_in_group("powered"): pw.set_power(false)
	else:
		level.act0.cut_power()
	player.torch.set_available(true); player.torch.set_on(false, false)
	# START=z3a|z3b|z4, or "trip:zone:x" for a clip anywhere (e.g. 0:2:3700).
	var bits := which.split(":")
	var trip: int = {"z3a": 1, "z3b": 2, "z4": 3}.get(which, 0) if bits.size() < 3 else int(bits[0])
	gs.trips = trip
	if trip > 0:
		var r: Dictionary = level.descent.resume_points[trip]
		player.global_position = r.pos
		gs.set_zone(r.zone); gs.checkpoint = r.pos
		level.thing.relocate(r.thing_pos, r.thing_active, 5.0 if bits.size() < 3 else 0.5)
	if bits.size() >= 3:
		gs.set_zone(int(bits[1]))
		player.global_position = Vector2(float(bits[2]), 320.0)
		gs.checkpoint = player.global_position
		if level.panel.boards_left > 0 and player.global_position.x > level.panel.global_position.x:
			level.panel.boards_left = 0
	player.snap_camera()
	start_under = t
	phase = "route"
	ev("START at %s" % which)

# ------------------------------------------------------------ the route (round 2 phase 3)
# The underground is a network of sections; the bot follows a fixed route per
# trip, like a player who knows the way (including the backtrack to the lever).
# [section it starts in, action, arg]
const ROUTES := {
	0: [["B1", "door", "b1_b2"], ["B2", "door", "b2_b3"], ["B3", "panel"], ["Z2-1", "ladder_up"],
		["Z2-2", "look", 3], ["Z2-2", "ladder_down"], ["Z2-1", "door", "z21_z23"], ["Z2-3", "door", "z23_z24"],
		["Z2-4", "door", "z24_z27"], ["Z2-7", "tape"], ["Z2-7", "door", "z27_z24"],
		["Z2-4", "door", "z24_z26"], ["Z2-6", "try_door", "passage_door"], ["Z2-6", "door", "z26_z24"],
		["Z2-4", "door", "z24_z25"], ["Z2-5", "lever", "passage_door"], ["Z2-5", "door", "z25_z24"],
		["Z2-4", "door", "z24_z26"], ["Z2-6", "up", 1]],
	1: [["B1", "deeper"], ["A1", "door", "a1_a2"], ["A2", "door", "a2_a3"], ["A3", "door", "a3_a5"], ["A5", "up", 2]],
	2: [["B1", "deeper"], ["C1", "door", "c1_f1"],
		# The flooded section: in, the Pump Room lever, out through the Channel.
		["F1", "walk_into", "F2"], ["F2", "door", "f2_f3"], ["F3", "lever", "drain_channel"], ["F3", "door", "f3_f2"],
		["F2", "walk_into", "F4"], ["F4", "walk_into", "F5"], ["F5", "door", "f5_c2"],
		["C2", "door", "c2_c3"], ["C3", "door", "c3_c4"],
		["C4", "lever", "timed_door"], ["C4", "up", 3]],
	# Zone 4 (Build 0.5): one continuous body, room to room.
	3: [["B1", "deeper"], ["D1", "walk_into", "D2"], ["D2", "walk_into", "D3"], ["D3", "walk_into", "D4"],
		["D4", "walk_into", "D5"], ["D5", "walk_into", "D6"], ["D6", "end"]],
}
var route_i := 0
var route_trip := -1
var w_frames := 0
var door_wait := 0.0
var look_t := 0.0
var tape_wait := 0.0
var tape_log := []

func _on_tape_closed(sec: float, done: bool) -> void:
	tape_log.append("played %.1f s (%s)" % [sec, "to the end" if done else "stopped"])
	ev("the tape closed at %.1f s%s" % [sec, ", saw the end" if done else ""])
var doors_used := 0
var door_flee := false
var last_step := -1
var prev_sec := ""

func sec_id() -> String:
	return str(level.section_at(player.global_position).get("id", ""))

func cur_step() -> Array:
	var r: Array = ROUTES.get(gs.trips, [])
	return r[route_i] if route_i < r.size() else []

## After a death (or a door), pick the route up from the first step that starts
## in the section we're in.
func resync() -> void:
	var r: Array = ROUTES.get(gs.trips, [])
	var here := sec_id()
	# Forward first (backtracking routes visit a section more than once), then
	# from the start (after a death the checkpoint is behind us).
	var order: Array = range(route_i, r.size()) + range(0, route_i)
	for i in order:
		if r[i][0] == here:
			if route_i != i:
				ev("route: picking up at step %d in %s" % [i, here])
			route_i = i
			return

func lever(id: String):
	for n in level.get_node("Props").get_children():
		if is_a(n, "LeverSwitch") and n.switch_id == id: return n
	return null

func ladder_near():
	var best = null
	for n in level.get_node("Props").get_children():
		if is_a(n, "Stairs") and not n.exit_up and n != level._main_stairs:
			if best == null or absf(n.center_x - player.global_position.x) < absf(best.center_x - player.global_position.x):
				best = n
	return best

func step_x(st: Array) -> float:
	match st[1]:
		"door":
			var dd = level.back_door(st[2])
			return dd.global_position.x if dd != null else 1e9
		"deeper":
			return level.back_door("deeper").global_position.x
		"panel":
			return level.panel.global_position.x - 6.0
		"lever":
			var lv = lever(st[2])
			return lv.global_position.x if lv != null else 1e9
		"walk_into":
			return 1e9            # keep going right until we're in that section
		"try_door":
			var hd = level._doors.get(st[2])
			return hd.global_position.x - 16.0 if hd != null else 1e9
		"tape":
			var cc = level.get("camcorder")
			return cc.global_position.x - 10.0 if cc != null else 1e9
		"up":
			var up = upstair(int(st[2]))
			return up.center_x if up != null else 1e9
		"ladder_up", "ladder_down":
			return ladder_near().center_x
		"look":
			var sec: Dictionary = level.section_at(player.global_position)
			return (float(sec.get("x0", 0)) + float(st[2])) * 16.0
	return 1e9

func pulse_w() -> void:
	Input.action_press("move_up")
	w_frames = 2

var dbg_t := 0.0
func _route(delta: float) -> void:
	# Let go of E a couple of frames after tapping it to leave a hiding spot
	# (even once we're out: held E would put us straight back in).
	if e_frames > 0:
		e_frames -= 1
		if e_frames == 0:
			var ev_r := InputEventAction.new(); ev_r.action = "interact"; ev_r.pressed = false
			Input.parse_input_event(ev_r)
		return
	dbg_t += delta
	if dbg_t > 10.0:
		dbg_t = 0.0
		print("   [bot] t=%.0f step %d %s in %s at (%d,%d) climbing=%s mode=%s thing=%d" % [t, route_i, str(cur_step()), sec_id(), int(player.global_position.x), int(player.global_position.y), player.climbing, mode, level.thing.state])
	if w_frames > 0:
		w_frames -= 1
		if w_frames == 0: Input.action_release("move_up")
		return
	if route_trip != gs.trips:
		route_trip = gs.trips; route_i = 0; resync()
	var st := cur_step()
	if st.is_empty():
		return
	var cur_sec := sec_id()
	if cur_sec != "" and cur_sec != prev_sec and not player.climbing:
		if prev_sec != "": doors_used += 1
		prev_sec = cur_sec
	if st[0] != sec_id() and not player.climbing and st[1] != "panel":
		resync()
		st = cur_step()
	if route_i != last_step:
		last_step = route_i
		release_all()                 # a new step: let go of everything from the last one
	var px: float = player.global_position.x
	var tx := step_x(st)
	var dir := signf(tx - px) if absf(tx - px) > 2.0 else 1.0
	if flood_logic(dir):
		return
	if zone4_logic(dir, delta):
		return
	if handle_threats(dir) or handle_thing(dir):
		return
	if (gs.zone >= 3 or gs.thing_stalking) and not player.held:
		set_torch(thing_close() > 450.0)          # light only while it's far off (it sees a lit torch)
	elif player.torch.available:
		set_torch(true)
	# Timed door open ahead: run for it. The climax: just go.
	var run := false
	for dr in level.get_node("Props").get_children():
		if is_a(dr, "HeavyDoor") and dr.open_seconds > 0.0 and absf(dr.global_position.x - px) < 300.0 and dr.is_open:
			run = true
	if gs.zone == 4 and level.thing.state == 3:
		run = player.stamina > 0.2
	var creep: bool = gs.zone >= 3 and thing_close() < 300.0 and not run
	# The tape's room is a one-off detour: once it's been watched and the
	# aftermath's over, don't go back in there (after a death, the resync
	# picks up the first Z2-4 step: the door into it).
	if st[1] == "door" and st.size() > 2 and st[2] == "z24_z27" and level.get("camcorder") != null \
			and level.camcorder.watched and (level.camcorder.after_step == "done" or level.camcorder.after_step.begins_with("skipped")):
		route_i += 3
		return
	match st[1]:
		"door", "deeper":
			var here := sec_id()
			if walk_to(tx, run, creep):
				door_wait += delta
				if door_wait < 0.05 or door_wait > 2.5:
					door_wait = 0.01 if door_wait > 2.5 else door_wait
					pulse_w()
			else:
				door_wait = 0.0
			if here != st[0] and here != "":
				route_i += 1; door_wait = 0.0; doors_used += 1
				ev("through %s -> %s" % [st[2] if st.size() > 2 else "deeper", here])
		"panel":
			if level.panel.boards_left > 0:
				if walk_to(tx):
					Input.action_press("interact")
					if level.panel.boards_left == 0:
						Input.action_release("interact"); ev("boards off")
			else:
				Input.action_release("interact")
				if walk_to(level.panel.global_position.x + 30.0):
					route_i += 1                     # through the opening
		"lever":
			var lv = lever(st[2])
			if lv == null or lv.is_on:
				route_i += 1
			elif walk_to(tx, false, creep):
				Input.action_press("interact")
				if lv.is_on: Input.action_release("interact"); ev("lever %s pulled" % st[2]); route_i += 1
		"walk_into":
			if sec_id() == st[2]:
				route_i += 1
				ev("waded into %s" % st[2])
			else:
				walk_to(player.global_position.x + 200.0, run, creep and gs.zone != 4)
		"tape":
			# THE TAPE: press play, sit through it (the input's locked, the
			# loop above waits it out), then into the cupboard the moment the
			# REC light comes on; out again once it's been and gone.
			var cc = level.get("camcorder")
			if cc == null or cc.dead:
				route_i += 1
			elif not cc.watched:
				if walk_to(tx):
					tape_wait += delta
					if cc.can_interact():
						var ev_p := InputEventAction.new(); ev_p.action = "interact"; ev_p.pressed = true
						Input.parse_input_event(ev_p)
						e_frames = 2
						ev("pressed play on the tape")
						if not cc.tape_closed.is_connected(_on_tape_closed):
							cc.tape_closed.connect(_on_tape_closed)
					elif tape_wait > 30.0:
						ev("TAPE LOCKED: %s" % cc.last_why); tape_log.append("locked: " + cc.last_why); route_i += 1
			elif cc.after_step == "done" or cc.after_step.begins_with("skipped"):
				if not player.is_hidden:
					var line := "aftermath: %s, caught %d" % [cc.after_step, thing_catches]
					if not tape_log.has(line): tape_log.append(line)
					ev("the tape's aftermath is over (%s)" % cc.after_step); route_i += 1
			elif cc.after_step != "":
				var cup = null
				for sp in root.get_tree().get_nodes_in_group("hiding_spots"):
					if str(level.section_at(sp.global_position).get("id", "")) == "Z2-7": cup = sp
				if cup != null and walk_to(cup.global_position.x):
					if not tape_log.has("hid"): tape_log.append("hid"); ev("REC light on: into the %s" % cup.kind)
					Input.action_press("interact")
		"try_door":
			var hd = level._doors.get(st[2])
			if hd != null and hd.is_open:
				route_i += 1
			elif walk_to(tx):
				ev("the %s is shut: back for the lever" % st[2]); route_i += 1
		"look":
			if walk_to(tx):
				look_t += delta
				if look_t > 2.0:
					look_t = 0.0; route_i += 1
		"ladder_up":
			if player.climbing or walk_to(tx):
				Input.action_press("move_up")
				if not player.climbing and sec_id() != st[0]:
					Input.action_release("move_up"); route_i += 1; ev("up the ladder into %s" % sec_id())
		"ladder_down":
			if player.climbing or walk_to(tx):
				if player.climbing and player.is_on_floor():
					Input.action_release("move_down"); Input.action_press("move_right")
				else:
					Input.action_press("move_down")
				if not player.climbing and sec_id() != st[0]:
					release_all(); route_i += 1; ev("down the ladder into %s" % sec_id())
		"up":
			if walk_to(tx, run, creep):
				phase = "up"; trip_target = int(st[2]); step_t = 0.0
				ev("at the up-stair for trip %d" % trip_target)
		"end":
			walk_to(1e9, run, creep)

func _notification(what: int) -> void:
	pass

# ------------------------------------------------------------ round 2: the flooded section
var fl_enter_t := -1.0
var fl_cross_times := []
var fl_lever_hunts := 0
var fl_lever_pulls := 0
var fl_stuck := 0
var _fl_last_x := 0.0
var _fl_still_t := 0.0
var _fl_pulling := false
var _fl_wc_state := -1
var fl_out_t := -1.0

## In the flooded section: freeze when a ring will reach us within ~0.4 s
## (or the tick says one's coming), move between rings, rest on the shelves
## while it hunts, pull the lever in the gaps. True while it's holding still.
## REACT=0.35: the human-ish player instead (flood_logic_human).
func flood_logic(dir: float) -> bool:
	if OS.get_environment("REACT") != "":
		return flood_logic_human(dir)
	var fl = gs.flood
	var wc = level.get("water_creature")
	if fl == null or wc == null or not fl.in_flood(player.global_position):
		return false
	var sid := sec_id()
	var px: float = player.global_position.x
	if fl_enter_t < 0.0:
		fl_enter_t = t
		ev("FLOOD: entered")
	if sid == "F5" and player.depth_class == 0 and fl_enter_t >= 0.0 and fl_out_t < 0.0:
		fl_out_t = t
		fl_cross_times.append(t - fl_enter_t)
		ev("FLOOD: out on the far side after %.0f s" % (t - fl_enter_t))
	# Stuck? (no progress for 60 s in the flood)
	if absf(px - _fl_last_x) > 24.0:
		_fl_last_x = px
		_fl_still_t = 0.0
	else:
		_fl_still_t += 1.0 / 30.0
		if _fl_still_t > 60.0:
			_fl_still_t = 0.0
			fl_stuck += 1
			ev("FLOOD: STUCK at x %d in %s (%s)" % [int(px), sid, wc.debug_text()])
	# The lever and the hunt it starts.
	var lv = lever("drain_channel")
	var at_lever: bool = lv != null and not lv.is_on and absf(lv.global_position.x - px) < 10.0 and sid == "F3"
	if wc.state != _fl_wc_state:
		if wc.state == 2 and (at_lever or _fl_pulling):
			fl_lever_hunts += 1
			ev("FLOOD: the lever set it hunting")
		_fl_wc_state = wc.state
	set_torch(player.depth_class < 2 and false)
	# A ring about to reach us (or the tick): freeze. On a shelf or dry: no need.
	var exposed: bool = player.depth_class >= 2 or at_lever
	var freeze := false
	# SLOPPY=1: a more human bot: reacts late (0.2 s), misses the tick 40% of
	# the time and doesn't notice 1 ring in 5 at all.
	var sloppy := OS.get_environment("SLOPPY") != ""
	if exposed:
		var pb := str(fl.body_at(px).get("id", ""))
		for r in fl.rings:
			if r.owner != wc or r.reached or r.body != pb:
				continue
			if sloppy and not r.has("seen_by_bot"):
				r["seen_by_bot"] = randf() > 0.2
			if sloppy and not r.seen_by_bot:
				continue
			var ttr: float = (absf(px - float(r.x)) - float(r.radius)) / wc.RING_SPEED
			if ttr >= -0.05 and ttr < (0.2 if sloppy else 0.45):
				freeze = true
		if wc._ticked and wc.body == pb:
			if not sloppy or _tick_heard(wc):
				freeze = true
	if freeze:
		release_all()
		_fl_pulling = false
		return true
	# Hunting us and a shelf is close: get on it and wait.
	if exposed and (wc.state == 2 or wc.state == 4) and not at_lever:
		for fp in [8.5, 21.0, 34.0]:
			var shelf_x: float = (float(_sec("F2").x0) + float(fp)) * 16.0
			if sid == "F2" and absf(shelf_x - px) < 50.0:
				if not walk_to(shelf_x):
					return true
				release_all()
				return true
	if at_lever:
		Input.action_press("interact")
		if not _fl_pulling:
			_fl_pulling = true
			fl_lever_pulls += 1
		return true
	_fl_pulling = false
	return false


var _tick_roll := {}
func _tick_heard(wc) -> bool:
	var key := int(wc._next_ping * 10.0 + wc.x)
	if not _tick_roll.has(key):
		_tick_roll[key] = randf() > 0.4
	return _tick_roll[key]


func _sec(id: String) -> Dictionary:
	for s in level.SECTIONS:
		if s.id == id: return s
	return {}

# ------------------------------------------------------------ round 1: zone 2 fairness
const NEW_SPOTS := [["Z2-3", "pallet"], ["Z2-5", "tarp"], ["Z2-6", "cupboard"]]
var door_spot = null
var cur_new := false
var new_hides := 0
var new_saved := 0
var new_idle := 0
var new_caught := 0
var z2_follows := []
var z2_catches := []

func is_new_spot(sp) -> bool:
	if sp == null: return false
	var sid := str(level.section_at(sp.global_position).get("id", ""))
	for ns in NEW_SPOTS:
		if ns[0] == sid and ns[1] == sp.kind: return true
	return false

## Can the Thing, standing in this doorway (eye ~64 px up), see someone at the spot?
func _seen_from(door, sp) -> bool:
	var space = player.get_world_2d().direct_space_state
	var eye: Vector2 = door.global_position + Vector2(0, -64)
	for ch in [24.0, 12.0]:
		var q := PhysicsRayQueryParameters2D.create(eye, sp.hide_point() + Vector2(0, -ch), 1)
		if space.intersect_ray(q).is_empty(): return true
	return false

## The spot to sprint for after a door: in this room, 20-200 px from the door,
## out of sight of it first, then the nearest.
func _door_spot(door):
	var best = null
	var best_key := 1e9
	for sp in root.get_tree().get_nodes_in_group("hiding_spots"):
		if sp.occupied or absf(sp.global_position.y - door.global_position.y) > 30.0: continue
		if str(level.section_at(sp.global_position).get("id", "")) != str(level.section_at(door.global_position).get("id", "")): continue
		var ds := absf(sp.global_position.x - door.global_position.x)
		if ds < 20.0 or ds > 200.0: continue
		var key := ds + (1000.0 if _seen_from(door, sp) else 0.0)
		if key < best_key:
			best_key = key; best = sp
	return best

## A zone 2 door follow: how long until it's out and can see (it comes out
## folded for 0.9 s), and was there an out-of-sight spot we could reach by then?
func _log_z2_follow(door) -> void:
	var budget: float = level.thing._follow_left + 0.9 - (0.52 if player.input_locked else 0.0)
	var best = null
	var best_need := 1e9
	for sp in root.get_tree().get_nodes_in_group("hiding_spots"):
		if sp.occupied or str(level.section_at(sp.global_position).get("id", "")) != str(level.section_at(door.global_position).get("id", "")): continue
		if _seen_from(door, sp): continue
		var need: float = absf(sp.global_position.x - door.global_position.x) / player.run_speed + 0.3
		if need < best_need:
			best_need = need; best = sp
	z2_follows.append({"t": t, "door": door.door_id, "budget": budget, "spot": best.kind if best != null else "none",
			"need": best_need, "reachable": best != null and best_need <= budget})

func _log_z2_catch(by) -> void:
	var f = null
	for e in z2_follows:
		if t - float(e.t) < 15.0: f = e
	var where := "in the open"
	if player.is_hidden and player.hiding_spot != null:
		where = "HIDDEN in the %s%s" % [player.hiding_spot.kind, " (new)" if cur_new else ""]
	var line := "by %s in %s, %s" % [by.name if by else "?", sec_id(), where]
	if f == null:
		line += "; no door in the last 15 s"
	else:
		line += "; %.1f s after it followed through %s (budget %.1f s): nearest out-of-sight spot %s, %.1f s away -> %s" % [
				t - float(f.t), f.door, float(f.budget), f.spot, float(f.need), "REACHABLE" if f.reachable else "NOT reachable in time"]
	z2_catches.append(line)
	ev("Z2 CATCH " + line)

func _finalize() -> void:
	if not finished:
		_report()

func _report() -> void:
	finished = true
	var enc: Array = enc_snapshot
	print("\n========== FULL RUN REPORT ==========")
	print("time to the ending: %s" % ("%.0f s (%.1f min)" % [ending_t, ending_t / 60.0] if ending_t > 0.0 else "not reached"))
	print("underground from %.0f s" % start_under)
	var gaps := []
	var prev := start_under
	for e in enc:
		var g: float = float(e.t) - prev
		print("  %-9s at %6.0f s  (gap %5.0f s)" % [e.kind, float(e.t), g])
		if float(e.t) >= start_under: gaps.append(g)
		prev = float(e.t)
	var sum := 0.0
	for g in gaps: sum += float(g)
	print("real encounters: %d, average gap %.0f s" % [enc.size(), sum / maxf(1.0, float(gaps.size()))])
	print("false alarms: %d (%.1fx the real encounters)" % [fa_snapshot, float(fa_snapshot) / maxf(1.0, float(enc.size()))])
	print("deaths: %s   ghosted sections: %s" % [str(deaths), str(ghosted)])
	if level.get("camcorder") != null:
		print("the tape: %s  [%s]" % ["; ".join(tape_log) if not tape_log.is_empty() else "never reached", level.camcorder.debug_line().replace("\n", " ")])
	print("zone entry times: %s" % str(zone_times))
	print("section changes (doors, ladders, the panel, trips): %d" % doors_used)
	print("hiding spots used: %d  -> it came within 46 px and went past: %d, it never came close: %d, caught while hidden: %d" % [hides, hide_saved, hide_idle, hide_caught])
	var th = level.thing
	print("STALKER: chased %d times, caught by it %d times (other deaths %d); lunges %d; screams %d; post-chase silences %d" % [chases, thing_catches, other_catches, th.lunges, th.screams, level.pacing.silences])
	print("STALKER doors: it followed you through a door %d times (came out after you %d), its door uses %d, ladders %d; hid before it came out: %d" % [th.follows, thing_follows, th.doors_used, th.ladders_used, follow_hides])
	print("the hiding lesson: %s" % (lesson_seen.debug_line() if lesson_seen != null else "never started"))
	var reach_n := 0
	for e in z2_follows:
		if e.reachable: reach_n += 1
	var wcd = level.get("water_creature")
	var avg := 0.0
	for c in fl_cross_times: avg += float(c)
	print("FLOOD: deaths in the water %d; crossings %d, average %.0f s %s; the lever: pulls %d, set off a hunt %d times; stuck %d; rings survived %d, caught moving %d, time in the water %.0f s" % [
			gs.flood_deaths, fl_cross_times.size(), avg / maxf(1.0, fl_cross_times.size()), str(fl_cross_times), fl_lever_pulls, fl_lever_hunts, fl_stuck,
			gs.flood_rings_survived, gs.flood_caught_moving, gs.flood_water_time])
	print("ZONE 2: catches %d; door follows %d (an out-of-sight spot reachable in time: %d); NEW SPOTS: hides %d -> it came close and went past %d, it never came close %d, caught in them %d" % [
			z2_catches.size(), z2_follows.size(), reach_n, new_hides, new_saved, new_idle, new_caught])
	for c in z2_catches: print("  ZONE 2 CATCH: " + c)
	if OS.get_environment("REACT") != "": hu_report()


# ------------------------------------------------------------ the water, played like a person
# REACT=0.35 (seconds). What a player can know, and when:
#  - a ring is SEEN once it's on screen and drawn bright enough to read on the
#    black water (alpha >= VIS_ALPHA, the crest's own alpha as water_body draws
#    it); a ring it never saw only exists for it when it arrives.
#  - the creature's tell (the tick before a ping, or the wet click after the
#    fairness pass) is HEARD with a chance that depends on how loud it is.
#  - it reacts REACT s late: every decision (stop, go) is made on what it knew
#    REACT s ago (a delay line), then the player's own deceleration applies.
#  - it stops when a seen ring will reach it within FREEZE_AHEAD s, or for a
#    while after hearing a tell; goes again once the ring has passed.
#  - hunted (it sees the wake / hears the fast clicks): up onto a shelf or out
#    if one is close, else stand still.
const VIS_ALPHA := 0.35
const FREEZE_AHEAD := 1.0
## Attention lapses: 1 ring in 10 it isn't looking at until it's within
## LAPSE_NEAR px; and how early it stops varies ring to ring (0.6-1.2 s).
const LAPSE := 0.1
const LAPSE_NEAR := 70.0
var hu_buf: Array = []                 # [t, freeze?]
var hu_tell_t := -100.0
var hu_tell_key := -1
var hu_last_pass_t := -100.0
var hu_detect: Array = []              # detections (a ring found it moving)
var hu_deaths: Array = []              # one line per death in the water
var hu_water_deaths := 0
var hu_connected := false
var hu_cp_t := 0.0                     # when it last reached a checkpoint (logging only)
var hu_prev_ticked := false

func _hu_connect(wc) -> void:
	if hu_connected: return
	hu_connected = true
	hu_cp_t = t
	gs.checkpoint_reached.connect(func(_p): hu_cp_t = t)
	if OS.get_environment("WATER_DEBUG") != "":
		wc.pinged.connect(func(x): ev("PING at x=%d (%s, %s) you at x=%d (%s, depth %d) -> %d px" % [int(x), wc.body,
				["drift", "susp", "alert", "strike", "losing"][wc.state], int(player.global_position.x), str(gs.flood.body_at(player.global_position.x).get("id", "-")), player.depth_class, int(absf(x - player.global_position.x))]))
	wc.ring_reached_player.connect(func(moving: bool): _hu_ring(wc, moving))
	gs.player_caught.connect(func(by):
		if by != null and by.get_script() != null and str(by.get_script().resource_path).ends_with("water_creature.gd"):
			hu_water_deaths += 1
			var last: Dictionary = hu_detect[-1] if not hu_detect.is_empty() else {"cause": "no detection logged", "t": t}
			var line := "death %d at t=%.0f x=%d (%s): %s; grabbed %.1f s after that detection (%s); progress lost since the last checkpoint: %.0f s" % [hu_water_deaths, t,
					int(player.global_position.x), sec_id(), last.cause, t - float(last.t), str(by.get("notice_why")), t - hu_cp_t]
			hu_deaths.append(line)
			ev("WATER DEATH " + line)
			if hu_water_deaths >= 12:
				ev("FLOOD: GAVE UP after 12 deaths in the water"); _report(); finished = true)

func _hu_ring(wc, moving: bool) -> void:
	var fl = gs.flood
	var px: float = player.global_position.x
	var r = null
	for rr in fl.rings:
		if rr.owner == wc and rr.reached and absf(absf(px - float(rr.x)) - float(rr.radius)) < 8.0:
			r = rr
	var since_pass := t - hu_last_pass_t
	hu_last_pass_t = t
	if not moving:
		return
	var spawn_d: float = absf(px - float(r.x)) if r != null else -1.0
	var travel: float = spawn_d / float(wc.RING_SPEED) if r != null else -1.0
	var seen_t: float = float(r.get("bot_seen_t", -1.0)) if r != null else -1.0
	var speed := absf(player.velocity.x)
	var cause := ""
	if player.interacting and wc.lever_pulling:
		cause = "lever: hauling on the lever when the ring came"
	elif speed < 20.0:
		cause = "drift: barely moving (%.0f px/s, over the %.0f threshold)" % [speed, wc.MOVE_THRESHOLD]
	elif r != null and travel < REACT() + 0.15:
		cause = "ping timing: it pinged %.0f px away, the ring took %.2f s (no time to stop)" % [spawn_d, travel]
	elif since_pass < 1.5:
		cause = "back-to-back rings: %.1f s after the last one" % since_pass
	elif r != null and seen_t < 0.0 and t - hu_tell_t > 2.0:
		cause = "couldn't see the ring (too faint on the black water by the time it came; no tell heard)"
	elif seen_t >= 0.0 and t - seen_t < REACT() + 0.2:
		cause = "saw the ring too late (%.2f s before it hit)" % (t - seen_t)
	else:
		cause = "out of position / reacted but still moving (%.0f px/s)" % speed
	var st_names := ["drifting", "suspicious", "hunting", "strike", "losing"]
	cause += " [it was %s, %d px away]" % [st_names[wc.state], int(absf(wc.x - px))]
	hu_detect.append({"t": t, "cause": cause})
	ev("WATER DETECTED " + cause)

func REACT() -> float:
	return float(OS.get_environment("REACT")) if OS.get_environment("REACT") != "" else 0.35

func flood_logic_human(dir: float) -> bool:
	var fl = gs.flood
	var wc = level.get("water_creature")
	if fl == null or wc == null or not fl.in_flood(player.global_position):
		return false
	_hu_connect(wc)
	var sid := sec_id()
	var px: float = player.global_position.x
	if fl_enter_t < 0.0:
		fl_enter_t = t
		ev("FLOOD: entered")
	if sid == "F5" and player.depth_class == 0 and fl_enter_t >= 0.0 and fl_out_t < 0.0:
		fl_out_t = t
		fl_cross_times.append(t - fl_enter_t)
		ev("FLOOD: out on the far side after %.0f s" % (t - fl_enter_t))
	if absf(px - _fl_last_x) > 24.0:
		_fl_last_x = px; _fl_still_t = 0.0
	else:
		_fl_still_t += 1.0 / 30.0
		if _fl_still_t > 60.0:
			_fl_still_t = 0.0; fl_stuck += 1
			ev("FLOOD: STUCK at x %d in %s (%s)" % [int(px), sid, wc.debug_text()])
	var lv = lever("drain_channel")
	var at_lever: bool = lv != null and not lv.is_on and absf(lv.global_position.x - px) < 10.0 and sid == "F3"
	set_torch(false)
	var exposed: bool = player.depth_class >= 2 or at_lever
	var pb := str(fl.body_at(px).get("id", ""))
	# --- what it knows now
	var tell_now: bool = bool(wc._ticked)
	if tell_now and not hu_prev_ticked and wc.body == pb:
		var loud: float = float(wc.get("TELL_HEARD")) if wc.get("TELL_HEARD") != null else 0.6
		if randf() < loud:
			hu_tell_t = t
	hu_prev_ticked = tell_now
	var threat := false
	var seen_since_tell := false
	for r in fl.rings:
		if r.owner != wc or r.body != pb:
			continue
		var d := absf(px - float(r.x))
		var front := float(r.radius)
		if front > d + 6.0:
			continue                                   # already past us
		var a := float(r.alpha)
		var on_screen := absf(d - front) < 300.0
		if not r.has("bot_lapse"):
			r["bot_lapse"] = randf() < (float(OS.get_environment("LAPSE")) if OS.get_environment("LAPSE") != "" else LAPSE)
			r["bot_ahead"] = randf_range(0.6, 1.2)
		if bool(r.bot_lapse) and d - front > LAPSE_NEAR:
			on_screen = false                          # (wasn't looking that way)
		if not r.has("bot_seen_t") and on_screen and a >= VIS_ALPHA:
			r["bot_seen_t"] = t
		if r.has("bot_seen_t") and float(r.bot_seen_t) >= hu_tell_t:
			seen_since_tell = true
		if r.has("bot_seen_t") and (d - front) / float(wc.RING_SPEED) < float(r.bot_ahead):
			threat = true
	# A click it heard close by (it can tell a close click from a far one):
	# stop until the ring shows. A far click: keep going, watch for the ring.
	if t - hu_tell_t < 1.5 and not seen_since_tell and absf(float(wc.x) - px) < 200.0:
		threat = true
	# Hunted: the wake and the fast clicks are obvious.
	var hunted: bool = wc.state == 2 and wc.body == pb
	hu_buf.append([t, threat])
	var want := false
	while hu_buf.size() > 1 and float(hu_buf[1][0]) <= t - REACT():
		hu_buf.pop_front()
	if not hu_buf.is_empty() and float(hu_buf[0][0]) <= t - REACT():
		want = bool(hu_buf[0][1])
	if not exposed:
		want = false
	if want:
		release_all()
		_fl_pulling = false
		return true
	if exposed and hunted:
		# Found: it surfaced. Get out: the nearest dry spot or shelf (it saw
		# where it came up, so: away from it if there's a choice), moving
		# between rings.
		var best := 1e9
		var best_x := px
		var row := int((player.global_position.y - 8.0) / 16.0)
		for k in range(-420, 421, 6):
			var sx := px + float(k)
			# Where you'd stand there: the floor, or the top of a step up.
			var fy: float = wc.stand_y(sx, row) if wc.has_method("stand_y") else INF
			if not wc.has_method("stand_y"):
				for up in 4:
					if level._is_open(int(sx / 16.0), row - up):
						fy = level._floor_y(Vector2i(int(sx / 16.0), row - up)); break
			if fy < INF and fl.depth_class(Vector2(sx, fy - 1.0)) <= 1:
				var cost := absf(float(k)) + (80.0 if signf(float(k)) == signf(float(wc.x) - px) else 0.0)
				if cost < best:
					best = cost; best_x = sx
		if absf(best_x - px) > 3.0:
			walk_to(best_x); return true
		release_all(); return true
	if at_lever:
		Input.action_press("interact")
		if not _fl_pulling:
			_fl_pulling = true; fl_lever_pulls += 1
		return true
	_fl_pulling = false
	return false

func hu_report() -> void:
	print("HUMAN WATER: deaths %d (react %.2f s)" % [hu_water_deaths, REACT()])
	for d in hu_deaths: print("  " + d)
	print("  detections %d (a ring found it moving)" % hu_detect.size())


# ------------------------------------------------------------------ zone 4 (Build 0.5)
var z4_glance := 0.0       # looking back at the Thing (freezes it) for this long
var z4_glance_cd := 0.0
var z4_close_t := 0.0
var z4_log := {}

## The Squeeze with the Thing behind you: what a player does. Light ahead (the
## folds pull back from the beam) and keep going; when it's close, turn the
## light on it (it freezes for a second), then on again. Never crawl if you
## can help it. The rest of zone 4 uses the normal logic.
func zone4_logic(dir: float, delta: float) -> bool:
	if gs.zone != 4 or level.get("zone4") == null or level.zone4.life == null:
		return false
	var life = level.zone4.life
	var room: String = level.zone4.room_at(player.global_position)
	if not z4_log.has(room):
		z4_log[room] = t
		ev("ZONE 4 ROOM %s" % room)
	if room != "D5":
		return false
	var thing = level.thing
	var hunting: bool = thing != null and thing.state in [2, 3, 4]
	set_torch(true)
	z4_glance_cd = maxf(0.0, z4_glance_cd - delta)
	var px: float = player.global_position.x
	var tdist: float = absf(thing.global_position.x - px) if hunting else 1e9
	if int(t * 2.0) != int((t - delta) * 2.0):
		print("   [z4] t=%.1f px %d thing x %d state %d relentless %s dist %d stamina %.2f run %s folds %s" % [t, int(px), int(thing.global_position.x), thing.state, thing.relentless, int(absf(thing.global_position.x - px)), player.stamina, Input.is_action_pressed("run"), life._folds.map(func(f): return int(f.clear))])
	if z4_glance > 0.0:
		z4_glance -= delta
		player.torch.force_aim((thing.global_position + Vector2(0, -20) - player.torch.global_position).normalized())
		walk_to(px + 200.0 * dir, false, false)
		return true
	# Human-ish: Z4_REACT s after it's within 90 px; Z4_NOGLANCE never looks.
	var react := float(OS.get_environment("Z4_REACT")) if OS.get_environment("Z4_REACT") != "" else 0.0
	if hunting and tdist < 90.0 and thing.state != 4:
		z4_close_t += delta
	else:
		z4_close_t = 0.0
	if hunting and tdist < 90.0 and z4_close_t >= react and z4_glance_cd <= 0.0 and thing.state != 4 \
			and OS.get_environment("Z4_NOGLANCE") == "":
		z4_glance = 0.35; z4_glance_cd = 1.6
		ev("D5: glance back at it (%.0f px)" % tdist)
		return true
	# Light the nearest fold ahead that's come down.
	var aim := Vector2(dir, -0.2).normalized()
	for f in life._folds:
		var fx: float = (f.x0 + f.x1) * 0.5
		if (f.x1 - px) * dir > 0.0 and (f.x0 - px) * dir < 170.0 and f.clear < f.full - 6.0:
			var tgt := Vector2(clampf(px + dir * 60.0, f.x0 + 6.0, f.x1 - 6.0), f.floor_y - f.clear - 3.0)
			aim = (tgt - player.torch.global_position).normalized()
			break
	player.torch.force_aim(aim)
	walk_to(px + 200.0 * dir, hunting and player.stamina > 0.2, false)
	if route_i < ROUTES[3].size() and sec_id() == "D6":
		route_i = ROUTES[3].size() - 1
	return true


# ------------------------------------------------------------ THROUGH=1: past the ending
# Build 0.5 part 9. START=z4 THROUGH=1: the bot plays zone 4 D1 to D6, then
# keeps going through the ending, the credits (watched, then skipped once
# they unlock), the title (renamed, the torch on the step), "continue" (zone 4
# room 5) and "new shift". Prints Z4_BOT_TEST PASS/FAIL. Puts the settings back.
var _through_stage := ""
var _through_t := 0.0
var _through_fails := 0
var _rooms_seen := {}
var _room_last := ""
var _through_saved := {}
var _esc_sent := false
var _jumped := false

func through_on() -> bool:
	return OS.get_environment("THROUGH") != ""

func tcheck(ok: bool, what: String, extra := "") -> void:
	print(("PASS " if ok else "FAIL ") + what + ("  " + extra if extra != "" else ""))
	if not ok: _through_fails += 1

func _through(delta: float) -> bool:
	var st = root.get_node("Settings")
	if _through_saved.is_empty():
		_through_saved = {"finished": st.finished, "seen": st.credits_seen}
		st.finished = false
		st.credits_seen = false
	_through_t += delta
	match _through_stage:
		"":
			if is_instance_valid(player) and level != null and gs.zone == 4:
				var r := sec_id()
				if r.begins_with("D") and r != _room_last:
					_rooms_seen[r] = t
					_room_last = r
					ev("ROOM " + r)
			if t > 1500.0:
				tcheck(false, "the bot reached the ending (softlock?)", "stuck in %s" % _room_last)
				return _through_end()
			return false                        # the bot plays on
		"ending":
			var cs = current_scene
			if cs != null and String(cs.scene_file_path) == "res://scenes/title/credits.tscn":
				ev("CREDITS")
				var rooms := _rooms_seen.keys(); rooms.sort()
				tcheck(rooms == ["D1", "D2", "D3", "D4", "D5", "D6"], "the bot played every zone 4 room", str(_rooms_seen))
				tcheck(_through_t > 23.0 and _through_t < 28.0, "the ending ran its 25 s, then the credits", "%.1f s" % _through_t)
				tcheck(st.finished, "finished, saved")
				tcheck(cs._locked, "the credits: locked the first time")
				_through_stage = "credits"; _through_t = 0.0
			elif _through_t > 40.0:
				tcheck(false, "the ending reached the credits", "%.1f s" % _through_t)
				return _through_end()
			return false
		"credits":
			var cs = current_scene
			if _through_t < 1.0:
				return false
			if not _esc_sent:
				_esc_sent = true
				for down in [true, false]:
					var ev_k := InputEventKey.new(); ev_k.keycode = KEY_ESCAPE; ev_k.physical_keycode = KEY_ESCAPE; ev_k.pressed = down
					Input.parse_input_event(ev_k)
				return false
			if _through_t < 2.0:
				return false
			if cs != null and cs.has_method("leave") and cs._locked and not _jumped:
				_jumped = true
				tcheck(String(current_scene.scene_file_path) == "res://scenes/title/credits.tscn", "a key didn't skip them")
				# Watch them: jump to just before the end of the credits proper.
				cs.text_label.position.y = -cs.text_label.size.y - 80.0 + 300.0 + 30.0
			if cs != null and cs.has_method("leave") and not cs._locked:
				tcheck(st.credits_seen, "the credits proper watched: seen, now skippable")
				cs.leave()
				_through_stage = "title"; _through_t = 0.0
			elif _through_t > 30.0:
				tcheck(false, "the credits unlocked")
				return _through_end()
			return false
		"title":
			var cs = current_scene
			if cs != null and String(cs.scene_file_path) == "res://scenes/title/title.tscn" and _through_t > 1.5:
				tcheck(root.title == "it's warm in here", "the window: \"it's warm in here\"", root.title)
				tcheck(cs.get_node_or_null("Worker") == null and cs.get_node_or_null("LeftTorchBeam") != null, "the title: no worker, his torch on the step")
				root.get_node("SaveStates").continue_game()
				_through_stage = "continue"; _through_t = 0.0
			elif _through_t > 10.0:
				tcheck(false, "back to the title")
				return _through_end()
			return false
		"continue":
			if _through_t > 2.0:
				var p = gs.player
				var x: float = p.global_position.x if p != null else -1.0
				tcheck(x >= 1502 * 16 and x < 1586 * 16, "continue: zone 4 room 5", "x %.0f" % x)
				root.get_node("SaveStates").new_game()
				_through_stage = "new"; _through_t = 0.0
			return false
		"new":
			if _through_t > 2.0:
				var p = gs.player
				tcheck(p != null and p.global_position.x < 2000.0 and gs.zone <= 1, "new shift: from the start", "zone %d" % gs.zone)
				tcheck(st.finished and root.title == "it's warm in here", "still finished")
				return _through_end()
			return false
	return false

func _through_end() -> bool:
	var st = root.get_node("Settings")
	st.finished = _through_saved.get("finished", false)
	st.credits_seen = _through_saved.get("seen", false)
	st.save_settings()
	st.apply_window_title()
	root.get_node("SaveStates").delete_save()
	print("deaths: %s   ghosted: %s" % [str(deaths), str(ghosted)])
	print("Z4_BOT_TEST " + ("PASS" if _through_fails == 0 else "FAIL (%d)" % _through_fails))
	finished = true
	quit(1 if _through_fails > 0 else 0)
	return true
