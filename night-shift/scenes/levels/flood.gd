class_name Flood
extends Node2D
## The flooded section's water (round 2): black water you wade through, and
## the one place the torch rule breaks: light doesn't go through it.
##
## Bodies are spans of water with a flat surface (y). Depth is measured at your
## feet:
##   DRY / ANKLE (up to 8 px): normal
##   WAIST (up to 26 px): 75% speed, no sprint, no crouch
##   CHEST (deeper): 70% speed, the torch held high (it can't point into the
##     water)
##   (Fairness pass: wading is never slower than 70% of walking.)
##   In waist or chest water stamina neither drains nor comes back.
## The Thing won't go into anything deeper than ankle depth: the Pool's floor
## is a step below the Edge, and it doesn't do steps (it paces at the edge).
## The Channel is full to its roof (a wall of water you can't get into) until
## the Pump Room lever drains it to chest depth (drain()).

signal drained(id: String)

enum Depth { DRY, ANKLE, WAIST, CHEST }
const ANKLE_MAX := 8.0
const WAIST_MAX := 26.0
const SPEED := [1.0, 1.0, 0.75, 0.7]
const DRAIN_TIME := 4.0

const WATER_BODY := preload("res://scenes/props/water_body.gd")

var level = null
## id -> {"x0", "x1", "surface", "low" (drained surface), "full" (or -1), "node", "blocker"}
var bodies := {}
## The creature's rings on the surface (phase 3): {body, x, radius, alpha, ...}
var rings: Array = []
## Bulges and wakes on the surface (phase 3): {body, x, size, height, alpha}
## (+ "bubble": true, or "hump": true with "face" and "age": its back breaking
## the surface when it first finds you)
var surface_marks: Array = []
## Things swimming (the teaching rat): {id, body, x, dir, speed, taken, under, life}
var critters: Array = []
var _critter_id := 0


func add_critter(body_id: String, x: float, dir: float, speed: float) -> Dictionary:
	_critter_id += 1
	var c := {"id": _critter_id, "body": body_id, "x": x, "dir": dir, "speed": speed, "taken": false, "under": false, "life": 1.2}
	critters.append(c)
	return c
var _drip_t := 2.0
var _gulp_t := 15.0


func _ready() -> void:
	GameState.flood = self


var _glow_layer: CanvasLayer = null

## The layer the rings and wakes draw on: over the darkness, under the post
## effects (5) and the UI, following the camera.
func glow_layer() -> CanvasLayer:
	if _glow_layer == null:
		_glow_layer = CanvasLayer.new()
		_glow_layer.name = "WaterGlow"
		_glow_layer.layer = 4
		_glow_layer.follow_viewport_enabled = true
		add_child(_glow_layer)
	return _glow_layer


func _exit_tree() -> void:
	if GameState.flood == self:
		GameState.flood = null


## A body of water from x0 to x1 (px). `full` >= 0: it starts that full (a
## surface that high) and is impassable until drained to `surface`.
func add_body(id: String, x0: float, x1: float, surface: float, full := -1.0, bottom := 368.0) -> void:
	var b := {"id": id, "x0": x0, "x1": x1, "low": surface, "full": full,
			"surface": full if full >= 0.0 else surface, "bottom": bottom}
	var node: Node2D = WATER_BODY.new()
	node.name = "Water_" + id
	node.flood = self
	node.body_id = id
	add_child(node)
	b.node = node
	if full >= 0.0:
		# Full to the roof: a wall of black water at the entrance.
		var wall := StaticBody2D.new()
		wall.collision_layer = GameState.LAYER_WORLD
		wall.collision_mask = 0
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(12, bottom - full + 32.0)
		cs.shape = r
		cs.position = Vector2(x0 + 6.0, (full + bottom) * 0.5)
		wall.add_child(cs)
		add_child(wall)
		b.blocker = wall
	bodies[id] = b


func body_at(x: float) -> Dictionary:
	for b in bodies.values():
		if x >= float(b.x0) and x < float(b.x1):
			return b
	return {}


