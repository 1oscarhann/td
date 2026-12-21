class_name WedgedThing
extends Area2D
## The Wedged Thing. Main threat.
##
## LOOK (from the concept art, original design): a tall charcoal body seen from
## the front. One long head-stalk with a single eye near the top and a seam of a
## mouth running down it, spiked bony shoulders, a ribbed chest, a hollow gut,
## two very long arms ending in blades that hang to the floor, and a skirt of ten
## long curved legs splaying out from the pelvis. Too big for the tunnels: in a
## low tunnel it's crammed in, head bent against the ceiling, shoulder spikes
## scraping it, legs splayed wider.
##
## VISIBILITY (stalker rework): ALWAYS visible. In the dark it's the full black
## silhouette with the pale eye, at any distance. Your beam reveals the skin
## and the detail (the root has a Light Only material on the creature mask).
## The eye still glints back at your torch from up to 340 px.
## SIZE: ~70 px standing (1.6x you), hunched to ~56 px in the 64 px tunnels.
## It ducks through doorways: head first, the body folding after it.
## ANIMATION: procedural, in layers (springs, IK legs with a gait, verlet arms,
## acting per state). See the rig section.
##
## BEHAVIOUR (scary phase 2):
##   DORMANT  sleeping / not here yet. Stays dormant until zone 3.
##   PATROL   wanders slowly between points. It does NOT know where you are.
##            It notices you by HEARING (how you move: crouch 32 px, walk 96,
##            run 220, standing still 18, crouched and still: nothing), by
##            noise events (boards, levers),
##            or by your torch held on it for 1.5 s. While lit it holds still.
##   NOTICED  freezes 0.8 s, the sting, the head snaps to you, the screen jolts.
##   CHASE    ~75 px/s at a normal tunnel height (faster than walking, slower
##            than running), scaled by the gap rule. Lit -> FROZEN for 1 s, then
##            it lurches on and ignores the light for a moment.
##            It tracks you while it can hear you or see you (LOS: 48 px in the
##            dark, 420 px if your torch is on). 3 s without either -> SEARCH.
##   SEARCH   goes to where it last had you and sniffs around for 6 s, then
##            back to PATROL.
##   Director: every 60-120 s of patrolling it drifts towards your general area,
##   never your exact position.
##
## DOORS (round 2): it follows you through back-wall doors. If it's hunting you
## (noticed, chasing, frozen) when you go through one in its room, it comes
## through after you 2-4 s later: the door creaks open behind you, then its
## taps. Not through a door that's locked on your side, the climax's far door,
## or up a ladder (it doesn't fit). On the other side it's still chasing; if it
## has lost you it searches that room (and pulls you out of a hiding spot only
## if it saw you go in, as anywhere).
##
## HIDING: its body sits high on the leg skirt. Crouched and still in the dark,
## in a tunnel tall enough, it can walk right over you. Moving, standing or a
## lit torch gives you away. In tight tunnels there's no room under it.
##
## TUNNEL HEIGHT IS THE DESIGN: speed scales with the floor-to-ceiling gap.
## Gaps lower than `min_squeeze` (the crouch gaps) stop it completely.
## The root sits on the floor. It only moves horizontally along its tunnel.

enum State { DORMANT, PATROL, NOTICED, CHASE, FROZEN, SEARCH }

@export_group("Speed (px/s at normal_gap)")
@export var patrol_speed := 30.0
@export var chase_speed := 75.0
@export var search_speed := 40.0
## Floor-to-ceiling gap (px) at which speed is exactly 1x. Smaller = slower.
## 72: tight tunnels (48) ~50 px/s, corridors (64-96) 67-100, rooms 130+.
@export var normal_gap := 72.0
## Can't fit through gaps lower than this. Crouch gaps (32 px) are safe.
@export var min_squeeze := 40.0
## Never stretches taller than this, even in a shaft.
@export var max_gap := 176.0

@export_group("Senses")
## Torch held on it (or pointed at it from afar) this long while it's unaware.
@export var light_notice_time := 1.5
## How far it can see you with your torch OFF while it hunts (it hunts by
## sound). Searching, it only sniffs: in the dark, it can't see you at all.
@export var sight_dark := 48.0
## ...and with it ON. Your light gives you away.
@export var sight_torch := 420.0
## Seconds without hearing or seeing you before it gives up the chase.
@export var lose_time := 3.0
@export var search_time := 6.0
## A beam pointed its way is noticed from this far, even past the beam's reach.
@export var light_sight_range := 230.0
## The eye catches the torch from this far and glints back.
@export var glint_range := 340.0
## Delay before it moves again after the player respawns.
@export var respawn_grace := 3.0

@export_group("Light")
@export var notice_time := 0.8
@export var freeze_time := 1.0
## After a freeze it can't be frozen again for this long ("then continue").
@export var freeze_immunity := 2.5
@export var lurch_time := 0.45

@export_group("Director")
@export var nudge_min := 60.0
@export var nudge_max := 120.0

## Its full height when nothing is in the way: ~1.6x the player (44 px).
## In the 64 px tunnels it hunches to ~56 px. It fits through doors (ducking).
const NATURAL_H := 70.0
## The rig was drawn for a 150 px creature: every absolute pixel offset in the
## rig and the drawing is scaled by K, limb thickness by KW (a bit thicker
## than K so the limbs still read at this size, but still spindly).
const K := NATURAL_H / 150.0
const KW := 0.6
## Floor to ceiling minus this = its height (64 px tunnel -> 56 px).
const HEADROOM := 8.0
## Body proportions as fractions of its current height. Long legs: the pelvis
## sits above a crouched player's head even hunched in a tunnel.
const PELVIS := 0.48
const SHOULDER := 0.80
const BODY_HALF_WIDTH := 6.0
const STEP_DISTANCE := 14.0
## The breathing fades in this close (px), only while it's NOT in the beam.
const BREATH_RANGE := 200.0
## [rest x at natural height, behind the body?, length/arch factor]. Irregular
## on purpose: no two legs the same.
const LEG_LAYOUT := [
	[-46.0, true, 1.00], [47.0, true, 0.94], [-15.0, true, 0.90], [16.0, true, 0.97],
	[-55.0, false, 1.08], [-39.0, false, 0.93], [-25.0, false, 1.02],
	[24.0, false, 0.98], [38.0, false, 1.10], [53.0, false, 0.90],
]

var state := State.DORMANT
var dir := -1                 # travel / lean direction (+1 = right)
var floor_y := 0.0
var ceil_y := 0.0
var gap := 84.0               # clamped floor-to-ceiling gap
var target_x := 0.0
## Scripted puppets (zone 2 glimpses) and the ending drive speed directly.
var speed_override := -1.0
## A puppet never catches, notices or talks.
var puppet := false
## Drawn pitch black: a cut-out against a light (the zone 2 glimpse).
var silhouette := false

var _active := false          # woken up by the level at least once
var _wake_chase := false      # wake straight into a chase (the zone 4 climax)
var _spawn := Vector2.ZERO
var _state_time := 0.0
var _wake_left := 0.0
var _immune_left := 0.0
var _lurch_left := 0.0
var _kick := 0.0              # lurch jolt (px), decays
var _anger := 0
var _moving := false
var _blocked := false
var _caught := false
var _seen_once := false
var _flickered := false
var _t := 0.0
var _legs: Array = []
var _shape := RectangleShape2D.new()
var _glint: Node2D
var _glint_on := false
var _glint_check := 0.0
var _twitch := 0.0            # sudden head snap offset (rad), decays
var _twitch_timer := 2.0
var _breath: AudioStreamPlayer2D
var _gurgle_timer := 6.0
var _notice_cooldown := 0.0
## Why it last noticed you (debug overlay): "heard", "light", "noise", "touch"...
var notice_reason := ""
## The same, in plain words for the F3 overlay ("heard running", "saw torch"...).
var notice_why := ""
var _last_known_age := 0.0
## Hiding (round 2 phase 4).
var _stop_outside := 0.0      # stopped outside your hiding spot, sniffing
## DOORWAYS: it ducks through. Coming out of a door: the head first, low and
## forward out of the dark, then the body unfolds up after it. Going in: the
## reverse, the body folding down after the head, gone into the black.
const DUCK_H := 30.0          # folded down small enough for the 36 px door frame
const DUCK_TIME := 0.9
var _duck_body := 0.0         # 0 standing .. 1 folded down to DUCK_H
var _duck_head := 0.0         # 0 .. 1 the head down and forward
var _duck_mode := 0           # 0 no, 1 coming out of a door, -1 going into one
var _duck_t := 0.0
## Behind a door, coming through after you (see DOORS above).
var _follow_left := 0.0
var _follow_door: Node2D = null
var _follow_creaked := false
## How long before it comes out of a door the door starts to creak (s). The
## first door it follows you through after the hiding lesson creaks for
## LONG_CREAK instead (once).
var _follow_creak_lead := 0.5
## THE TAPE: where it searches when it comes through the tape room's door
## (INF: not that), and whether this creak is the tape's (it doesn't use up the
## lesson's one-time long creak).
var _tape_at := Vector2.INF
## After the tape it looks round the shelf only (TAPE_SNIFF px either side, so
## the room's cupboard is out of earshot), then leaves the room the way it came.
## A dead-end side room: left to patrol it, it paced over the cupboard until
## your held breath ran out (4 of 8 hidden players caught). One pass in, a
## look, one pass out: the usual rules.
var _tape_search := false
const TAPE_SNIFF := 24.0
var _tape_creak := false
## How many times the tape brought it (F3).
var tape_visits := 0
var _next_creak_lead := 0.5
const LONG_CREAK := 2.0
## A tight door (BackDoor.tight): it comes out no sooner than this after you.
const TIGHT_DOOR := 2.6
## Squeezed lower than this (px) it's bent double, face to the floor, and can't
## see. Only the low beams by the zone 2 doors are that low (48 px); crouch gaps
## (32 px) it can't get through at all.
const BENT_DOUBLE_H := 46.0
## Set by a scripted moment: it gives up at the door instead of following.
var no_follow := false

# --------------------------------------------------------------- the stalker
## THE STALKER (rework phase B). Once introduced (the zone 2 hiding lesson, or
## zone 3 if you got there some other way) it never sleeps again:
##   - no pacing gate: it never turns away from you on purpose
##   - the director: every 20-40 s it heads for your general area (never your
##     exact spot), through doors if you're in another room
##   - it goes to check every noise it hears (switches, boards, doors), and
##     your own footsteps, running, climbing or a gasp give YOU away
##   - chasing: 75 px/s (you walk 55, sprint 100 for ~6 s, then jog 68)
##   - within 30 px in a chase it lunges: a short wind-up you can dodge by
##     sprinting
##   - it only loses you if you break its line of sight AND hide or keep still
##     in the dark; then it searches there for 8-12 s and moves on
## Routes: rooms are joined by back-wall doors. It works out which doors it
## can walk to (crouch gaps, A2's water step and shut heavy doors stop it) and
## goes through them, ducking in and out.
var stalking := false
## Zone 4's Squeeze (Build 0.5): inside the body it feels you through the
## walls. While set, it always knows where you are (the folds can't hide you).
var relentless := false
## The level (sections, doors), set when the level makes it.
var level = null
const DIRECTOR_MIN := 20.0
const DIRECTOR_MAX := 40.0
## In the dark, unaware, it sees you only if you move upright this close.
const SIGHT_MOVING_DARK := 80.0
var _director_t := 30.0
var _travel_goal := Vector2.INF   # the director: your general area
var _hurry := false               # walking with a purpose: a bit faster
var search_reason := ""
var _search_len := 10.0
var _route: Array = []            # portals (doors, ladders) to take, in order
var _portals: Array = []          # every door pair and ladder it can use (built once)
var _point_spans := {}            # "x,y" -> {sec, lo, hi, y}
## Climbing a ladder (phase C): slower than you climb (40).
const CLIMB_SPEED := 22.0
var _climbing := false
var _respan_t := 0.0              # a door it forced: look at the floor again in a moment
## You're somewhere it can't get to (past a crouch gap, up somewhere with no
## way round): it doesn't camp the gap. It gives up after a few seconds and
## goes elsewhere (through a door), and the director leaves you be for a bit.
const CANT_REACH_GIVE_UP := 4.0
var _cant_reach_t := 0.0
## After giving up on you like that, it pays you no mind for this long while
## you're still out of its reach (no coming straight back to the gap).
const SHRUG_TIME := 20.0
var _shrug_t := 0.0
## After you lose it: its own sounds stop dead for a few seconds (the silence),
## then its footsteps come back, somewhere close, still searching.
var _hush_t := 0.0
var _reach_cache_t := 0.0
var _reach_cache := true
var _climb_to := 0.0
var _climb_x := 0.0
## When following you through a door: it comes out this long after you if
## it was close (1-1.5 s); further away it walks to the door first.
const FOLLOW_CLOSE := 150.0
## It hears a door being used this far away (and follows you through it).
const DOOR_HEARING := 260.0
var _route_goal := Vector2.INF
var _door_spans := {}             # door_id -> {sec, lo, hi, y}
var _entering: Node2D = null      # the door it's ducking into
var _transit_state := State.CHASE # what it carries on doing on the other side
var _sec_id := ""
# The lunge.
const LUNGE_RANGE := 30.0
const LUNGE_WINDUP := 0.28
const LUNGE_STRIKE := 0.15
const LUNGE_RECOVER := 0.45
const LUNGE_DIST := 34.0
const LUNGE_REACH := 14.0
## In the Squeeze (relentless) it throws itself much further: walking away
## isn't enough there, you have to turn the light on it.
const RELENTLESS_LUNGE := 1.4


func _lunge_mult() -> float:
	return RELENTLESS_LUNGE if relentless else 1.0
var _lunge := 0                   # 0 none, 1 wind-up, 2 strike, 3 recover
var _lunge_t := 0.0
var _lunge_dir := 1
var _lunge_from := 0.0
var _lunge_cd := 0.0
## Counters (F3, the bot, tests).
var lunges := 0
var screams := 0
var follows := 0
var doors_used := 0
var ladders_used := 0
var _spot_cd := 0.0

# Senses and memory.
var _last_known := Vector2.ZERO
var _unseen := 0.0
var _light_seen := 0.0
var _sense_timer := 0.0
var _perceived := false
var _beam_timer := 0.0
var _beam_on_me := false

# Patrol.
var _span_ready := false
var _span_tries := 0
var _patrol_min := 0.0
var _patrol_max := 0.0
var _patrol_goal := 0.0
var _patrol_pause := 0.0
var _nudge_left := 90.0
var _sniffing := false
var _sniff_time := 0.0
var _sniff_next := 0.0

# Animation.
var _head_angle := 0.0        # head-stalk tilt from vertical (rad, + = right)
var _snap_frames := 0         # the head snapping round on notice: 2 frames, no easing
var _snap_target := 0.0
var _idle_twitch := 2.0       # seconds to the next sudden leg twitch while still
var _dust: CPUParticles2D

@onready var scrape: AudioStreamPlayer2D = $Scrape


