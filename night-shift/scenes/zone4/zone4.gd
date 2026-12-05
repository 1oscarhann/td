extends Node2D
## Zone 4 (Build 0.5): inside something alive. Six rooms in one continuous body:
##   D1 the Threshold   the last brick, being swallowed; the door swallows shut
##   D2 the Throat      cartilage rings, peristalsis, The Tunnel
##   D3 the Ribs        rib bones under thin tissue, arteries, the floor arms
##   D4 the Valves      sphincters that open on the breathing
##   D5 the Squeeze     soft folds that close in when unlit; the Thing behind
##   D6 the Warm Room   the most veiny room; the end
## This node paints them (art from tools/gen_flesh.py: every surface has a
## normal + specular map, so the torch drags wet highlights across it) and runs
## the living systems (zone4_life.gd).
##
## Art pass 2: the whole zone is one painted canvas (rock margins and the deep
## tissue between the rooms included), cut into one slice per room, each
## placed where the generator says (room_Dn.json cx, cy). The zone's tiles are
## invisible collision; the light occluders are traced along the painted edge
## (zone4_occluders.json), so the torch lights the wet lip and stops there,
## following the curves instead of the tile grid.

const ROOM_IDS := ["D1", "D2", "D3", "D4", "D5", "D6"]
const ART := "res://art/zone4/"
const LIFE_SCRIPT := preload("res://scenes/zone4/zone4_life.gd")

var level = null
## id -> {"sec": Dictionary, "rect": Rect2 (px, the open area), "mural", "data"}
var rooms := {}
var life: Node2D = null
var occluders: Array = []
var _parallax: Array = []
var _curtains: Array = []
var _x_range := Vector2(1e9, -1e9)


func _ready() -> void:
	# (The level builds its tiles after this node exists.)
	_setup.call_deferred()


func _setup() -> void:
	for s: Dictionary in level.SECTIONS:
		if int(s.zone) == 4 and str(s.id) in ROOM_IDS:
			var r := Rect2(float(s.x0) * 16.0, float(s.top) * 16.0,
					(float(s.x1) - float(s.x0)) * 16.0, (float(s.floor) - float(s.top) + 1.0) * 16.0)
			rooms[s.id] = {"sec": s, "rect": r}
			_x_range.x = minf(_x_range.x, r.position.x)
			_x_range.y = maxf(_x_range.y, r.end.x)
	if rooms.is_empty():
		return
	# The old wobble shader on the flesh layers is gone: the whole room
	# breathes now (zone4_life.gd).
	if level.get("flesh_back") != null:
		level.flesh_back.material = null
		level.flesh_walls.material = null
	_paint_rooms()
	_build_occluders()
	_build_curtains()
	life = LIFE_SCRIPT.new()
	life.name = "Life"
	life.zone4 = self
	life.level = level
	add_child(life)


## Is this point in zone 4's rooms?
func contains(p: Vector2) -> bool:
	return p.x >= _x_range.x - 8.0 and p.x <= _x_range.y + 8.0 and not rooms.is_empty()


func room_at(p: Vector2) -> String:
	for id: String in rooms:
		var r: Rect2 = rooms[id].rect
		if p.x >= r.position.x and p.x < r.end.x:
			return id
	return ""


func room_rect(id: String) -> Rect2:
	return rooms[id].rect if rooms.has(id) else Rect2()


func room_data(id: String) -> Dictionary:
	return rooms[id].get("data", {}) if rooms.has(id) else {}


# ------------------------------------------------------------------ painting

func _paint_rooms() -> void:
	for id: String in rooms:
		var r: Rect2 = rooms[id].rect
		var tex_path := ART + "room_%s.tres" % id
		if not ResourceLoader.exists(tex_path):
			continue
		var jpath := ART + "room_%s.json" % id
		var d = {}
		if FileAccess.file_exists(jpath):
			d = JSON.parse_string(FileAccess.get_file_as_string(jpath))
			if d is Dictionary:
				rooms[id]["data"] = d
		# This room's slice of the canvas: diffuse + normal + specular.
		var mural := Sprite2D.new()
		mural.texture = load(tex_path)
		mural.centered = false
		mural.position = Vector2(float(d.get("cx", r.position.x)), float(d.get("cy", r.position.y))) if d is Dictionary else r.position
		mural.z_index = -9
		add_child(mural)
		rooms[id]["mural"] = mural