## The water's surface at x (INF where there's no water).
func surface_at(x: float) -> float:
	var b := body_at(x)
	return float(b.surface) if not b.is_empty() else INF


## How deep the water is at these feet (0 if dry).
func depth_at(feet: Vector2) -> float:
	var s := surface_at(feet.x)
	return maxf(0.0, feet.y - s) if s < INF else 0.0


func depth_class(feet: Vector2) -> int:
	var d := depth_at(feet)
	if d <= 0.5:
		return Depth.DRY
	if d <= ANKLE_MAX:
		return Depth.ANKLE
	if d <= WAIST_MAX:
		return Depth.WAIST
	return Depth.CHEST


func depth_name(c: int) -> String:
	return ["dry", "ankle", "waist", "chest"][c]


func is_full(id: String) -> bool:
	return bodies.has(id) and float(bodies[id].full) >= 0.0 and float(bodies[id].surface) < float(bodies[id].low) - 0.5


## Pull the plug: the water drops to its low level over DRAIN_TIME, a gurgle,
## and the way in opens.
func drain(id: String) -> void:
	if not bodies.has(id) or not is_full(id):
		return
	var b: Dictionary = bodies[id]
	AudioDirector.play_at("drain", Vector2((float(b.x0) + float(b.x1)) * 0.5, float(b.low)), 2.0, 0.05, 1200.0)
	var tw := create_tween()
	tw.tween_method(func(v: float): b.surface = v, float(b.surface), float(b.low), DRAIN_TIME)
	await tw.finished
	if b.has("blocker") and is_instance_valid(b.blocker):
		b.blocker.queue_free()
		b.erase("blocker")
	drained.emit(id)


## Are you in the flooded section (its rooms, wet or dry)?
func in_flood(pos: Vector2) -> bool:
	if level == null:
		return false
	return str(level.section_at(pos).get("id", "")).begins_with("F")


## In the water the camera's floor drops a little, so the surface (where the
## rings travel) sits well above the bottom text, never under it.
const CAMERA_DROP := 56


func _process(delta: float) -> void:
	var p = GameState.player
	if p != null and p.camera != null and level != null:
		var base: int = level.size_tiles.y * 16
		var want: int = base + (CAMERA_DROP if in_flood(p.global_position) else 0)
		if p.camera.limit_bottom != want:
			p.camera.limit_smoothed = true
			p.camera.limit_bottom = want
	if p == null or not in_flood(p.global_position):
		return
	# Echoing drips somewhere in the dark, and now and then something deep
	# under the water swallows air.
	_drip_t -= delta
	if _drip_t <= 0.0:
		_drip_t = randf_range(1.0, 3.5)
		var at: Vector2 = p.global_position + Vector2(randf_range(-420.0, 420.0), randf_range(-60.0, -20.0))
		AudioDirector.play_at("drip", at, randf_range(-20.0, -12.0), 0.25, 700.0, randf_range(0.55, 0.85))
	_gulp_t -= delta
	if _gulp_t <= 0.0:
		_gulp_t = randf_range(12.0, 35.0)
		var b := _random_wet_point(p.global_position, 500.0)
		if b != Vector2.INF:
			AudioDirector.play_at("gulp", b, -10.0, 0.15, 900.0, randf_range(0.8, 1.0))


## Somewhere on the water within `reach` of `near` (INF if there's none).
func _random_wet_point(near: Vector2, reach: float) -> Vector2:
	for i in 8:
		var x := near.x + randf_range(-reach, reach)
		var b := body_at(x)
		if not b.is_empty() and not is_full(str(b.id)):
			return Vector2(x, float(b.surface) + 12.0)
	return Vector2.INF


## For savestates / tests: set a body drained at once.
func set_drained(id: String) -> void:
	if not bodies.has(id):
		return
	var b: Dictionary = bodies[id]
	b.surface = b.low
	if b.has("blocker") and is_instance_valid(b.blocker):
		b.blocker.queue_free()
		b.erase("blocker")