func _ready() -> void:
	add_to_group("creatures")
	collision_layer = GameState.LAYER_CREATURES
	collision_mask = GameState.LAYER_PLAYER
	light_mask = GameState.LIGHT_CREATURES
	$Shape.shape = _shape
	_spawn = global_position
	floor_y = global_position.y
	target_x = global_position.x
	_patrol_goal = target_x
	_refresh_space()
	_init_legs()
	# Always visible: the night pass (see the drawing section).
	_night_node = CreatureDraw.add_night_pass(self, func(ci): _paint(ci, true), false)
	GameState.noise_made.connect(_on_noise)
	GameState.player_hiding.connect(_on_player_hiding)
	scrape.stream = AudioDirector.get_stream("scrape")
	scrape.bus = AudioDirector.CREATURE_WORLD_BUS
	scrape.volume_db = -60.0
	scrape.play(randf() * 8.0)
	# Second loop: wet, slow breathing. You hear it before you see it.
	_breath = AudioStreamPlayer2D.new()
	_breath.stream = AudioDirector.get_stream("thing_breath")
	_breath.bus = AudioDirector.CREATURE_WORLD_BUS
	_breath.max_distance = BREATH_RANGE + 60.0
	_breath.attenuation = 1.2
	_breath.volume_db = -60.0
	add_child(_breath)
	_breath.play(randf() * 25.0)
	# The glint is drawn UNSHADED (not Light Only): it shows even out of the beam.
	_glint = Node2D.new()
	var glint_mat := CanvasItemMaterial.new()
	glint_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glint.material = glint_mat
	_glint.z_index = 1
	_glint.visible = false
	_glint.draw.connect(_draw_glint)
	add_child(_glint)
	# Dust off the ceiling where its shoulders scrape: drawn like the environment,
	# so you see it fall even when you can't see what's doing it.
	_dust = CPUParticles2D.new()
	_dust.material = CanvasItemMaterial.new()
	_dust.local_coords = false
	_dust.emitting = false
	_dust.amount = 26
	_dust.lifetime = 1.4
	_dust.scale_amount_min = 1.0
	_dust.scale_amount_max = 2.0
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust.emission_rect_extents = Vector2(14, 1)
	_dust.direction = Vector2(0, 1)
	_dust.spread = 25.0
	_dust.gravity = Vector2(0, 70)
	_dust.initial_velocity_min = 2.0
	_dust.initial_velocity_max = 10.0
	_dust.color = Color(0.78, 0.74, 0.66, 0.95)
	_dust.texture = CreatureDraw.pixel_texture()
	add_child(_dust)


# --------------------------------------------------------------------------- API

## Wake it up. It starts patrolling (it doesn't know where you are).
func activate() -> void:
	_active = true
	_set_stalking()
	if state == State.DORMANT and _wake_left <= 0.0:
		_wake()


## From now on it never sleeps (see THE STALKER).
func _set_stalking() -> void:
	stalking = true
	GameState.thing_stalking = true


## The hiding lesson is over: it's loose. It starts at `pos`, patrolling.
func start_stalking(pos: Vector2) -> void:
	relocate(pos, true, 0.01)


## Move it to another section of the basement (return trips). It starts
## dormant and wakes after `delay` seconds if `active`. With `chase` it wakes
## already hunting you (the zone 4 climax).
func relocate(pos: Vector2, active: bool, delay := 3.0, chase := false) -> void:
	_spawn = pos
	_active = active
	if active:
		_set_stalking()
	reset()
	_wake_chase = chase
	if chase:
		# The climax: a beat, then it comes hunting.
		_enter(State.DORMANT)
		_wake_left = maxf(delay, 0.01)
	elif active and not stalking:
		_wake_left = maxf(delay, 0.01)


## Out of a doorway (it's standing in it): ducked, head first, then up.
func duck_out() -> void:
	_duck_mode = 1
	_duck_t = 0.0
	_duck_body = 1.0
	_duck_head = 1.0
	modulate.a = 0.0


## Into a doorway: the head goes in, the body folds down after it.
func duck_in() -> void:
	_duck_mode = -1
	_duck_t = 0.0


func is_ducking() -> bool:
	return _duck_mode != 0


func _update_duck(delta: float) -> void:
	if _duck_mode == 0:
		return
	_duck_t += delta
	var k := clampf(_duck_t / DUCK_TIME, 0.0, 1.0)
	if _duck_mode == 1:
		modulate.a = smoothstep(0.0, 0.18, k)            # out of the black of the doorway
		_duck_head = 1.0 - smoothstep(0.1, 0.6, k)        # the head comes up first...
		_duck_body = 1.0 - smoothstep(0.3, 1.0, k)        # ...the body unfolds after it
	else:
		_duck_head = smoothstep(0.0, 0.4, k)
		_duck_body = smoothstep(0.15, 0.75, k)
		modulate.a = 1.0 - smoothstep(0.8, 1.0, k)
	if k >= 1.0:
		if _duck_mode == 1:
			_duck_body = 0.0
			_duck_head = 0.0
			modulate.a = 1.0
		_duck_mode = 0


## Can it follow you through a door right now? (Hunting you, not scripted.)
func can_follow() -> bool:
	return not puppet and not no_follow and not _caught and _follow_left <= 0.0 \
			and (state == State.NOTICED or state == State.CHASE or state == State.FROZEN)


## The door it's about to come out of (null if it isn't behind one).
func following_door() -> Node2D:
	return _follow_door if _follow_left > 0.0 else null


## You went through a door while it was hunting you: it's behind that door now
## and comes out of `door` (the one on your side) in 2-4 s.
func follow_through(door: Node2D, dist := 0.0) -> void:
	_set_last_known(door.global_position)
	follows += 1
	if dist > FOLLOW_CLOSE:
		_unseen = 0.0                 # too far to be right behind you: it walks to the door
		return
	_go_behind(door, _follow_delay(dist, door), State.CHASE)


## How long it stays behind a door before it comes out after you (and how long
## the creak is). The first time after the hiding lesson the door creaks open
## slowly, for LONG_CREAK s, and it comes out that much later.
func _follow_delay(dist: float, door: Node2D = null) -> float:
	var t := 1.0 + clampf(dist / 300.0, 0.0, 0.5)
	if door != null and door.get("tight") == true:
		t = maxf(t, TIGHT_DOOR)                 # folding right down to get under the beam
	if stalking and GameState.long_creak == 1:
		t += LONG_CREAK - 0.5
		_next_creak_lead = LONG_CREAK
	return t


## It HEARD you go through a door (not hunting you): it comes after you and
## searches the other side. Close by, 1-1.5 s behind you; further, it walks.
func follow_heard(door: Node2D, dist: float) -> void:
	follows += 1
	_travel_goal = Vector2.INF
	_start_search(door.global_position, "heard you go through a door")
	if dist <= FOLLOW_CLOSE:
		_go_behind(door, _follow_delay(dist, door), State.SEARCH)


## Hunting you right now (noticed, chasing, frozen, or behind a door after you).
func is_hunting() -> bool:
	return not puppet and (state == State.NOTICED or state == State.CHASE or state == State.FROZEN \
			or (_follow_left > 0.0 and _transit_state == State.CHASE))


## The silence after you lose it: nothing from it for `t` s.
func go_quiet(t: float) -> void:
	_hush_t = t


## THE TAPE (once, scripted): wherever it is, it's behind `door` now; the door
## creaks open slowly for `creak` s, then it comes through, looks round `at`
## (TAPE_SNIFF either side) and goes back out. (The camcorder's aftermath: see
## camcorder.gd.)
func tape_visit(door: Node2D, creak: float, at: Vector2) -> void:
	_travel_goal = Vector2.INF
	_route.clear()
	_active = true
	_set_stalking()
	_wake_left = 0.0
	_wake_chase = false
	_tape_at = at
	_tape_creak = true
	_next_creak_lead = creak
	tape_visits += 1
	_go_behind(door, creak, State.SEARCH)


## Busy with a door, a ladder or a lunge (the level asks before following).
func is_busy() -> bool:
	return _follow_left > 0.0 or _entering != null or _climbing or _duck_mode != 0 or _lunge != 0


## Through a door: hidden for `t` s, then out of `door` (ducking), carrying on
## with `st` on the other side.
func _go_behind(door: Node2D, t: float, st: State) -> void:
	_follow_door = door
	_follow_left = t
	_follow_creaked = false
	_follow_creak_lead = _next_creak_lead
	_next_creak_lead = 0.5
	_transit_state = st
	_lunge = 0
	_climbing = false
	_entering = null
	_duck_mode = 0
	_duck_body = 0.0
	_duck_head = 0.0
	modulate.a = 1.0
	doors_used += 1
	visible = false
	_glint_on = false
	_glint.visible = false
	_dust.emitting = false
	_breath.volume_db = -60.0
	scrape.volume_db = -60.0
	_moving = false


## Out of the door, into your room. Still hunting; if it can't find you it
## searches here, then patrols here.
func _come_through() -> void:
	var door := _follow_door
	_follow_door = null
	_follow_left = 0.0
	global_position = door.global_position
	floor_y = global_position.y
	_refresh_space()
	target_x = global_position.x
	_patrol_goal = global_position.x
	_span_ready = false
	_span_tries = 0
	_init_legs()
	visible = true
	duck_out()                                    # out of the doorway, head first
	_immune_left = 0.0
	_unseen = 0.0
	_sec_id = str(level.section_at(global_position).get("id", "")) if level != null else ""
	if not _route.is_empty() and str(_route[0].kind) == "door" and is_instance_valid(_route[0].door) \
			and level != null and level.back_door(_route[0].door.target) == door:
		_route.pop_front()                        # that leg of the route is done
	if _transit_state != State.CHASE:
		_enter(_transit_state)
		if _tape_at != Vector2.INF:
			var at := _tape_at
			_tape_at = Vector2.INF
			_start_search(at, "came in after the tape")
			_tape_search = true
			_search_len = randf_range(6.0, 8.0)
		return
	_enter(State.CHASE)
	_perceived = GameState.player != null and (_hears(GameState.player) or _sees(GameState.player))
	if _perceived:
		_set_last_known(GameState.player.global_position)
	if GameState.player != null and absf(GameState.player.global_position.x - global_position.x) > 2.0:
		dir = 1 if GameState.player.global_position.x > global_position.x else -1


## The last stretch: it simply stops following you. No explanation.
func stop_chasing() -> void:
	_follow_left = 0.0
	_follow_door = null
	visible = true
	stalking = false
	_active = false
	_wake_left = 0.0
	_wake_chase = false
	_enter(State.DORMANT)


## Back to the spawn point after the player is caught.
func reset() -> void:
	watching_water = false
	_follow_left = 0.0
	_follow_door = null
	_tape_at = Vector2.INF
	_tape_creak = false
	_tape_search = false
	visible = true
	_duck_mode = 0
	_duck_body = 0.0
	_duck_head = 0.0
	modulate.a = 1.0
	global_position = _spawn
	floor_y = _spawn.y
	target_x = _spawn.x
	_patrol_goal = _spawn.x
	_refresh_space()
	_anger = 0
	_caught = false
	_immune_left = 0.0
	_lurch_left = 0.0
	_unseen = 0.0
	_light_seen = 0.0
	_span_ready = false
	_span_tries = 0
	_head_angle = 0.0
	_perceived = false                  # (a fresh start: nothing it sensed before counts)
	_sense_timer = 0.0
	_route.clear()
	_travel_goal = Vector2.INF
	_entering = null
	_climbing = false
	_lunge = 0
	_hurry = false
	search_reason = ""
	if stalking:
		# It never sleeps: back where it started, patrolling, and it comes
		# looking for you again in 20-40 s.
		_enter(State.PATROL)
		_wake_left = 0.0
		_patrol_pause = randf_range(0.5, 1.5)
		_director_t = randf_range(DIRECTOR_MIN, DIRECTOR_MAX)
	else:
		_enter(State.DORMANT)
		_wake_left = respawn_grace if _active else 0.0
	_init_legs()


## Points the torch raycasts to. Lit if any of them is in the beam with clear LOS.
func get_light_probe_points() -> Array:
	if _follow_left > 0.0:
		return []                     # behind a door
	var b := _body_points()
	var pelvis: Vector2 = b.pelvis
	var shoulders: Vector2 = b.shoulders
	var eye: Vector2 = b.eye
	return [
		global_position + pelvis,
		global_position + pelvis.lerp(shoulders, 0.5),
		global_position + shoulders,
		global_position + eye,
	]


## Called by the torch when the beam starts / stops touching it.
func on_torch_lit_changed(lit: bool) -> void:
	if not lit or state == State.DORMANT or puppet:
		return
	GameState.mark_encounter("thing", "thing", 15.0)
	if not _seen_once:
		_seen_once = true


func debug_text() -> String:
	return "%s gap:%d anger:%d light:%.1f unseen:%.1f%s%s" % [State.keys()[state], int(gap), _anger,
			_light_seen, _unseen, " BLOCKED" if _blocked else "",
			(" (" + notice_reason + ")") if notice_reason != "" else ""]


# ---------------------------------------------------------------------- behaviour

func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_last_known_age += delta
	_immune_left = maxf(0.0, _immune_left - delta)
	_lurch_left = maxf(0.0, _lurch_left - delta)
	_notice_cooldown = maxf(0.0, _notice_cooldown - delta)
	_lunge_cd = maxf(0.0, _lunge_cd - delta)
	_shrug_t = maxf(0.0, _shrug_t - delta)
	_hush_t = maxf(0.0, _hush_t - delta)
	_reach_cache_t -= delta
	if _respan_t > 0.0:
		_respan_t -= delta
		if _respan_t <= 0.0:
			_span_ready = false
			_span_tries = 0
			_route.clear()
	_kick = move_toward(_kick, 0.0, 40.0 * delta)
	if GameState.player == null:
		return
	if _follow_left > 0.0:
		# Behind the door. Half a second before it comes out, the door creaks
		# open on your side.
		_follow_left -= delta
		if not _follow_creaked and _follow_left <= _follow_creak_lead and is_instance_valid(_follow_door):
			_follow_creaked = true
			if _follow_creak_lead > 1.0 and not _tape_creak:
				GameState.long_creak = 2          # used (a death before this leaves it armed)
			_tape_creak = false
			_door_swing(_follow_door, _follow_creak_lead > 1.0)
			_follow_creak_lead = 0.5
		if _follow_left <= 0.0:
			if is_instance_valid(_follow_door):
				_come_through()
			else:
				_follow_left = 0.0
				visible = true
		return
	if state == State.DORMANT and not _moving:
		# Tile collision may not exist on the spawn frame; keep measuring the
		# tunnel while it waits so it's drawn the right height if you light it.
		_refresh_space()
	var player: Player = GameState.player
	var lit := GameState.is_lit(self)

	if state != State.DORMANT:
		if not _span_ready:
			_compute_span()
		_sense_timer -= delta
		if _sense_timer <= 0.0 and level != null and level._door_busy:
			_sense_timer = 0.1          # you're mid-door: gone from this side already
		elif _sense_timer <= 0.0:
			_sense_timer = 0.1
			_perceived = (relentless and player != null and not player.is_hidden) or _hears(player) or _sees(player)
			if _perceived:
				_set_last_known(player.global_position)
		_beam_timer -= delta
		if _beam_timer <= 0.0:
			_beam_timer = 0.15
			_beam_on_me = not lit and _beam_points_at_me()

	match state:
		State.DORMANT:
			if _wake_left > 0.0:
				_wake_left -= delta
				if _wake_left <= 0.0:
					_wake()
		State.PATROL:
			_patrol(delta, lit, player)
		State.NOTICED:
			target_x = global_position.x
			if _state_time >= notice_time:
				_unseen = 0.0
				_enter(State.CHASE)
		State.CHASE:
			_chase(delta, lit)
		State.FROZEN:
			target_x = global_position.x
			if _state_time >= freeze_time:
				# It doesn't ease back in. It lurches.
				_immune_left = freeze_immunity
				_lurch_left = lurch_time
				_kick = 8.0 * float(dir)
				_enter(State.CHASE)
		State.SEARCH:
			_search(delta, lit, player)

	if _climbing:
		_climb_tick(delta)
		_update_legs(delta)
		_update_shape()
		_update_audio(delta)
		_check_catch()
		_redraw()
		return
	_update_duck(delta)
	if _entering != null and _duck_mode == 0:
		# Ducked into the door: through it, out of its other side in a moment.
		var into := _entering
		_entering = null
		var out = level.back_door(into.target) if level != null else null
		if out != null:
			var behind := randf_range(0.6, 1.0)
			if out.get("tight") == true:
				behind = maxf(behind, TIGHT_DOOR - DUCK_TIME)   # the squeeze under the beam: 2.6 s door to door
			_go_behind(out, behind, state if state != State.NOTICED else State.CHASE)
			return
	if _duck_mode != 0:
		target_x = global_position.x               # it doesn't walk while it ducks through
	_update_glint(delta)
	_update_twitch(delta)
	_move(delta)
	_update_legs(delta)
	_update_shape()
	_update_audio(delta)
	_check_events(player.global_position)
	_check_hidden(player, delta)
	_check_catch()
	_redraw()