## The edge the torch stops at: polylines traced a few px into the tissue
## along the painted edge (the wet lip catches the light, the body behind it
## stays dark). Short pieces, so each light only works on the bits near it.
func _build_occluders() -> void:
	var path := ART + "zone4_occluders.json"
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return
	for chunk in d.get("chunks", []):
		var pts := PackedVector2Array()
		for i in range(0, chunk.size() - 1, 2):
			pts.append(Vector2(float(chunk[i]), float(chunk[i + 1])))
		var poly := OccluderPolygon2D.new()
		poly.closed = false
		poly.cull_mode = OccluderPolygon2D.CULL_DISABLED
		poly.polygon = pts
		var occ := LightOccluder2D.new()
		occ.occluder = poly
		occ.occluder_light_mask = GameState.LIGHT_ENV
		add_child(occ)
		occluders.append(occ)


## Near-foreground flesh curtains: hanging in front of the camera, drifting
## past faster than the world (they're closer to you than he is).
func _build_curtains() -> void:
	var near := Parallax2D.new()
	near.scroll_scale = Vector2(1.3, 1.0)
	near.z_index = 9
	near.visible = false
	add_child(near)
	_parallax.append(near)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var x := _x_range.x + 200.0
	while x < _x_range.y:
		var sp := Sprite2D.new()
		sp.texture = load(ART + "curtain.tres")
		sp.centered = false
		sp.offset = Vector2(-48, 0)
		sp.position = Vector2(x * 1.3, rng.randf_range(-40.0, 40.0) + 120.0)
		sp.modulate = Color(0.75, 0.68, 0.7, 0.92)
		sp.scale = Vector2(rng.randf_range(0.8, 1.3), rng.randf_range(0.9, 1.3))
		near.add_child(sp)
		_curtains.append({"node": sp, "ph": rng.randf() * TAU})
		x += rng.randf_range(340.0, 620.0)


## In here the torch is cold white and held a little higher (its light comes at
## the walls from in front, so the wet highlights show), against the warm
## walls. Everywhere else it's the old warm torch.
## Art pass 2: and it reaches further and wider (the rooms fill the screen
## now; at 120 px the beam was a stub and the gloss never showed). The
## gameplay cone grows with it (what you see lit IS lit): the folds and the
## Thing answer to the beam from 1.5x further.
const TORCH_COLD := Color(0.86, 0.93, 1.0)
const TORCH_HEIGHT := 34.0
const TORCH_REACH := 200.0
const TORCH_ANGLE := 48.0
var _torch_was := {}


func _set_torch_zone4(on: bool) -> void:
	var t = GameState.torch
	if t == null or not is_instance_valid(t) or t.get("light") == null:
		return
	if on and _torch_was.is_empty():
		_torch_was = {"color": t.light.color, "height": t.light.height,
				"reach": t.cone_length, "angle": t.cone_angle_deg}
		t.light.color = TORCH_COLD
		t.light.height = TORCH_HEIGHT
		t.set_reach(TORCH_REACH, TORCH_ANGLE)
	elif not on and not _torch_was.is_empty():
		t.light.color = _torch_was.color
		t.light.height = _torch_was.height
		t.set_reach(float(_torch_was.reach), float(_torch_was.angle))
		_torch_was = {}


func _process(_delta: float) -> void:
	var p = GameState.player
	var inside: bool = p != null and contains(p.global_position)
	_set_torch_zone4(inside)
	for px in _parallax:
		px.visible = inside
	if inside:
		var t := Time.get_ticks_msec() / 1000.0
		for c in _curtains:
			c.node.rotation = sin(t * 0.35 + c.ph) * 0.05
