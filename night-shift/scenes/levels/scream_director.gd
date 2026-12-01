class_name ScreamDirector
extends Node
## Screams (hotfix 4). Used RARELY: at most MAX_TOTAL in a whole playthrough,
## never the same one twice, never while you're in the water (they'd fight the
## pings).
##   distant (scream_distant_1-3): a one-off ambient event in a long empty
##     stretch of zones 2-3, positional and far away. A few seconds after the
##     first one, T "that's just the pipes" (it respects the global cooldown).
##   wall (scream_wall_1-2): once each, from behind the wall, while you're
##     hidden in a spot in zones 2-3 (and the Thing isn't near: it isn't it).
##   warped (scream_warped_1): once, in zone 4 (one of the 3 is kept for it).
##   scream_close_1 is NOT used yet.
## The files live in audio/creature/. A missing one is skipped (F4 says so).

const MAX_TOTAL := 3
const MAX_BEFORE_ZONE4 := 2            # one kept for zone 4's warped scream
const QUIET_NEEDED := 45.0             # s since the last encounter (a long empty stretch)
const GAP := 120.0                     # s between screams at least
const DIR := "res://audio/creature/"
const FILES := {
	"distant": ["scream_distant_1", "scream_distant_2", "scream_distant_3"],
	"wall": ["scream_wall_1", "scream_wall_2"],
	"warped": ["scream_warped_1"],
}
const NEVER := ["scream_close_1"]

var level = null
## name -> AudioStream (tests can put stand-ins here)
var streams := {}
var used: Array = []
var _since := 999.0
var _hidden_t := 0.0
var _pipes_t := -1.0
var missing: Array = []


func _ready() -> void:
	for kind in FILES:
		for n in FILES[kind]:
			var p: String = DIR + n + ".ogg"
			if ResourceLoader.exists(p):
				streams[n] = load(p)
			else:
				missing.append(n)


func _process(delta: float) -> void:
	_since += delta
	var p = GameState.player
	if p == null or level == null:
		return
	if _pipes_t >= 0.0:
		_pipes_t -= delta
		if _pipes_t < 0.0:
			Narrator.say("just_the_pipes")       # T, a few seconds after the first distant one
	if p.is_hidden:
		_hidden_t += delta
	else:
		_hidden_t = 0.0
	if not _can_scream(p):
		return
	var z := GameState.zone
	if z == 2 or z == 3:
		if used.size() >= MAX_BEFORE_ZONE4:
			return
		if p.is_hidden and _hidden_t > 3.0 and not _thing_near(p, 320.0):
			_scream("wall", _behind_wall(p.global_position), AudioDirector.MUFFLED_BUS, -2.0)
		elif not p.is_hidden and level.pacing != null and level.pacing.seconds_since_encounter() >= QUIET_NEEDED \
				and not _thing_near(p, 500.0) and randf() < delta / 25.0:
			_scream("distant", _far_point(p.global_position), AudioDirector.DISTANT_BUS, -8.0)
	elif z == 4 and not GameState.changed:
		if level.pacing != null and level.pacing.seconds_since_encounter() >= 20.0 and not _thing_near(p, 500.0) and randf() < delta / 20.0:
			_scream("warped", _far_point(p.global_position), AudioDirector.DISTANT_BUS, -6.0)


func _can_scream(p) -> bool:
	if used.size() >= MAX_TOTAL or _since < GAP:
		return false
	# Never in the water (or anywhere in the flooded section): the pings.
	if p.depth_class >= 1 or (GameState.flood != null and GameState.flood.in_flood(p.global_position)):
		return false
	return true


## Plays an unused one of `kind`. Returns its name ("" if none left).
func _scream(kind: String, at: Vector2, bus: StringName, db: float) -> String:
	for n in FILES[kind]:
		if used.has(n) or NEVER.has(n) or not streams.has(n):
			continue
		used.append(n)
		_since = 0.0
		var pl := AudioStreamPlayer2D.new()
		pl.stream = streams[n]
		pl.bus = bus
		pl.volume_db = db
		pl.max_distance = 2400.0
		pl.attenuation = 0.6
		level.add_child(pl)
		pl.global_position = at
		pl.play()
		pl.finished.connect(pl.queue_free)
		last = "%s at x %d" % [n, int(at.x)]
		if kind == "distant" and not Narrator.has_played("just_the_pipes") and _pipes_t < 0.0:
			_pipes_t = randf_range(3.0, 5.0)
		return n
	return ""


var last := ""


func _thing_near(p, r: float) -> bool:
	var t = level.thing
	return t != null and is_instance_valid(t) and t.state != WedgedThing.State.DORMANT and t.visible \
			and t.global_position.distance_to(p.global_position) < r


## Somewhere a long way off, along the tunnels (left or right of you).
func _far_point(from: Vector2) -> Vector2:
	var side := -1.0 if randf() < 0.5 else 1.0
	return from + Vector2(side * randf_range(700.0, 1000.0), randf_range(-40.0, 40.0))


## Just the other side of the nearest wall of the room you're in.
func _behind_wall(from: Vector2) -> Vector2:
	var sec: Dictionary = level.section_at(from)
	if sec.is_empty():
		return from + Vector2(200, 0)
	var x0 := float(sec.x0) * 16.0
	var x1 := float(sec.x1) * 16.0
	var x := x0 - 40.0 if from.x - x0 < x1 - from.x else x1 + 40.0
	return Vector2(x, from.y - 20.0)


## F4.
func debug_line() -> String:
	return "SCREAMS: %d/%d used%s, next allowed in %.0f s%s" % [used.size(), MAX_TOTAL,
			(" (" + ", ".join(used) + ")") if used.size() > 0 else "", maxf(0.0, GAP - _since),
			("   missing files: " + ", ".join(missing)) if missing.size() > 0 else ""]