func _enter(new_state: State) -> void:
	state = new_state
	if new_state != State.SEARCH:
		_tape_search = false                      # (it found you, or it's done: the normal rules)
	_state_time = 0.0
	_look_timer = 0.0


func _wake() -> void:
	if _wake_chase and GameState.player != null:
		_notice(GameState.player.global_position, "woke hunting")
	else:
		_enter(State.PATROL)
		_nudge_left = randf_range(nudge_min, nudge_max)
		_patrol_pause = randf_range(0.5, 2.0)


## Unaware. Wanders, pauses, listens.
func _patrol(delta: float, lit: bool, player: Player) -> void:
	if watching_water:
		_watch_water(delta, player)
		return
	if _stop_outside > 0.0:
		_stop_outside -= delta
		target_x = global_position.x
		if _perceived and _hears(player):
			_notice(player.global_position, "heard")
		return
	if _perceived and not _shrugging(player):
		# It saw you (your torch, or you moving close in the dark) or heard you.
		_notice(player.global_position, "heard" if _hears(player) else "saw")
		return
	if lit or _beam_on_me:
		# The light holds it still, and if it stays on it, it notices.
		_light_seen += delta
		target_x = global_position.x
		if _light_seen >= light_notice_time:
			_notice(player.global_position, "light", "light held on it" if lit else "saw torch")
		return
	_light_seen = maxf(0.0, _light_seen - delta * 0.5)
	# Walking right over you without knowing: that's an encounter too, as far
	# as the pacing is concerned (it doesn't know, but YOU do).
	if absf(player.global_position.x - global_position.x) < 26.0 \
			and absf(player.global_position.y - global_position.y) < 40.0:
		GameState.mark_encounter("thing_pass", "thing", 15.0)
	# The director: every 20-40 s it heads for your general area.
	if stalking and not puppet:
		_director_t -= delta
		if _director_t <= 0.0:
			_director_t = randf_range(DIRECTOR_MIN, DIRECTOR_MAX)
			if _can_get_to(player.global_position):
				_travel_goal = _near_point(player.global_position, 60.0, 160.0)
				_hurry = true
				_patrol_pause = 0.0
			else:
				_wander_off()                          # no way to you: somewhere else, then
	if _travel_goal != Vector2.INF and not _goal_reachable(_travel_goal) and _route.is_empty() \
			and _plan_route(_travel_goal).is_empty() and _shut_door_toward(_travel_goal) == null:
		_travel_goal = Vector2.INF                      # can't get there: forget it
		_hurry = false
		_pick_patrol_point(false)
		return
	if _travel_goal != Vector2.INF:
		target_x = _go_toward(_travel_goal)
		var arrived := _goal_reachable(_travel_goal) and absf(target_x - global_position.x) < 4.0
		if arrived or (_route.is_empty() and not _goal_reachable(_travel_goal) and absf(target_x - global_position.x) < 4.0) \
				or (_blocked and _state_time > 0.5):
			_travel_goal = Vector2.INF
			_hurry = false
			_patrol_pause = randf_range(1.5, 3.5)       # here somewhere: it stops and listens
		return
	if _patrol_pause > 0.0:
		_patrol_pause -= delta
		target_x = global_position.x
		if _patrol_pause <= 0.0:
			_pick_patrol_point(false)
		return
	target_x = _patrol_goal
	if absf(_patrol_goal - global_position.x) < 3.0 or (_blocked and _state_time > 0.5):
		if _over_hidden_player(player):
			# It doesn't stop to listen right on top of a hiding spot it knows
			# nothing about: it walks on over you (the 4 s of breath is for its
			# pass, not for a pause chosen at random on top of you).
			_pick_patrol_point(false)
		else:
			_patrol_pause = randf_range(1.5, 4.5)


## It knows. Head locked on, coming.
func _chase(delta: float, lit: bool) -> void:
	if _lunge > 0:
		_lunge_tick(delta)
		return
	if lit and _immune_left <= 0.0:
		_anger = mini(_anger + 1, 4)
		_enter(State.FROZEN)
		AudioDirector.play_at("creak", _center(), -8.0, 0.0, 420.0, 0.5)
		return
	if _perceived:
		_unseen = 0.0
	else:
		_unseen += delta
	target_x = _go_toward(_last_known)
	var p = GameState.player
	if p != null and p.depth_class >= 2 and _route.is_empty() and not _can_get_to(p.global_position):
		# You went into the water. It won't follow you in: it stops at the
		# edge and watches.
		_start_watching()
		return
	if _route.is_empty() and not _goal_reachable(_last_known) and _shut_door_toward(_last_known) == null:
		_cant_reach_t += delta
		if _cant_reach_t >= CANT_REACH_GIVE_UP:
			_cant_reach_t = 0.0
			_director_t = maxf(_director_t, randf_range(DIRECTOR_MIN, DIRECTOR_MAX))
			_shrug_t = SHRUG_TIME
			_enter(State.PATROL)
			_wander_off()                              # it can't get to you: it goes
			return
	else:
		_cant_reach_t = 0.0
	if _perceived and p != null and not p.is_hidden and _lunge_cd <= 0.0 and _duck_mode == 0 \
			and absf(p.global_position.x - global_position.x) < LUNGE_RANGE \
			and absf(p.global_position.y - global_position.y) < 40.0:
		_start_lunge(p)
		return
	if _unseen >= lose_time:
		_start_search(_last_known, "lost you")


## The flooded section: you're in water deeper than your ankles, where it
## won't go. It stops at the edge of its dry ground nearest you, paces there
## and watches. It doesn't hunt you while you're out of reach (no chase), but
## the moment you're back on its side, it's on you.
var watching_water := false
var _watch_t := 0.0


func _start_watching() -> void:
	watching_water = true
	_watch_t = 0.0
	_cant_reach_t = 0.0
	_travel_goal = Vector2.INF
	_route.clear()
	_enter(State.PATROL)
	search_reason = "watching you from the edge"


func _watch_water(delta: float, player) -> void:
	_watch_t += delta
	if player == null:
		watching_water = false
		return
	var in_water: bool = player.depth_class >= 2
	var near := absf(player.global_position.x - global_position.x) < 900.0
	if not in_water or not near:
		watching_water = false
		search_reason = ""
		if _can_get_to(player.global_position) and near and not player.is_hidden:
			_notice(player.global_position, "saw", "waited for you at the edge")
		return
	# Pace along the edge nearest you, facing you.
	var toward := signf(player.global_position.x - global_position.x)
	var edge := (_patrol_max - 10.0) if player.global_position.x > global_position.x else (_patrol_min + 10.0)
	target_x = edge - toward * (10.0 + sin(_watch_t * 0.7) * 10.0)
	if absf(target_x - global_position.x) < 3.0 and toward != 0.0:
		dir = int(toward)


## Within reach: it winds up (rears back, blades up), then throws itself at
## you. Sprinting away during the wind-up gets you clear.
func _start_lunge(p) -> void:
	_lunge = 1
	_lunge_t = 0.0
	lunges += 1
	_lunge_dir = 1 if p.global_position.x > global_position.x else -1
	dir = _lunge_dir
	target_x = global_position.x
	AudioDirector.play_at("gurgle", _center(), -2.0, 0.05, 500.0, 1.6)
	if _chest_dyn != null:
		_chest_dyn.kick(Vector2(-_lunge_dir * 30.0 * K, -20.0 * K))


func _lunge_tick(delta: float) -> void:
	_lunge_t += delta
	match _lunge:
		1:
			target_x = global_position.x
			if _lunge_t >= LUNGE_WINDUP:
				_lunge = 2
				_lunge_t = 0.0
				_lunge_from = global_position.x
				AudioDirector.play_at("crack", _center(), 0.0, 0.1, 600.0, 0.7)
				if _chest_dyn != null:
					_chest_dyn.kick(Vector2(_lunge_dir * 70.0 * K, 10.0 * K))
		2:
			target_x = _lunge_from + float(_lunge_dir) * LUNGE_DIST * _lunge_mult()
			var p = GameState.player
			var tip := global_position.x + float(_lunge_dir) * LUNGE_REACH * 0.5 * _lunge_mult()
			if p != null and not _caught and not p.is_hidden and absf(p.global_position.x - tip) < LUNGE_REACH * _lunge_mult() \
					and absf(p.global_position.y - global_position.y) < 40.0:
				_caught = true
				notice_why = "lunged and got you"
				GameState.player_caught.emit(self)
				return
			if _lunge_t >= LUNGE_STRIKE:
				_lunge = 3
				_lunge_t = 0.0
		3:
			target_x = global_position.x
			if _lunge_t >= LUNGE_RECOVER:
				_lunge = 0
				_lunge_cd = 0.9


# ------------------------------------------------------------------ routes
## Head for `goal` anywhere in the zone. If it's in this stretch it can walk
## to, straight there; if not, the next door on the way (planned through the
## doors it can reach). Returns the x to walk to now; at a door it ducks in.
func _go_toward(goal: Vector2) -> float:
	if level == null or _goal_reachable(goal):
		_route.clear()
		return clampf(goal.x, _patrol_min, _patrol_max)
	if _route.is_empty() or _route_goal.distance_to(goal) > 48.0:
		_route = _plan_route(goal)
		_route_goal = goal
	if _route.is_empty():
		# No way round. A shut heavy door in the way? It goes and forces it.
		var hd = _shut_door_toward(goal)
		if hd != null and (state == State.CHASE or state == State.SEARCH or _travel_goal != Vector2.INF):
			if absf(hd.global_position.x - global_position.x) < 20.0:
				_force_door(int(signf(hd.global_position.x - global_position.x)))
			return hd.global_position.x
		return clampf(goal.x, _patrol_min, _patrol_max)   # no way there: as close as it gets
	var portal: Dictionary = _route[0]
	var entry: Vector2 = portal["in"]
	if absf(entry.x - global_position.x) < 4.0 and not is_busy():
		_take_portal(portal)
	return entry.x


## At a door or a ladder on its route: through the door (ducking), or up/down
## the ladder (climbing, slower than you).
func _take_portal(portal: Dictionary) -> void:
	if not _portal_ok(portal):
		_route.clear()                              # barred now: think again
		return
	if str(portal.kind) == "door":
		if is_instance_valid(portal.door):
			_enter_door(portal.door)
		else:
			_route.clear()
		return
	_climbing = true
	ladders_used += 1
	_climb_x = float(portal["in"].x)
	_climb_to = float(portal["out"].y)
	global_position.x = _climb_x
	target_x = _climb_x
	_moving = false
	AudioDirector.play_at("scrape", global_position, -10.0, 0.1, 700.0, 1.3)


## Up (or down) the rungs, blades hooked over them. Off at the top/bottom.
func _climb_tick(delta: float) -> void:
	var y := move_toward(global_position.y, _climb_to, CLIMB_SPEED * delta)
	global_position = Vector2(_climb_x, y)
	floor_y = y
	_arm_raise = 1.0
	if int(_t * 3.0) != int((_t - delta) * 3.0):
		_tap(global_position + Vector2(0, -20), -14.0)     # a hand on a rung
	if absf(y - _climb_to) < 0.5:
		_climbing = false
		_refresh_space()
		_span_ready = false
		_span_tries = 0
		_compute_span()
		if not _route.is_empty() and str(_route[0].kind) == "ladder":
			_route.pop_front()


## Can it walk to `goal` from here (same room, same stretch of floor)?
func _goal_reachable(goal: Vector2) -> bool:
	if level == null:
		return true
	if str(level.section_at(goal).get("id", "")) != _sec_id:
		return false
	return goal.x >= _patrol_min - 12.0 and goal.x <= _patrol_max + 12.0 and absf(goal.y - floor_y) < 40.0


## Into a door on its route: it ducks in; _physics_process takes it through.
func _enter_door(door: Node2D) -> void:
	if level == null or level.back_door(door.target) == null:
		_route.clear()
		return
	_entering = door
	duck_in()
	_door_swing(door)


## A door it uses swings and creaks, and you hear it from the next room too
## (muffled).
func _door_swing(door: Node2D, slow := false) -> void:
	if not door.has_method("swing_open"):
		return
	var p = GameState.player
	var yours: bool = p == null or level == null \
			or str(level.section_at(p.global_position).get("id", "")) == str(level.section_at(door.global_position).get("id", ""))
	door.swing_open(AudioDirector.WORLD_BUS if yours else AudioDirector.MUFFLED_BUS, 600.0 if yours else 1100.0, slow)


func _door_ok(d) -> bool:
	if d == null or not (d is BackDoor) or d.is_locked() or d.door_id in level.NO_FOLLOW_DOORS:
		return false
	var other = level.back_door(d.target)
	return other != null and not other.is_locked() and other.target == d.door_id


## The stretch of floor it can walk from a door (cached).
func _span_of_door(d) -> Dictionary:
	if not _door_spans.has(d.door_id):
		var y: float = d.global_position.y
		_door_spans[d.door_id] = {"sec": str(level.section_at(d.global_position).get("id", "")),
				"lo": _scan_from(d.global_position.x, y, -1), "hi": _scan_from(d.global_position.x, y, 1), "y": y}
	return _door_spans[d.door_id]


func _in_span(sp: Dictionary, pos: Vector2) -> bool:
	return str(level.section_at(pos).get("id", "")) == sp.sec and pos.x >= float(sp.lo) - 12.0 \
			and pos.x <= float(sp.hi) + 12.0 and absf(pos.y - float(sp.y)) < 40.0


## A door or ladder it can take right now: not one of the doors the level has
## barred (the tape room's while the tape plays).
func _portal_ok(pt: Dictionary) -> bool:
	return str(pt.kind) != "door" or level == null or not level.has_method("door_barred") \
			or not level.door_barred(pt.door)


## Every door pair and ladder it can use: {kind, door/lad, in, out}.
func _all_portals() -> Array:
	if _portals.is_empty() and level != null:
		for d in level._back_doors.values():
			if _door_ok(d):
				_portals.append({"kind": "door", "door": d, "in": d.global_position,
						"out": level.back_door(d.target).global_position})
		var i := 0
		for n in level.get_node("Props").get_children():
			if n is Stairs and not n.exit_up and n != level._main_stairs:
				var top := Vector2(n.center_x, n.top_y)
				var bot := Vector2(n.center_x, n.bottom_y)
				_portals.append({"kind": "ladder", "lad": n, "in": bot, "out": top})
				_portals.append({"kind": "ladder", "lad": n, "in": top, "out": bot})
				i += 1
	return _portals


## Somewhere `lo`-`hi` px to either side of `at`, but on the same stretch of
## floor (your general area, never through a wall into another room).
func _near_point(at: Vector2, lo: float, hi: float) -> Vector2:
	var off := randf_range(lo, hi) * (1.0 if randf() < 0.5 else -1.0)
	if level == null:
		return at + Vector2(off, 0.0)
	var sp := _span_at(at)
	var x := at.x + off
	if x < float(sp.lo) or x > float(sp.hi):
		x = at.x - off                                  # the other side, then
	return Vector2(clampf(x, float(sp.lo), float(sp.hi)), at.y)


## The stretch of floor it can walk from a point (cached).
func _span_at(pos: Vector2) -> Dictionary:
	var key := "%d,%d" % [int(pos.x), int(pos.y)]
	if not _point_spans.has(key):
		_point_spans[key] = {"sec": str(level.section_at(pos).get("id", "")),
				"lo": _scan_from(pos.x, pos.y, -1), "hi": _scan_from(pos.x, pos.y, 1), "y": pos.y}
	return _point_spans[key]


## Portals to take, in order, to get from here to `goal` (breadth first: the
## fewest). [] if there's no way.
func _plan_route(goal: Vector2) -> Array:
	var portals := _all_portals()
	var here := {"sec": _sec_id, "lo": _patrol_min, "hi": _patrol_max, "y": floor_y}
	var queue := []
	var seen := {}
	for i in portals.size():
		if not _portal_ok(portals[i]):
			seen[i] = true
			continue
		if _in_span(here, portals[i]["in"]):
			queue.append([i, [portals[i]]])
			seen[i] = true
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var pi: int = item[0]
		var path: Array = item[1]
		var sp := _span_at(portals[pi]["out"])
		if _in_span(sp, goal):
			return path
		for j in portals.size():
			if seen.has(j):
				continue
			if _in_span(sp, portals[j]["in"]):
				seen[j] = true
				queue.append([j, path + [portals[j]]])
	return []


## Like _scan, from any spot.
func _scan_from(x0: float, fy: float, s: int) -> float:
	var space := get_world_2d().direct_space_state
	var x := x0
	for i in 200:
		var nx := x + float(s) * 8.0
		var lead := nx + float(s) * BODY_HALF_WIDTH
		var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(
				Vector2(x, fy - 8.0), Vector2(lead, fy - 8.0), GameState.LAYER_WORLD))
		var m := _measure_at_y(lead, fy)
		if not wall.is_empty() or m.x - m.y < min_squeeze or absf(m.x - fy) > 2.0:
			break
		x = nx
	return x


## Lost you (or heard something): go there, then search the area 8-12 s.
func _start_search(at: Vector2, why: String) -> void:
	_enter(State.SEARCH)
	_set_last_known(at)
	search_reason = why
	_sniffing = false
	_sniff_time = 0.0
	_search_len = randf_range(8.0, 12.0)
	_tape_search = false
	_hurry = true
	_lunge = 0
	if level != null and not _can_get_to(at):
		_search_len = randf_range(3.0, 5.0)             # it can't get there: a short look, then it goes
		_shrug_t = SHRUG_TIME


## It gave up on you because it can't get to you, and it still can't.
func _shrugging(player) -> bool:
	if _shrug_t <= 0.0 or player == null:
		return false
	if _reach_cache_t <= 0.0:
		_reach_cache_t = 0.5
		_reach_cache = _can_get_to(player.global_position)
	if _reach_cache:
		_shrug_t = 0.0                                  # you came round to its side
		return false
	return true


## Can it get to `pos` at all (walk there, or a route through doors/ladders)?
func _can_get_to(pos: Vector2) -> bool:
	if level == null:
		return true
	return _goal_reachable(pos) or not _plan_route(pos).is_empty() or _shut_door_toward(pos) != null


## Off through a door (or up/down a ladder) somewhere else.
func _wander_off() -> void:
	var here := {"sec": _sec_id, "lo": _patrol_min, "hi": _patrol_max, "y": floor_y}
	var options := []
	for pt in _all_portals():
		if _in_span(here, pt["in"]) and _portal_ok(pt):
			options.append(pt)
	if options.is_empty():
		_pick_patrol_point(false)
		return
	var pt: Dictionary = options.pick_random()
	_travel_goal = _near_point(pt["out"], 0.0, 60.0)
	_hurry = false
	_patrol_pause = 0.0


## Lost you. Goes where it last had you, then sniffs about.
func _search(delta: float, lit: bool, player: Player) -> void:
	if _stop_outside > 0.0:
		_stop_outside -= delta
		target_x = global_position.x
		if _perceived:
			_notice(player.global_position, "heard")
		return
	if lit:
		_notice(player.global_position, "light", "saw torch")   # the light came from somewhere
		return
	if _perceived and not _shrugging(player):
		_notice(player.global_position, "heard" if _hears(player) else "saw")
		return
	if not _sniffing:
		target_x = _go_toward(_last_known)
		var there := _goal_reachable(_last_known) and absf(target_x - global_position.x) < 4.0
		var stuck := _route.is_empty() and not _goal_reachable(_last_known) and absf(target_x - global_position.x) < 4.0
		if there or stuck or (_blocked and _state_time > 1.0) or _state_time > 30.0:
			_sniffing = true
			_sniff_next = 0.0
			_hurry = false
		return
	_sniff_time += delta
	_sniff_next -= delta
	if _sniff_next <= 0.0:
		_sniff_next = randf_range(0.9, 1.7)
		var reach := TAPE_SNIFF if _tape_search else 80.0
		target_x = clampf(_last_known.x + randf_range(-reach, reach), _patrol_min, _patrol_max)
	if _sniff_time >= _search_len:
		var was_tape := _tape_search
		_enter(State.PATROL)
		search_reason = ""
		if was_tape:
			_wander_off()                              # nothing here: back out the way it came
			_hurry = true                              # (one quick pass by the cupboard)
			return
		if level != null and not _can_get_to(_last_known):
			_shrug_t = SHRUG_TIME
			_wander_off()                              # it couldn't get to you: it goes
		else:
			_pick_patrol_point(false)


## Something gave you away: freeze, snap the head round, sting, then come.
func _notice(at: Vector2, reason := "", why := "") -> void:
	if puppet or state == State.NOTICED or state == State.CHASE:
		return
	notice_reason = reason
	notice_why = why if why != "" else _why_for(reason)
	var hp = GameState.player
	if hp != null and hp.is_hidden and hp.hiding_spot != null and absf(at.x - hp.hiding_spot.global_position.x) < 40.0:
		hp.hiding_spot.seen_going_in = true          # it heard you in there
	GameState.mark_encounter("thing", "thing", 15.0)
	_set_last_known(at)
	_light_seen = 0.0
	_enter(State.NOTICED)
	if level != null and level.get("voice") != null and not puppet:
		level.voice.on_thing_noticed(self, at)
	target_x = global_position.x
	if absf(at.x - global_position.x) > 2.0:
		dir = 1 if at.x > global_position.x else -1
	_snap_target = _head_target_angle()    # snaps round in two frames, no easing
	_snap_frames = 2
	if _chest_dyn != null:
		_chest_dyn.kick(Vector2(0, -70.0 * K))   # a jolt through the whole body
		_pelvis_dyn.kick(Vector2(0, -25.0 * K))
	# Round 2: in zone 3+ the world goes silent for 3-5 s (hum, drips, false
	# alarms, drone). All you hear is it coming. Then the sound creeps back.
	if GameState.zone >= 3 and GameState.pacing != null:
		GameState.pacing.hush(randf_range(3.0, 5.0), false)
	if _notice_cooldown <= 0.0:
		_notice_cooldown = 4.0
		AudioDirector.hush_drone(0.8)
		# It sees you: the sting, and its scream, close and clear (phase D).
		AudioDirector.play_at("notice", _center(), 0.0, 0.04, 700.0)
		AudioDirector.sting(-6.0)
		AudioDirector.play_at("scream", _center() + Vector2(0, -10), -1.0, 0.06, 1000.0, 1.05)
		screams += 1
	var p = GameState.player
	if p != null and p.global_position.distance_to(global_position) < 450.0:
		p.shake(2.0, 0.3)


func _set_last_known(at: Vector2) -> void:
	_last_known = at
	_last_known_age = 0.0


## A notice reason in plain words.
func _why_for(reason: String) -> String:
	var p = GameState.player
	match reason:
		"heard":
			if p != null and p.is_hidden:
				return "heard you breathing"
			return "heard running" if p != null and p.running else "heard footsteps"
		"noise":
			match GameState.last_noise_kind:
				"switch":
					return "heard switch"
				"boards":
					return "heard the boards"
				"running":
					return "heard running"
				"climbing":
					return "heard you on the stairs"
				"gasp":
					return "heard you gasp"
			return "heard footsteps"
		"light":
			return "light held on it"
		"touch":
			return "walked into you"
		"woke hunting":
			return "woke up hunting you"
		"saw":
			return "saw your torch" if GameState.torch != null and GameState.torch.is_on else "saw you move"
	return reason if reason != "" else "none"


## Everything the F3 overlay shows, in plain words.
func debug_info() -> Dictionary:
	var p = GameState.player
	var torch_on: bool = GameState.torch != null and GameState.torch.is_on
	var words := {State.DORMANT: "Asleep", State.PATROL: "Patrolling", State.NOTICED: "Noticed you",
			State.CHASE: "Chasing", State.FROZEN: "Frozen (lit)", State.SEARCH: "Searching"}
	var st: String = words[state]
	if watching_water:
		st = "Watching you (at the water's edge, won't go in)"
	if state == State.CHASE and _anger >= 2:
		st = "Enraged"
	var can_see := false
	var can_hear := false
	var dist := 0.0
	if p != null:
		can_see = state != State.DORMANT and _sees(p)
		can_hear = state != State.DORMANT and _hears(p)
		dist = global_position.distance_to(p.global_position)
	# Does it know where you are? 2 = yes, 1 = last seen / searching, 0 = no.
	var level := 0
	match state:
		State.NOTICED:
			level = 2
		State.CHASE, State.FROZEN:
			level = 2 if _perceived else 1
		State.SEARCH:
			level = 1
	var knows := "NO"
	if level == 2:
		knows = "YES"
	elif level == 1:
		knows = "LAST SEEN %.1f s ago at (%d, %d)" % [_last_known_age, int(_last_known.x), int(_last_known.y)]
	var why := "none"
	if level > 0:
		why = notice_why if notice_why != "" else _why_for(notice_reason)
		if (state == State.CHASE or state == State.FROZEN) and _perceived and p != null:
			if can_see:
				why = "saw torch" if torch_on else "saw you"
			elif can_hear:
				why = "heard running" if p.running else "heard footsteps"
	elif state == State.PATROL and _light_seen > 0.05:
		why = "light on it (%.1f of %.1f s)" % [_light_seen, light_notice_time]
	var next := ""
	match state:
		State.DORMANT:
			if _wake_left > 0.0:
				next = "waking up in %.1f s%s" % [_wake_left, " - already hunting" if _wake_chase else ""]
			else:
				next = "asleep until the level wakes it"
		State.PATROL:
			if _light_seen > 0.05:
				next = "noticing your light in %.1f s" % maxf(0.0, light_notice_time - _light_seen)
			elif _patrol_pause > 0.0:
				next = "listening, moving on in %.1f s" % _patrol_pause
			else:
				next = "walking to x=%d" % int(_patrol_goal)
			if _travel_goal != Vector2.INF:
				next = "heading for your area%s" % ((" (%d door%s on the way)" % [_route.size(), "" if _route.size() == 1 else "s"]) if not _route.is_empty() else "")
			elif stalking:
				next += "; comes looking for you in %d s" % int(ceilf(_director_t))
		State.NOTICED:
			next = "charging in %.1f s" % maxf(0.0, notice_time - _state_time)
		State.CHASE:
			if _lurch_left > 0.0:
				next = "lurching at you"
			elif _lunge == 1:
				next = "LUNGE wind-up (sprint!)"
			elif _lunge == 2:
				next = "LUNGING"
			elif _lunge == 3:
				next = "recovering from a lunge"
			elif _perceived:
				next = "running you down (%d px/s)%s" % [int(_current_speed()), "" if _route.is_empty() else ", through a door"]
			else:
				next = "lost sight of you: searching in %.1f s" % maxf(0.0, lose_time - _unseen)
			if _immune_left > 0.0:
				next += "; the light won't stop it for %.1f s" % _immune_left
		State.FROZEN:
			next = "lurching free in %.1f s" % maxf(0.0, freeze_time - _state_time)
		State.SEARCH:
			if not _sniffing:
				next = "%s: going there (x=%d)%s" % [search_reason if search_reason != "" else "lost you", int(_last_known.x),
						"" if _route.is_empty() else ", through %d door%s" % [_route.size(), "" if _route.size() == 1 else "s"]]
			else:
				next = "searching the area (%s), moving on in %.1f s%s" % [search_reason, maxf(0.0, _search_len - _sniff_time),
						", then back out the door (the tape)" if _tape_search else ""]
	if p != null and p.is_hidden and p.hiding_spot != null:
		if p.hiding_spot.seen_going_in and state != State.DORMANT and _follow_left <= 0.0:
			next = "coming to pull you out of the %s" % p.hiding_spot.kind
		elif _stop_outside > 0.0:
			next = "stopped outside your hiding spot, moving on in %.1f s" % _stop_outside
	if _climbing:
		next = "climbing the ladder (%s)" % ("up" if _climb_to < global_position.y else "down")
	elif _entering != null:
		next = "ducking into a door"
	if _follow_left > 0.0:
		st = "Behind the door (following you)"
		next = "coming through the door after you in %.1f s%s" % [_follow_left, " - the door's opening" if _follow_creaked else ""]
	var sight := 0.0
	if state != State.DORMANT and _follow_left <= 0.0:
		sight = sight_torch if torch_on else (sight_dark if state == State.CHASE else 0.0)
	var hearing := 0.0
	if p != null and state != State.DORMANT:
		hearing = p.hearing_radius()
	return {"state": st, "knows": knows, "knows_level": level, "why": why, "can_see": can_see,
			"can_hear": can_hear, "distance": dist, "next": next, "sight": sight, "hearing": hearing,
			"eye": global_position + (_body_points().eye as Vector2), "last_known": _last_known}


## You got into a hiding spot. Did it see you go in? (You weren't hidden yet:
## sight works as normal.) Staring at you (noticed) counts, and so does being
## right on your heels while it tracks you. Only HEARING you from further off
## doesn't: break its line of sight, then hide, and it has to come and look
## (it still comes to where it heard you, and still hears you breathe).
const HEELS := 64.0
func _on_player_hiding(spot) -> void:
	if puppet or state == State.DORMANT or GameState.player == null or _follow_left > 0.0:
		return                                   # (behind a door it can't see you hide)
	var p = GameState.player
	var on_heels: bool = state == State.CHASE and _perceived and absf(p.global_position.x - global_position.x) < HEELS
	var saw: bool = _sees(p) or state == State.NOTICED or on_heels
	if saw:
		spot.seen_going_in = true
		_set_last_known(spot.global_position)


## You're hidden. If it saw you go in (or heard you in there), it comes and
## pulls you out. If not, it might stop outside for a few seconds, then go.
const STOP_OUTSIDE_NEAR := 40.0
func _check_hidden(player, delta: float) -> void:
	_spot_cd = maxf(0.0, _spot_cd - delta)
	if _caught or puppet or not player.is_hidden or player.hiding_spot == null:
		return
	var spot = player.hiding_spot
	var dx: float = absf(spot.global_position.x - global_position.x)
	if spot.seen_going_in and state != State.DORMANT and state != State.FROZEN and dx < 18.0 \
			and absf(spot.global_position.y - global_position.y) < 60.0:
		_caught = true
		notice_why = "pulled you out of the %s" % spot.kind
		GameState.player_caught.emit(self)
		return
	# Only as it ARRIVES (40-56 px out: past the 36 px you can be heard
	# breathing at, at worst). Its cooldown running out while it's already
	# on top of you used to stop it right over you for up to 6 s, longer
	# than a held breath lasts (4 s): caught whatever you did.
	if not spot.seen_going_in and (state == State.PATROL or state == State.SEARCH) and _spot_cd <= 0.0 \
			and dx < 56.0 and dx > STOP_OUTSIDE_NEAR:
		_spot_cd = 20.0
		if randf() < 0.65:
			_stop_outside = randf_range(2.0, 6.0)
			_look_target = signf(spot.global_position.x - global_position.x) * 0.5
			_look_timer = _stop_outside


## Standing over (within 48 px of) a hiding spot you're in, that it didn't see
## you get into.
func _over_hidden_player(player) -> bool:
	return player != null and player.is_hidden and player.hiding_spot != null \
			and not player.hiding_spot.seen_going_in \
			and absf(player.hiding_spot.global_position.x - global_position.x) < 48.0 \
			and absf(player.hiding_spot.global_position.y - global_position.y) < 60.0


## Noise system: boards, levers, footsteps.
func _on_noise(origin: Vector2, radius: float) -> void:
	if puppet or state == State.DORMANT or state == State.FROZEN or state == State.NOTICED or _follow_left > 0.0:
		return
	if watching_water:
		return                  # it knows where you are: out there, where it won't go
	if _ear().distance_to(origin) > radius:
		return
	var kind := GameState.last_noise_kind
	# Your own footsteps, running, climbing, a gasp: that's YOU, it knows.
	# Anything else (a switch, boards, a door): it goes to see what it was.
	var yours: bool = kind in ["footsteps", "running", "climbing", "gasp"]
	match state:
		State.PATROL, State.SEARCH:
			if yours:
				_notice(origin, "noise")
			else:
				_travel_goal = Vector2.INF
				_start_search(origin, "heard %s" % _noise_words(kind))
		State.CHASE:
			if not _perceived:
				_set_last_known(origin)
				_unseen = 0.0


func _noise_words(kind: String) -> String:
	match kind:
		"switch":
			return "a switch"
		"boards":
			return "the boards"
		"door":
			return "a door"
	return "something (%s)" % kind


## Can it hear you? Only depends on how you move (Player.hearing_radius). It
## feels you through the floor, so it's the distance along the tunnel that
## counts, not how high its body is. Crouched and still, you make no sound.
func _hears(player: Player) -> bool:
	if absf(player.global_position.y - global_position.y) > 100.0:
		return false
	var r := player.hearing_radius()
	if r <= 0.0:
		return false            # a held breath is silent, even with it standing right on you (0 <= 0)
	return absf(player.global_position.x - global_position.x) <= r


## Can it see you? Barely in the dark; from far away if your torch is on.
func _sees(player: Player) -> bool:
	if player.is_hidden:
		return player.hiding_spot != null and player.hiding_spot.seen_going_in
	if _duck_mode != 0:
		return false            # folded in a doorway, head down: it can't see past its own body
	if _height() <= BENT_DOUBLE_H:
		return false            # bent double under a low beam, face to the floor: it only hears
	var torch_on: bool = GameState.torch != null and GameState.torch.is_on
	# Hunting you, it keeps you in sight while it has a line to you, light or
	# not: breaking that line is how you lose it. Unaware in the dark, it only
	# catches you moving upright close by.
	var hunting := state == State.CHASE or state == State.NOTICED or state == State.FROZEN
	var reach := 0.0
	if torch_on or hunting:
		reach = sight_torch
	elif absf(player.velocity.x) > 10.0 and not player.crouching:
		reach = SIGHT_MOVING_DARK
	if reach <= 0.0:
		return false
	var eye := global_position + (_body_points().eye as Vector2)
	var chest := player.global_position + Vector2(0, -12.0 if player.crouching else -24.0)
	if eye.distance_to(chest) > reach:
		return false
	var query := PhysicsRayQueryParameters2D.create(eye, chest, GameState.LAYER_WORLD)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## It listens from the pelvis, low down where its legs feel the floor.
func _ear() -> Vector2:
	return global_position + Vector2(0, -_height() * PELVIS)


func _pick_patrol_point(near_player: bool) -> void:
	var lo := _patrol_min
	var hi := _patrol_max
	_patrol_pause = 0.0
	# Now and then it wanders off through a door (or up a ladder) on its own:
	# you hear the door in the next room, and it can turn up anywhere.
	if stalking and not puppet and level != null and randf() < 0.3:
		var here := {"sec": _sec_id, "lo": lo, "hi": hi, "y": floor_y}
		var options := []
		for pt in _all_portals():
			if _in_span(here, pt["in"]) and _portal_ok(pt):
				options.append(pt)
		if not options.is_empty():
			var pt: Dictionary = options.pick_random()
			_travel_goal = _near_point(pt["out"], 0.0, 60.0)
			_hurry = false
			return
	if hi - lo < 40.0:
		_patrol_goal = global_position.x
		return
	var goal := global_position.x
	if near_player and GameState.player != null:
		# Your general area, never your exact spot.
		var px: float = GameState.player.global_position.x
		var side := -1.0 if randf() < 0.5 else 1.0
		goal = px + side * randf_range(120.0, 300.0)
		if goal < lo or goal > hi:
			goal = px - side * randf_range(120.0, 300.0)
	else:
		var p = GameState.player
		for i in 10:
			goal = randf_range(lo, hi)
			if absf(goal - global_position.x) <= 120.0:
				continue
			break
	_patrol_goal = clampf(goal, lo, hi)


## Would walking to `goal` bring it to the player at `px` (on its way to you,
## or ending within 200 px of you)? Once it's already on top of you (within
## 40 px) nothing is blocked: it's leaving, let it.
func _crosses_player(goal: float, px: float) -> bool:
	var x := global_position.x
	if absf(px - x) < 40.0:
		return false
	var ahead := signf(goal - x) == signf(px - x)
	return ahead and (absf(goal - x) >= absf(px - x) - 200.0)


## Where it can get to from here: walk left and right with the same rules as
## _move until a wall, a step, or a gap it can't squeeze into.
func _compute_span() -> void:
	_span_tries += 1
	_patrol_min = _scan(-1)
	_patrol_max = _scan(1)
	if level != null:
		_sec_id = str(level.section_at(global_position).get("id", ""))
	_span_ready = _patrol_max - _patrol_min > 24.0 or _span_tries > 30


func _scan(s: int) -> float:
	var space := get_world_2d().direct_space_state
	var x := global_position.x
	for i in 175:
		var nx := x + float(s) * 8.0
		var lead := nx + float(s) * BODY_HALF_WIDTH
		var eye_level := Vector2(x, floor_y - 8.0)
		var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(
				eye_level, Vector2(lead, floor_y - 8.0), GameState.LAYER_WORLD))
		var m := _measure_at(lead)
		if not wall.is_empty() or m.x - m.y < min_squeeze or absf(m.x - floor_y) > 2.0:
			break
		x = nx
	return x


func _head_target_angle() -> float:
	var p = GameState.player
	var look := _last_known
	if p != null and (state == State.CHASE or state == State.NOTICED) and _perceived:
		look = p.global_position + Vector2(0, -24)
	if p == null and _last_known == Vector2.ZERO:
		return 0.25 * float(dir)
	var base := global_position + Vector2(0, -_height() * SHOULDER)
	var to := look - base
	return clampf(atan2(to.x, -to.y), -1.0, 1.0)


## The eye glint: when the torch points at the eye from up to `glint_range`
## away with clear line of sight, one warm pixel answers back. Works even while
## it sleeps ("the eye far down a tunnel"). The colour is torchlight, not red:
## a seed for the ending.
func _update_glint(delta: float) -> void:
	_glint_check -= delta
	if _glint_check <= 0.0:
		_glint_check = 0.08
		# Within ~30 degrees of the beam (the cone's 20 + 10 of slack).
		_glint_on = not silhouette and _torch_points_at_eye(glint_range, deg_to_rad(10.0))
		if _glint_on and not _seen_once and state != State.DORMANT:
			_seen_once = true
	_glint.visible = _glint_on
	if _glint_on:
		_glint.position = _body_points().eye
		_glint.queue_redraw()


## Now and then the head snaps sideways and back. Wrong movement beats blood.
func _update_twitch(delta: float) -> void:
	_twitch = move_toward(_twitch, 0.0, 3.0 * delta)
	_twitch_timer -= delta
	if _twitch_timer <= 0.0 and state != State.DORMANT and state != State.FROZEN:
		_twitch = randf_range(0.25, 0.45) * (1.0 if randf() < 0.5 else -1.0)
		_twitch_timer = randf_range(0.8, 2.0) if state == State.CHASE else randf_range(2.0, 5.0)


func _torch_points_at_eye(max_range: float, slack: float) -> bool:
	var torch = GameState.torch
	if torch == null or not torch.is_on:
		return false
	var from: Vector2 = torch.global_position
	var eye_local: Vector2 = _body_points().eye
	var to := global_position + eye_local - from
	if to.length() > max_range:
		return false
	var half := deg_to_rad(float(torch.cone_angle_deg)) * 0.5 + slack
	if absf(angle_difference(float(torch.global_rotation), to.angle())) > half:
		return false
	var query := PhysicsRayQueryParameters2D.create(from, from + to, GameState.LAYER_WORLD)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _draw_glint() -> void:
	var flick := 0.8 + 0.2 * sin(_t * 23.0)
	_glint.draw_rect(Rect2(-2, -2, 5, 5), Color(1.0, 0.85, 0.55, 0.12 * flick))
	_glint.draw_rect(Rect2(-1, 0, 3, 1), Color(1.0, 0.90, 0.65, 0.5 * flick))
	_glint.draw_rect(Rect2(0, -1, 1, 3), Color(1.0, 0.90, 0.65, 0.5 * flick))
	_glint.draw_rect(Rect2(0, 0, 1, 1), Color(1.0, 0.97, 0.85, flick))


## A beam pointed its way from well beyond the distance it lights still counts
## as "the torch on it": some of the danger is looking for it.
func _beam_points_at_me() -> bool:
	return _torch_points_at_eye(light_sight_range, 0.2)


func _current_speed() -> float:
	var base := 0.0
	if speed_override >= 0.0:
		base = speed_override
	else:
		match state:
			State.PATROL:
				base = patrol_speed * (1.35 if _hurry else 1.0)
			State.SEARCH:
				base = search_speed
			State.CHASE:
				base = chase_speed * (1.0 + 0.06 * float(_anger))
				if _lurch_left > 0.0:
					base *= 1.7
				if _lunge == 2:
					base = LUNGE_DIST * _lunge_mult() / LUNGE_STRIKE
				elif _lunge != 0:
					base = 0.0
	# The stalker keeps one pace (it's small enough now); only the tightest
	# tunnels slow it a little.
	return base * (0.85 if gap < 60.0 and speed_override < 0.0 else 1.0)


func _move(delta: float) -> void:
	_moving = false
	var speed := _current_speed()
	if speed <= 0.0:
		return
	var dx := target_x - global_position.x
	if absf(dx) < 2.0:
		return
	var step_dir := 1 if dx > 0.0 else -1
	dir = step_dir
	var advance := minf(speed * delta, absf(dx))
	var lead := float(step_dir) * (advance + BODY_HALF_WIDTH)
	# 1) Wall straight ahead?
	var space := get_world_2d().direct_space_state
	var eye_level := Vector2(global_position.x, floor_y - 8.0)
	var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(
			eye_level, eye_level + Vector2(lead, 0), GameState.LAYER_WORLD))
	# 2) Is the space ahead tall enough to squeeze into, with the same floor?
	var ahead := _measure_at(global_position.x + lead)
	_blocked = not wall.is_empty() or ahead.x - ahead.y < min_squeeze \
			or absf(ahead.x - floor_y) > 2.0
	if _blocked:
		_force_door(step_dir)
		return
	global_position.x += float(step_dir) * advance
	_moving = true
	_refresh_space()


## A shut heavy door in its way while it's after you (or something): it forces
## it open. Only the climax's final door stops it (that's a back-wall door).
func _force_door(step_dir: int) -> void:
	if level == null or puppet or not (state == State.CHASE or state == State.SEARCH or _travel_goal != Vector2.INF):
		return
	for hd in level._doors.values():
		if not hd.is_open and absf(hd.global_position.x - (global_position.x + float(step_dir) * 10.0)) < 22.0 \
				and absf(hd.global_position.y - global_position.y) < 40.0:
			hd.open()
			AudioDirector.play_at("crack", hd.global_position + Vector2(0, -30), 0.0, 0.1, 900.0, 0.6)
			_respan_t = 1.2                                # the way on opens up


## A shut heavy door between it and `goal`, right at the end of its floor.
func _shut_door_toward(goal: Vector2):
	if level == null:
		return null
	var s := signf(goal.x - global_position.x)
	for hd in level._doors.values():
		if hd.is_open or absf(hd.global_position.y - floor_y) > 40.0:
			continue
		var hx: float = hd.global_position.x
		if signf(hx - global_position.x) == s and absf(hx - global_position.x) < absf(goal.x - global_position.x) \
				and hx >= _patrol_min - 24.0 and hx <= _patrol_max + 24.0:
			return hd
	return null


## Returns Vector2(floor_y, ceiling_y) at world x.
func _measure_at(x: float) -> Vector2:
	return _measure_at_y(x, floor_y)


func _measure_at_y(x: float, fy: float) -> Vector2:
	var space := get_world_2d().direct_space_state
	var from := Vector2(x, fy - 6.0)
	var down := space.intersect_ray(PhysicsRayQueryParameters2D.create(
			from, from + Vector2(0, 48), GameState.LAYER_WORLD))
	var f := fy
	if not down.is_empty():
		var dp: Vector2 = down.position
		f = dp.y
	var up_from := Vector2(x, f - 1.0)
	var up := space.intersect_ray(PhysicsRayQueryParameters2D.create(
			up_from, up_from + Vector2(0, -400), GameState.LAYER_WORLD))
	var c := f - 400.0
	if not up.is_empty():
		var upos: Vector2 = up.position
		c = upos.y
	return Vector2(f, c)


func _refresh_space() -> void:
	var m := _measure_at(global_position.x)
	floor_y = m.x
	ceil_y = m.y
	global_position.y = floor_y
	gap = clampf(floor_y - ceil_y, 16.0, max_gap)


## Its current height: as tall as the tunnel lets it be.
func _height() -> float:
	var h := clampf(gap - HEADROOM, 40.0, NATURAL_H)
	if _duck_body > 0.0:
		h = lerpf(h, DUCK_H, _duck_body)          # folded down to go through a doorway
	return h


## The catch box. Unaware or searching, only the torso counts (pelvis up), so a
## crouched player can be underneath it. Hunting, it reaches all the way down.
func _update_shape() -> void:
	var h := _height()
	var top := -h
	var bottom := -h * PELVIS
	if state == State.CHASE:
		bottom = -2.0
	_shape.size = Vector2(BODY_HALF_WIDTH * 2.0, bottom - top)
	$Shape.position = Vector2(0, (top + bottom) * 0.5)


## Its footsteps carry: you can always roughly tell where it is by ear. In
## your room they're clear; through a wall (another room) they're muffled.
func _tap(pos: Vector2, vol: float):
	if _hush_t > 0.0:
		return null                                    # the silence after you lose it
	var near := _same_room_as_player()
	var pl = AudioDirector.play_at("tap", pos, vol + (0.0 if near else -2.0), 0.2, 1100.0)
	if pl != null:
		pl.attenuation = 1.1
		if not near:
			pl.bus = AudioDirector.MUFFLED_BUS
	return pl


func _same_room_as_player() -> bool:
	var p = GameState.player
	if p == null or level == null or _sec_id == "":
		return true
	return str(level.section_at(p.global_position).get("id", "")) == _sec_id


func _update_audio(delta: float) -> void:
	if _hush_t > 0.0:
		scrape.volume_db = -80.0
		_breath.volume_db = -80.0
		return
	# The drag carries far too, muffled through the walls.
	scrape.max_distance = 950.0
	scrape.attenuation = 1.1
	scrape.bus = AudioDirector.CREATURE_WORLD_BUS if _same_room_as_player() else AudioDirector.MUFFLED_BUS
	# Silence when it stops is part of the scare: it's frozen, or it's listening.
	var target_db := -60.0
	if _moving:
		var loud := clampf(_current_speed() / 50.0, 0.25, 1.0)
		if gap < 64.0:
			loud = minf(loud * 1.4, 1.0)   # squeezed: skin dragging on the ceiling
		target_db = linear_to_db(loud) - 4.0
		scrape.pitch_scale = 0.8 + _current_speed() / 160.0
	scrape.volume_db = lerpf(scrape.volume_db, target_db, clampf(delta * 6.0, 0.0, 1.0))

	# Breathing: close and NOT lit. Fades in over ~2 s, out over ~1 s.
	var breath_db := -60.0
	if GameState.player != null and not GameState.is_lit(self) \
			and _center().distance_to(GameState.player.global_position) < BREATH_RANGE:
		breath_db = -3.0
	var fade := 30.0 if breath_db > _breath.volume_db else 60.0
	_breath.volume_db = move_toward(_breath.volume_db, breath_db, fade * delta)

	# Dust off the ceiling while it scrapes along pressed up into it.
	var crammed := smoothstep(0.15, 0.5, 1.0 - _height() / NATURAL_H)
	_dust.emitting = _moving and crammed > 0.3 and not silhouette
	var chest_x := 0.0
	if _chest_dyn != null:
		chest_x = (_chest_dyn.y as Vector2).x - global_position.x
	_dust.position = Vector2(chest_x, -_height() + 3.0)
	_dust.emission_rect_extents = Vector2(16.0 * K * _wscale(), 1)

	# A wet gurgle from the body every 4-10 s while it moves. Quiet.
	if _moving:
		_gurgle_timer -= delta
		if _gurgle_timer <= 0.0:
			_gurgle_timer = randf_range(4.0, 10.0)
			AudioDirector.play_at("gurgle", _center(), -12.0, 0.08, 380.0)


func _check_events(player_pos: Vector2) -> void:
	if puppet:
		return
	# Scripted torch flicker the first time it gets close.
	if not _flickered and state != State.DORMANT and global_position.distance_to(player_pos) < 150.0:
		_flickered = true
		if GameState.torch != null:
			GameState.torch.flicker(0.5)


func _check_catch() -> void:
	if _caught or puppet or state == State.DORMANT:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			if body.is_hidden:
				return                                   # see _check_hidden
			if state == State.PATROL:
				_notice(body.global_position, "touch")   # walked into it: it knows now
			elif state != State.NOTICED:
				_caught = true
				GameState.player_caught.emit(self)
			return


func _center() -> Vector2:
	return global_position + Vector2(0, -_height() * 0.6)


# --------------------------------------------------------------------------- rig
# Procedural animation in layers (the toolkit is in scripts/anim):
#  1. LEGS: two-bone IK from each hip to a foot planted in WORLD space. Bones
#     keep their length, so knees rise and fold instead of legs stretching like
#     rubber. Feet step in two alternating groups (a wave gait) on arcs, after a
#     beat of hesitation, testing the floor now and then. Hunting, it stops
#     bothering with the gait: legs thrown forward and slammed down.
#  2. BODY: the pelvis and the chest are springs (Dyn) chasing where the legs
#     carry them, in world space, so they have weight: a start lags, a stop
#     overshoots and settles, the chest whips after the pelvis, every footfall
#     jolts up through it, legs in the air make it sag.
#  3. HEAD: a spring with anticipation (it dips the wrong way for a beat before
#     it looks somewhere new). Glances and holds while it wanders, listens your
#     way when it stops, sniffs in jerks when it searches, snaps round and
#     wobbles when it notices you, and hangs dead still in the air, locked on
#     you, while the body bobs under it when it hunts.
#  4. ARMS: verlet chains pulled towards the posed arm: the blades swing, trail
#     behind when it lurches, and drag along the floor.
#  5. ACTING: pose targets per state: hunched asleep; low and listening; the
#     wind-up when it notices you (a jolt upright, then it coils and rears back,
#     blades lifting); pitched forward when it hunts; frozen in the light it
#     strains on the spot, updating on threes like stop-motion.

var _night_node: Node2D
var _pelvis_dyn: Dyn
var _chest_dyn: Dyn
var _head_dyn: Dyn
var _sink_dyn: Dyn
var _raise_dyn: Dyn
var _arm_chains: Array = []
var _vx := 0.0                 # how fast it's really moving (px/s), smoothed
var _prev_x := 0.0
var _last_group := 0           # the gait group that stepped last
var _look_timer := 0.0
var _look_target := 0.0
var _breath_phase := 0.0
var _tremble := Vector2.ZERO   # frozen: the strain, updated every third frame
var _tremble_frame := 0
var _chest_rest := Vector2.ZERO
var _arm_raise := 0.0
var _sink := 0.0
var _night := false


func _init_legs() -> void:
	_legs.clear()
	# Gait groups alternate along the skirt, so each group has legs on both sides.
	var order: Array = range(LEG_LAYOUT.size())
	order.sort_custom(func(a, b): return float(LEG_LAYOUT[a][0]) < float(LEG_LAYOUT[b][0]))
	var spread := _spread()
	var rng := RandomNumberGenerator.new()
	for i in LEG_LAYOUT.size():
		var l: Array = LEG_LAYOUT[i]
		var rest: float = float(l[0]) * K
		var k: float = l[2]
		var side := signf(rest)
		rng.seed = 7919 + i
		# Bone lengths from the pose at full height: the thigh angles down and
		# out (a skirt, like the concept), the knee juts outward, a long shin
		# comes back in to the point.
		var root := Vector2(side * clampf(absf(rest) * 0.22, 3.0 * K, 12.0 * K), -NATURAL_H * PELVIS + 2.0 * K)
		var to := Vector2(rest, 0.0) - root
		var d := to.length()
		var below := atan2(to.y, absf(to.x))
		var bend := maxf(below - deg_to_rad(22.0 + 12.0 * k), deg_to_rad(8.0))
		var a := d * (0.46 + 0.06 * k)
		var b := sqrt(maxf(a * a + d * d - 2.0 * a * d * cos(bend), 1.0))
		var foot := Vector2(global_position.x + rest * spread, floor_y)
		_legs.append({"rest": rest, "back": l[1], "k": k, "side": side,
				"group": order.find(i) % 2, "a": a, "b": b,
				"kinks": [rng.randf_range(1.2, 2.2) * K, -rng.randf_range(1.0, 2.0) * K, rng.randf_range(1.0, 2.2) * K],
				"foot": foot, "from": foot, "to": foot, "t": 1.0, "dur": 0.3, "lift": 6.0 * K,
				"style": 0, "wait": -1.0, "taps": 0, "twitch_left": 0.0})
	_init_rig()


## Width scale: squashed into a low tunnel it gets a little narrower too (so it
## stays the same creature, crammed in, not a squat crab).
func _wscale() -> float:
	return lerpf(_height() / NATURAL_H, 1.0, 0.4)


## Legs splay wider the more it's squashed.
func _spread() -> float:
	return _wscale() * (1.0 + 0.35 * (1.0 - _height() / NATURAL_H))


## Bones shrink a little in low tunnels, but less than the body: the knees fold
## up towards the ceiling.
func _leg_scale() -> float:
	return lerpf(0.5, 1.0, _height() / NATURAL_H)


## 0 = standing free .. 1 = crammed, bent forward under the ceiling.
func _fwd() -> float:
	var f := smoothstep(0.05, 0.25, 1.0 - _height() / NATURAL_H)
	return maxf(f, _duck_head)                # ducking: the head goes first, down and forward


func _shoulder_y(h: float) -> float:
	return lerpf(-h * SHOULDER, -(h - 5.0 * K), _fwd())


## Springs and chains back to rest at the current spot.
func _init_rig() -> void:
	var gp := global_position
	var h := _height()
	_prev_x = gp.x
	_vx = 0.0
	var pelvis := gp + Vector2(0, -h * PELVIS)
	var chest := gp + Vector2(0, _shoulder_y(h))
	if _pelvis_dyn == null:
		_pelvis_dyn = Dyn.new(2.2, 0.45, 0.0, pelvis)    # heavy, settles
		_chest_dyn = Dyn.new(1.5, 0.32, 0.0, chest)      # whips after the pelvis
		_head_dyn = Dyn.new(1.5, 0.45, -0.6, 0.0)
		_sink_dyn = Dyn.new(1.8, 0.6, 0.0, 0.0)
		_raise_dyn = Dyn.new(2.5, 0.5, 0.0, 0.0)
	_pelvis_dyn.reset(pelvis)
	_chest_dyn.reset(chest)
	_head_dyn.reset(_head_angle)
	_sink_dyn.reset(0.0)
	_raise_dyn.reset(0.0)
	_sink = 0.0
	_arm_raise = 0.0
	_chest_rest = chest - gp
	_arm_chains.clear()
	var b := _body_points()
	for arm in b.arms:
		var ch := VerletChain.new()
		ch.setup(_arm_pose(arm, gp))
		ch.floor_y = floor_y - 0.5
		_arm_chains.append(ch)


func _update_legs(delta: float) -> void:
	_update_pose(delta)
	var chase := state == State.CHASE
	var lurch := _lurch_left > 0.0
	var search := state == State.SEARCH
	var still := state == State.FROZEN or state == State.NOTICED or state == State.DORMANT
	var max_stepping := 7 if lurch else (5 if chase else 4)
	var spread := _spread()
	var gp := global_position
	var lead := 0.12 if chase else 0.3            # feet land ahead of where it's going
	var threshold := (15.0 if chase else (9.0 if search else 11.0)) * K * maxf(_wscale(), 0.7)
	var stepping := 0
	var busy := [0, 0]
	var due := [0, 0]
	var desired := []
	for leg in _legs:
		var dx: float = gp.x + float(leg.rest) * spread + _vx * lead
		desired.append(dx)
		if float(leg.t) < 1.0:
			stepping += 1
			busy[int(leg.group)] += 1
		elif not still and absf((leg.foot as Vector2).x - dx) > threshold:
			due[int(leg.group)] += 1
	for i in _legs.size():
		var leg: Dictionary = _legs[i]
		if float(leg.t) < 1.0:
			_advance_step(leg, delta)
			continue
		var foot: Vector2 = leg.foot
		foot.y = floor_y
		leg.foot = foot
		if float(leg.twitch_left) > 0.0:
			leg.twitch_left = float(leg.twitch_left) - delta
			if float(leg.twitch_left) <= 0.0 and not bool(leg.back):
				_tap(foot, -18.0)
		var dx: float = desired[i]
		if still or absf(foot.x - dx) <= threshold:
			leg.wait = -1.0
			continue
		if stepping >= max_stepping:
			continue
		var g := int(leg.group)
		if not chase and not lurch:
			# The wave gait: a group only lifts while the other is planted, and
			# takes turns with it.
			if busy[1 - g] > 0:
				continue
			if g == _last_group and due[1 - g] > 0 and busy[g] == 0:
				continue
		if float(leg.wait) < 0.0:
			leg.wait = randf_range(0.0, 0.04) if chase or lurch else randf_range(0.0, 0.3)   # a beat of hesitation
		leg.wait = float(leg.wait) - delta
		if float(leg.wait) > 0.0:
			continue
		var ahead := signf(dx - foot.x)
		var to := Vector2(dx + ahead * (threshold * 0.45 + randf_range(-1.0, 3.0) * K), floor_y)
		if chase or lurch:
			to.x += randf_range(-5.0, 5.0) * K          # slammed down, not placed
		leg.from = foot
		leg.to = to
		leg.style = 1 if chase or lurch else 0
		var base_dur := 0.09 if lurch else (0.12 if chase else (0.26 if search else 0.36))
		leg.dur = base_dur * randf_range(0.8, 1.25)
		leg.lift = (randf_range(9.0, 15.0) if chase or lurch else randf_range(4.5, 8.0)) * K * maxf(_wscale(), 0.6)
		leg.taps = randi_range(1, 2) if state == State.PATROL and randf() < 0.3 else 0
		leg.t = 0.0
		leg.wait = -1.0
		busy[g] += 1
		stepping += 1
		_last_group = g


## One step along its arc. Wandering, it PLACES a foot: up quickly, a hang, set
## down deliberately. Hunting, it throws it forward and slams it down.
func _advance_step(leg: Dictionary, delta: float) -> void:
	var k := minf(1.0, float(leg.t) + delta / float(leg.dur))
	leg.t = k
	var from: Vector2 = leg.from
	var to: Vector2 = leg.to
	var ex: float
	var ey: float
	if int(leg.style) == 1:
		ex = 1.0 - (1.0 - k) * (1.0 - k)
		ey = sin(PI * minf(k * 1.15, 1.0))
	else:
		ex = smoothstep(0.0, 1.0, k)
		ey = pow(sin(PI * k), 0.6)
	var p := from.lerp(to, ex)
	p.y = floor_y - float(leg.lift) * ey
	leg.foot = p
	if k < 1.0:
		return
	leg.foot = Vector2(to.x, floor_y)
	# The footfall travels up into the body.
	var slam := int(leg.style) == 1
	_pelvis_dyn.kick(Vector2(0, (16.0 if slam else 6.0) * K))
	_chest_dyn.kick(Vector2(0, (9.0 if slam else 3.0) * K))
	if not bool(leg.back):
		_tap(leg.foot, -15.0)
	# Testing the floor: tap... tap... then it commits.
	if int(leg.taps) > 0:
		leg.taps = int(leg.taps) - 1
		leg.from = leg.foot
		leg.to = leg.foot
		leg.dur = 0.13
		leg.lift = randf_range(2.5, 4.0) * K
		leg.style = 0
		leg.t = 0.0


## Standing still it is STILL, except that now and then one or two legs
## twitch, all at once, for no reason.
func _update_idle_twitch(delta: float) -> void:
	if _moving or state == State.FROZEN or state == State.CHASE:
		return
	_idle_twitch -= delta
	if _idle_twitch > 0.0:
		return
	_idle_twitch = randf_range(1.8, 6.0)
	for i in randi_range(1, 2):
		var leg: Dictionary = _legs[randi() % _legs.size()]
		leg.twitch_left = randf_range(0.08, 0.18)


## Head target for looking around: hold, then somewhere new. `toward` (+1/-1):
## most of the time it turns that way (listening towards you).
func _glance(delta: float, base: float, spread: float, tmin: float, tmax: float, toward := 0.0) -> float:
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(tmin, tmax)
		if toward != 0.0 and randf() < 0.6:
			_look_target = toward * randf_range(0.35, 0.65)
		else:
			_look_target = base + randf_range(-spread, spread)
	return _look_target


## The acting: what the body wants to do in this state, fed through springs.
func _update_pose(delta: float) -> void:
	if _pelvis_dyn == null:
		_init_legs()
	var gp := global_position
	# Teleported (respawn, relocate, a test): start over instead of whipping
	# across the map.
	if absf(gp.x - _prev_x) > 60.0:
		_init_legs()
	var vx := (gp.x - _prev_x) / maxf(delta, 0.0001)
	_prev_x = gp.x
	_vx = lerpf(_vx, vx, clampf(delta * 10.0, 0.0, 1.0))
	var h := _height()
	var to_player := float(dir)
	var p = GameState.player
	if p != null and absf(p.global_position.x - gp.x) > 2.0:
		to_player = signf(p.global_position.x - gp.x)

	var sink := 0.0          # px the body lowers (hunch, coil); < 0 rises
	var lean := 0.0          # px the chest leans (+ = right)
	var raise := 0.0         # 0..1: blades lifted off the floor
	var head := 0.0          # head-stalk angle it wants
	var style := 0           # head: 0 wandering, 1 locked on, 2 sniffing
	var breath_rate := 1.8
	match state:
		State.DORMANT:
			sink = h * 0.07                                   # hunched, asleep
			head = float(dir) * 0.75
			breath_rate = 1.0
		State.PATROL:
			if _moving:
				sink = 2.0 * K
				lean = float(dir) * 2.0 * K
				head = _glance(delta, float(dir) * 0.12, 0.35, 1.6, 4.0)
			else:
				# Stopped: it LISTENS. The head tilts and holds, usually your way.
				sink = 3.5 * K
				head = _glance(delta, 0.0, 0.5, 2.0, 5.0, to_player)
		State.NOTICED:
			style = 1
			head = _head_target_angle()
			breath_rate = 4.0
			if _state_time < 0.14:
				sink = -3.0 * K                               # a jolt: it straightens
			else:
				sink = 7.0 * K                                # then it coils, rearing back
				lean = -to_player * 4.0 * K
				raise = 1.0                                   # blades come up off the floor
		State.CHASE:
			style = 1
			head = _head_target_angle()
			sink = 4.0 * K                                    # low, pitched forward
			lean = float(dir) * 5.0 * K
			raise = 0.45
			breath_rate = 4.8
			if _lunge == 1:
				sink = 7.0 * K                                # the wind-up: coiled, blades up
				lean = -float(_lunge_dir) * 5.0 * K
				raise = 1.0
			elif _lunge == 2:
				sink = 2.0 * K                                # thrown forward
				lean = float(_lunge_dir) * 10.0 * K
				raise = 0.3
		State.FROZEN:
			style = 1
			head = _head_angle
			breath_rate = 6.5                                 # held: shallow and fast
		State.SEARCH:
			style = 2
			var side := float(dir)
			if absf(_last_known.x - gp.x) > 4.0:
				side = signf(_last_known.x - gp.x)
			head = _glance(delta, side * 0.25, 0.5, 0.35, 0.9)
			sink = 5.0 * K
			lean = float(dir) * 2.0 * K
			raise = 0.15
			breath_rate = 3.2
	if _climbing:
		raise = 1.0                                       # blades hooked over the rungs
		sink = 0.0
	# Breathing: irregular, and now and then one too deep (see _breath_amt()).
	_breath_phase += delta * breath_rate * (1.0 + 0.3 * sin(_t * 0.41) + 0.15 * sin(_t * 1.7))

	if state == State.FROZEN:
		# Held in the light: nothing eases. It strains on the spot, on threes.
		_tremble_frame += 1
		if _tremble_frame % 3 == 0:
			_tremble = Vector2(randf_range(-0.9, 0.9), randf_range(-0.6, 0.6))
		return
	_tremble = Vector2.ZERO

	# Legs in the air make it sag; it shifts its weight onto the planted side.
	var lifted := 0
	var shift := 0.0
	for leg in _legs:
		if float(leg.t) < 1.0:
			lifted += 1
			shift -= float(leg.side)
	_sink = _sink_dyn.update(delta, sink + float(lifted) * 0.5 * K)
	_arm_raise = _raise_dyn.update(delta, raise)
	var fwd := _fwd()
	var pelvis_t := gp + Vector2(lean * 0.35 + shift * 0.4 * K, -h * PELVIS + _sink * 0.8)
	_chest_rest = Vector2(lean + (pelvis_t.x - gp.x) * 0.5,
			_shoulder_y(h) + _sink * (0.1 if fwd > 0.5 else 0.4) - _breath_amt() * 0.8)
	_pelvis_dyn.update(delta, pelvis_t)
	_chest_dyn.update(delta, gp + _chest_rest)
	if _kick != 0.0:
		# Out of a freeze: a lurch, all at once.
		_chest_dyn.kick(Vector2(_kick * 22.0 * K, -30.0 * K))
		_pelvis_dyn.kick(Vector2(_kick * 12.0 * K, 0.0))
		_kick = 0.0

	match style:
		1:
			_head_dyn.set_params(6.0, 0.55, 0.0)             # locked on: tight
		2:
			_head_dyn.set_params(5.0, 0.45, 0.0)             # sniffing: quick jerks
		_:
			_head_dyn.set_params(1.5, 0.45, -0.6)            # wandering: anticipation, overshoot
	if _snap_frames > 0:
		# It noticed you: round in two frames, no easing, then a wobble.
		_head_angle = lerpf(_head_angle, _snap_target, 0.5 if _snap_frames == 2 else 1.0)
		_snap_frames -= 1
		_head_dyn.reset(_head_angle)
		if _snap_frames == 0:
			_head_dyn.kick(3.0 if _snap_target >= 0.0 else -3.0)
	else:
		_head_angle = _head_dyn.update(delta, head)
	_update_idle_twitch(delta)

	# Arms: verlet chains pulled towards the pose.
	var b := _body_points()
	for i in _arm_chains.size():
		var ch: VerletChain = _arm_chains[i]
		var pose := _arm_pose(b.arms[i], gp)
		ch.set_lengths_from(pose)
		ch.floor_y = floor_y - 0.5
		match state:
			State.CHASE:
				ch.stiffness = 0.32
			State.NOTICED:
				ch.stiffness = 0.5
			_:
				ch.stiffness = 0.14
		ch.step(delta, pose[0], pose)


## 0..1: slow, irregular, and now and then one breath far too deep.
func _breath_amt() -> float:
	var deep := 1.7 if sin(_t * 0.13 + 2.0) > 0.93 else 1.0
	return (sin(_breath_phase) * 0.5 + 0.5) * deep


## Key body points in local space, shared by drawing, light probes and senses.
func _body_points() -> Dictionary:
	var h := _height()
	var c := 1.0 - h / NATURAL_H                          # 0 = free, ~0.6 = crammed
	var w := _wscale()
	var fwd := _fwd()
	var gp := global_position
	var pelvis := Vector2(0, -h * PELVIS)
	var shoulders := Vector2(0, _shoulder_y(h))
	if _pelvis_dyn != null:
		pelvis = (_pelvis_dyn.y as Vector2) - gp + _tremble
		shoulders = (_chest_dyn.y as Vector2) - gp + _tremble * 1.6
	shoulders.y = maxf(shoulders.y, -gap + 4.0)           # never through the ceiling
	pelvis.y = maxf(pelvis.y, shoulders.y + 8.0 * K)
	var sw := 16.0 * K * w                                 # shoulder half-width
	# Head-stalk. While it hunts, the head hangs dead still in the air, locked
	# on you, while the body bobs and lurches underneath it.
	var head_base := shoulders + Vector2(0, -2.0 * K)
	if state == State.CHASE or state == State.NOTICED:
		head_base = Vector2(_chest_rest.x, maxf(_chest_rest.y, -gap + 4.0) - 2.0 * K) + _tremble
	var head_len := h * 0.21 + fwd * 6.0 * K
	var tilt := _head_angle + _twitch
	var room := maxf(4.0, gap - 3.0 + head_base.y)        # px from the head base to the ceiling
	if fwd < 0.5 and cos(tilt) * head_len > room:
		var bend := acos(clampf(room / head_len, 0.0, 1.0))
		var s := signf(tilt) if absf(tilt) > 0.05 else float(dir)
		tilt = s * maxf(absf(tilt), bend)
	if fwd > 0.0:
		# Crammed: the head hangs down in front of its chest, towards you.
		var hang_side := signf(tilt) if absf(tilt) > 0.05 else float(dir)
		tilt = lerpf(tilt, hang_side * (PI - 0.35) + _head_angle * 0.3, fwd)
	var axis := Vector2(sin(tilt), -cos(tilt))
	var head_top := head_base + axis * head_len
	var eye := head_base + axis * (head_len * 0.82)
	# Arms: hanging from the shoulders, blades down to the floor (dragging while
	# it wanders), lifted and spread in the wind-up, reaching forward when it hunts.
	var arms := []
	for side: float in [-1.0, 1.0]:
		var sh := shoulders + Vector2(side * sw, 2.0 * K)
		var r := _arm_raise
		var elbow := sh + Vector2(side * (11.0 * w + 4.0 * c + 6.0 * r) * K, h * 0.30 - h * 0.10 * r)
		var tip := Vector2(sh.x + side * (15.0 * w + 9.0 * r) * K, -2.0 * K - h * 0.24 * r)
		if state == State.CHASE:
			tip.x += float(dir) * 6.0 * K
			if _lunge == 2:
				tip.x += float(_lunge_dir) * 22.0 * K       # both blades thrown out at you
				tip.y -= h * 0.3
		arms.append({"side": side, "shoulder": sh, "elbow": elbow, "tip": tip})
	return {"h": h, "c": c, "w": w, "fwd": fwd, "pelvis": pelvis, "shoulders": shoulders, "sw": sw,
			"head_base": head_base, "head_top": head_top, "axis": axis, "head_len": head_len,
			"eye": eye, "arms": arms, "breath": _breath_amt()}


## The posed arm in world space, six points: shoulder, upper arm, elbow, then
## the blade sweeping out and back in to its tip.
func _arm_pose(arm: Dictionary, gp: Vector2) -> PackedVector2Array:
	var side: float = arm.side
	var sh: Vector2 = arm.shoulder
	var el: Vector2 = arm.elbow
	var tip: Vector2 = arm.tip
	var h := _height()
	var c := 1.0 - h / NATURAL_H
	var w := _wscale()
	var upper := sh.lerp(el, 0.5) + Vector2(side * 2.0 * K, 0)
	var ctrl := el.lerp(tip, 0.45) + Vector2(side * (6.0 * w + 3.0 * c) * K, 0)
	var blade := _bez(el, ctrl, tip + Vector2(side * 2.0 * w * K, -h * 0.12), tip, 3)
	return PackedVector2Array([sh + gp, upper + gp, el + gp, blade[1] + gp, blade[2] + gp, tip + gp])


# ------------------------------------------------------------------------ drawing
# Drawn twice (CreatureDraw.add_night_pass):
#  - NIGHT (always visible): a charcoal-black silhouette, darker than the walls,
#    with a cold edge where faint light from above catches it (head, shoulders,
#    knees, blade edges) and a pale eye. You always know it's there.
#  - TORCH (Light Only, on top): the real thing fades in wherever your beam
#    falls: charcoal skin, pale bone, ribs, the gut, the seam of a mouth.
# Every limb is a strip of quads with a 1 px rim on the lit edge and a dark edge
# on the other, so it reads as solid volume.

const DARK := Color(0.05, 0.05, 0.06)
const SKIN := Color(0.30, 0.29, 0.29)
const SKIN_BACK := Color(0.17, 0.17, 0.18)
const SKIN_LIT := Color(0.42, 0.40, 0.39)
const RIM := Color(0.58, 0.55, 0.51)
const BONE := Color(0.74, 0.70, 0.63)
const GUT := Color(0.42, 0.24, 0.23)
const EYE_WHITE := Color(0.93, 0.87, 0.70)   # warm, torch-like: seed for the ending
const PUPIL := Color(0.02, 0.02, 0.02)
const SIL := Color(0.012, 0.012, 0.015)
# Night colours.
const N_FILL := Color(0.030, 0.030, 0.040)
const N_BACK := Color(0.020, 0.020, 0.027)
const N_RIM := Color(0.36, 0.38, 0.43)
const N_EDGE := Color(0.12, 0.125, 0.145)
const N_EYE := Color(0.66, 0.62, 0.53)


func _draw() -> void:
	_paint(self, false)


## Queue both passes (the night one is a child canvas item).
func _redraw() -> void:
	queue_redraw()
	if _night_node != null:
		_night_node.modulate.a = night_alpha()
		_night_node.queue_redraw()


## THE DARK (stalker rework): the night silhouette is always fully there, at
## any distance. (Was: invisible beyond 60 px.)
func night_alpha() -> float:
	return 1.0


func _c(lit: Color, night_col: Color) -> Color:
	if silhouette:
		return SIL
	return night_col if _night else lit


## Cubic bezier sampled into n+1 points.
func _bez(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, n: int) -> PackedVector2Array:
	return CreatureDraw.bez(p0, p1, p2, p3, n)


## A point part-way from a to b, pushed sideways: the extra, wrong joints.
func _kink(a: Vector2, b: Vector2, t: float, amount: float) -> Vector2:
	var d := b - a
	if d.length_squared() < 0.0001:
		return a
	return a.lerp(b, t) + d.orthogonal().normalized() * amount


## A smooth curve through chain points (Catmull-Rom), `sub` samples per span.
func _smooth(pts: PackedVector2Array, sub: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n - 1:
		var p0 := pts[maxi(i - 1, 0)]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[mini(i + 2, n - 1)]
		for s in sub:
			var t := float(s) / float(sub)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
					+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[n - 1])
	return out


func _limb(ci: CanvasItem, pts: PackedVector2Array, w0: float, w1: float, base: Color, rim: Color,
		night_base: Color, night_rim: Color, ldir: Vector2) -> void:
	if silhouette:
		CreatureDraw.limb(ci, pts, w0, w1, SIL, SIL, SIL, ldir)
	elif _night:
		CreatureDraw.limb(ci, pts, w0, w1, night_base, night_rim, night_base, ldir)
	else:
		CreatureDraw.limb(ci, pts, w0, w1, base, rim, DARK, ldir)


## Draw the whole creature on `ci`: the night pass or the torch pass.
func _paint(ci: CanvasItem, night: bool) -> void:
	_night = night
	var b := _body_points()
	var h: float = b.h
	var c: float = b.c
	var w: float = b.w
	var lw := maxf(w, 0.7) * KW                           # limb thickness scale
	var pelvis: Vector2 = b.pelvis
	var shoulders: Vector2 = b.shoulders
	var sw: float = b.sw
	var breath: float = b.breath
	var frozen := state == State.FROZEN
	var hunting := state == State.CHASE or state == State.NOTICED
	var gp := global_position
	var ldir := Vector2(0.0, -1.0)
	if night:
		# Faint light from above, a little from your side.
		var p = GameState.player
		var sx := 0.0
		if p != null:
			sx = clampf((p.global_position.x - gp.x) / 200.0, -1.0, 1.0) * 0.4
		ldir = Vector2(sx, -1.0).normalized()
	elif GameState.torch != null:
		ldir = (GameState.torch.global_position - gp - Vector2(0, -h * 0.6)).normalized()
	var detail := not night and not silhouette

	# 1) Legs: the four behind the body first (darker, thinner), then the six in
	#    front. Hip -> knee by IK, each bone kinked into extra joints, down to a
	#    needle point that hooks inward.
	var ls := _leg_scale()
	var ceil_local := -gap + 3.0
	for pass_back: bool in [true, false]:
		for i in _legs.size():
			var leg: Dictionary = _legs[i]
			if bool(leg.back) != pass_back:
				continue
			var side: float = leg.side
			var root := pelvis + Vector2(side * clampf(absf(float(leg.rest)) * 0.22, 3.0 * K, 12.0 * K) * w, 2.0 * K)
			var foot: Vector2 = (leg.foot as Vector2) - gp
			var twitching := float(leg.twitch_left) > 0.0
			if twitching:
				foot.y -= 5.0 * K                             # a sudden twitch: up, and back down
			if frozen:
				foot += Vector2(_tremble.x * (1.0 if i % 2 == 0 else -1.0), -absf(_tremble.y)).round()
			var knee := IK.two_bone(root, foot, float(leg.a) * ls, float(leg.b) * ls, -side)
			knee.y = maxf(knee.y, ceil_local)                 # pressed up against the ceiling
			var kk: Array = leg.kinks
			var amp := 2.5 if twitching else 1.0
			var pts := PackedVector2Array([root, _kink(root, knee, 0.5, float(kk[0]) * amp), knee,
					_kink(knee, foot, 0.36, float(kk[1]) * amp), _kink(knee, foot, 0.7, float(kk[2]) * amp), foot])
			if pass_back:
				_limb(ci, pts, maxf(3.6 * lw, 1.2), 1.0, SKIN_BACK, SKIN, N_BACK, N_EDGE, ldir)
			else:
				_limb(ci, pts, maxf(5.6 * lw, 2.0), 1.0, SKIN, RIM, N_FILL, N_RIM, ldir)
				if detail:
					for j in range(1, pts.size() - 1):          # a knuckle at every joint
						var kn := pts[j].round()
						ci.draw_rect(Rect2(kn - Vector2(1, 1), Vector2(2, 2)), SKIN_LIT)
						ci.draw_rect(Rect2(kn - Vector2(1, 1), Vector2(1, 1)), BONE)
				elif night and not silhouette:
					ci.draw_rect(Rect2(knee.round() + Vector2(-1, -2), Vector2(3, 1)), N_RIM)   # the knee catches the light
			var lifted := float(leg.t) < 1.0
			var hook := Vector2(-side * 1.0, 2.0) if lifted else Vector2(-side * 2.0, -2.0)
			ci.draw_line(foot, foot + hook, _c(BONE, N_RIM), 1.0)

	# 2) Torso, top to bottom, one pixel row at a time: traps, a broad ribcage,
	#    a waist pinched far too thin, a hollow gut, then the hip ring.
	var top := shoulders.y + 1.0
	var bot := pelvis.y + 1.0
	var span := maxf(bot - top, 1.0)
	var lit_right := ldir.x > 0.0
	var y := top
	while y <= bot:
		var t := (y - top) / span
		var hw := maxf(_torso_half(t) * w * K, 1.5)
		if t < 0.5:
			hw += breath * (1.0 - t * 2.0) * 1.2 * K
		var cx := lerpf(shoulders.x, pelvis.x, t)
		ci.draw_rect(Rect2(cx - hw, y, hw * 2.0, 1), _c(SKIN, N_FILL))
		var lit_x := cx + hw - 2.0 if lit_right else cx - hw
		var dark_x := cx - hw if lit_right else cx + hw - 1.0
		if detail:
			ci.draw_rect(Rect2(lit_x, y, 2, 1), SKIN_LIT)
			ci.draw_rect(Rect2(dark_x, y, 1, 1), DARK)
			# Ribs: ridges arcing down and out from the sternum, every 3 px,
			# catching the light on one side only.
			if t > 0.08 and t < 0.4 and int(y - top) % 2 == 0:
				var rib := maxf(hw - 1.5, 1.0)
				var near := 1.0 if lit_right else -1.0
				ci.draw_line(Vector2(cx + near, y), Vector2(cx + near * rib, y + 2), RIM.darkened(0.15 + t), 1.0)
				ci.draw_line(Vector2(cx - near, y), Vector2(cx - near * rib, y + 2), SKIN_LIT, 1.0)
				ci.draw_line(Vector2(cx - near, y + 1), Vector2(cx - near * rib, y + 3), DARK, 1.0)
			# The gut: a dark cavity with something coiled in it.
			if t > 0.44 and t < 0.88:
				var cav := maxf(hw * 0.55, 1.5)
				ci.draw_rect(Rect2(cx - cav, y, cav * 2.0, 1), DARK)
		elif night and not silhouette:
			# The outline: a cold edge on the side towards the light, a fainter one opposite.
			ci.draw_rect(Rect2(cx + hw - 1.0 if lit_right else cx - hw, y, 1, 1), N_RIM if t < 0.45 else N_EDGE)
			ci.draw_rect(Rect2(cx - hw if lit_right else cx + hw - 1.0, y, 1, 1), N_EDGE)
		y += 1.0
	if detail:
		var mid := lerpf(top, bot, 0.66)
		var cxm := lerpf(shoulders.x, pelvis.x, 0.66)
		for i in 4:
			var gpt := Vector2(cxm + ((i % 2) * 3.0 - 1.5 + sin(_t * 0.9 + i) * 0.6) * K, mid + (-4.0 + i * 3.0) * K)
			ci.draw_arc(gpt, maxf((1.8 + (i % 2) * 0.6) * K, 0.8), 0.0, TAU * 0.8, 6, GUT, 1.0)
		ci.draw_line(Vector2(shoulders.x, top + 1), Vector2(lerpf(shoulders.x, pelvis.x, 0.4), lerpf(top, bot, 0.4)), DARK, 1.0)   # sternum
		for side: float in [-1.0, 1.0]:                        # collar bones
			ci.draw_line(shoulders + Vector2(side * 1.0, 1.0), shoulders + Vector2(side * (sw - 1.5), 1.0), BONE.darkened(0.2), 1.0)
	# Hip ring: a lumpy mass the legs grow out of.
	for i in 7:
		var hx := pelvis.x + (float(i) - 3.0) * 3.6 * w * K
		ci.draw_circle(Vector2(hx, pelvis.y + (2.0 + absf(float(i) - 3.0) * 0.6) * K), maxf(2.8 * lw, 1.0),
				_c(SKIN if i % 2 else SKIN_LIT, N_FILL))
	if detail:
		ci.draw_line(pelvis + Vector2(-11.0 * w * K, 4.0 * K), pelvis + Vector2(11.0 * w * K, 4.0 * K), DARK, 1.0)

	# 3) Shoulders: bony knobs with spikes curling up and out (they scrape the
	#    ceiling in low tunnels).
	for side: float in [-1.0, 1.0]:
		var knob := shoulders + Vector2(side * sw, 1.0)
		ci.draw_circle(knob, maxf(4.0 * lw, 1.5), _c(SKIN, N_FILL))
		if detail:
			ci.draw_circle(knob + Vector2(-side * 0.5, -1.0), 1.4, SKIN_LIT)
		elif night and not silhouette:
			ci.draw_rect(Rect2((knob + Vector2(-1.5, -4.0 * lw)).round(), Vector2(3, 1)), N_RIM)
		for s in 2:
			var root := knob + Vector2(side * (1.0 - s * 3.0) * K, -2.0 * K)
			var tip := root + Vector2(side * (5.0 - s * 2.0) * K, (-10.0 + s * 3.0) * K)
			tip.y = maxf(tip.y, -gap + 2.0)
			_limb(ci, _bez(root, root + Vector2(0, -3.0 * K), tip + Vector2(-side * 2.0 * K, 2.0 * K), tip, 4),
					2.0, 1.0, SKIN, RIM, N_FILL, N_RIM, ldir)
			if not silhouette:
				ci.draw_rect(Rect2(tip.round(), Vector2(1, 1)), _c(BONE, N_RIM))

	# 4) Arms: the verlet chains. A long upper arm, then a scythe of a blade
	#    curling inward at the floor.
	for i in _arm_chains.size():
		var ch: VerletChain = _arm_chains[i]
		if ch.p.size() < 6:
			continue
		var side: float = b.arms[i].side
		var q := PackedVector2Array()
		for pt in ch.p:
			q.append(pt - gp + (_tremble if frozen else Vector2.ZERO))
		var upper := _smooth(PackedVector2Array([q[0], q[1], q[2]]), 3)
		_limb(ci, upper, maxf(5.5 * lw, 2.0), maxf(4.0 * lw, 1.5), SKIN, RIM, N_FILL, N_RIM, ldir)
		var blade := _smooth(PackedVector2Array([q[2], q[3], q[4], q[5]]), 4)
		_limb(ci, blade, maxf(4.0 * lw, 1.5), 1.0, SKIN, BONE, N_FILL, N_RIM, ldir)
		var tip := q[5]
		var el := q[2]
		ci.draw_line(tip, tip + Vector2(-side * 2.0, -1.0), _c(BONE, N_RIM), 1.0)            # the hook
		ci.draw_line(el, el + Vector2(side * 2.0, -3.0), _c(SKIN_LIT, N_FILL), 1.0)          # elbow spur
		if not silhouette:
			ci.draw_rect(Rect2((el + Vector2(side * 2.0, -3.0)).round(), Vector2(1, 1)), _c(BONE, N_RIM))

	# 5) The head: one tall stalk, rounded at the top, a seam of a mouth running
	#    down the front (it splits open, teeth showing, when it hunts) and ONE
	#    eye near the top.
	var hb: Vector2 = b.head_base
	var ht: Vector2 = b.head_top
	var axis: Vector2 = b.axis
	var hl: float = b.head_len
	_limb(ci, PackedVector2Array([hb, hb.lerp(ht, 0.5), ht]), maxf(9.0 * lw, 3.0), maxf(6.0 * lw, 2.5), SKIN, RIM, N_FILL, N_RIM, ldir)
	ci.draw_circle(ht, maxf(3.2 * lw, 1.5), _c(SKIN, N_FILL))
	if night and not silhouette:
		ci.draw_rect(Rect2((ht + Vector2(-1.0, -maxf(3.2 * lw, 1.5))).round(), Vector2(2, 1)), N_RIM)
	if detail:
		var perp := axis.orthogonal()
		var seam := 1.0 + (1.0 if hunting else 0.0)
		for s: float in [-1.0, 1.0]:
			ci.draw_line(hb + axis * (hl * 0.12) + perp * s * seam, hb + axis * (hl * 0.70) + perp * s * seam, DARK, 1.0)
		if hunting:
			for i in 5:
				ci.draw_rect(Rect2((hb + axis * (hl * (0.18 + i * 0.1)) + perp * (1.0 if i % 2 else -1.0)).round(), Vector2(1, 1)), BONE)
	if not silhouette:
		# The eye: pale, with a pupil that follows you. In the dark it's dimmer,
		# but it's still the one thing on it that catches the light.
		var e: Vector2 = (b.eye as Vector2).round()
		ci.draw_rect(Rect2(e - Vector2(2, 2), Vector2(5, 5)), _c(DARK, N_FILL))
		ci.draw_rect(Rect2(e - Vector2(1, 1), Vector2(3, 3)), _c(EYE_WHITE, N_EYE))
		var look := Vector2.ZERO
		if GameState.player != null:
			look = (GameState.player.global_position + Vector2(0, -30) - gp - e).normalized()
		ci.draw_rect(Rect2((e + look).round(), Vector2(1, 1)), PUPIL)


## Torso half-width (px) down the body, t = 0 at the shoulders, 1 at the pelvis.
func _torso_half(t: float) -> float:
	if t < 0.1:
		return lerpf(5.0, 13.0, smoothstep(0.0, 1.0, t / 0.1))   # traps up into the head-stalk
	if t < 0.64:
		# A rounded V: broad ribcage tapering to a waist far too thin.
		var k := (t - 0.1) / 0.54
		return 4.0 + 9.0 * pow(cos(k * PI) * 0.5 + 0.5, 0.75)
	return lerpf(4.0, 8.0, smoothstep(0.0, 1.0, (t - 0.64) / 0.36))   # hips
