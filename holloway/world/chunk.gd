@tool
class_name Chunk
extends Node2D
## One streamed piece of the map (32x32 tiles = 512x512 px by default).
## Children: Ground (floors, walkable, has navigation), Walls (anything solid),
## Props (lights, NPCs, save spots...), Spawns (ZombieSpawn markers).
##
## PLACEHOLDER MAPS: while `layout` has text, the tile layers are painted from
## it (in the editor too, thanks to @tool). When you start hand-painting real
## tiles, clear `layout` or it will overwrite your work every time.
##
## Layout legend (one character per 16px tile):
##   .  wooden floor     :  kitchen tiles    _  pavement      -  road
##   =  road marking     g  grass/dirt       d  doorway       r  rug
##   #  wall (auto 3/4: a wall cell with no wall below it shows its brick
##      FRONT FACE; otherwise you see the dark wall TOP. Draw horizontal
##      walls 2 rows thick: top row + face row.)
##   T  furniture        F  fence            O  car/bin/tree  X  solid darkness
##   (space) nothing

const SOURCE_ID := 0
const GROUND_TILES := {
	".": Vector2i(0, 0),
	":": Vector2i(1, 0),
	"_": Vector2i(2, 0),
	"-": Vector2i(3, 0),
	"=": Vector2i(4, 0),
	"g": Vector2i(5, 0),
	"d": Vector2i(6, 0),
	"r": Vector2i(7, 0),
}
const SOLID_TILES := {
	"T": Vector2i(2, 1),
	"F": Vector2i(3, 1),
	"O": Vector2i(4, 1),
	"X": Vector2i(5, 1),
}
const WALL_TOP := Vector2i(0, 1)
const WALL_FACE := Vector2i(1, 1)

@export_multiline var layout := "":
	set(value):
		layout = value
		if is_node_ready():
			paint()

## Set by the streamer ("chunk_0_1"). Prefix of the save ids of this chunk's zombies.
var chunk_id := ""

@onready var ground: TileMapLayer = $Ground
@onready var walls: TileMapLayer = $Walls


func _ready() -> void:
	paint()


func paint() -> void:
	if layout.strip_edges() == "":
		return
	ground.clear()
	walls.clear()
	var rows := layout.replace("\r", "").split("\n")
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var c := row[x]
			var cell := Vector2i(x, y)
			if c == "#":
				var below_is_wall := y + 1 < rows.size() and x < rows[y + 1].length() and rows[y + 1][x] == "#"
				walls.set_cell(cell, SOURCE_ID, WALL_TOP if below_is_wall else WALL_FACE)
			elif SOLID_TILES.has(c):
				walls.set_cell(cell, SOURCE_ID, SOLID_TILES[c])
			elif GROUND_TILES.has(c):
				ground.set_cell(cell, SOURCE_ID, GROUND_TILES[c])
	# Ground strips navigation from cells under solid tiles (see ground_layer.gd).
	ground.notify_runtime_tile_data_update()


## Called by the ChunkStreamer after the chunk enters the tree.
func spawn_actors(into: Node) -> void:
	if Engine.is_editor_hint():
		return
	var spawns := get_node_or_null("Spawns")
	if spawns == null:
		return
	for marker in spawns.get_children():
		if not marker is ZombieSpawn:
			continue
		var id := "%s/%s" % [chunk_id if chunk_id != "" else String(name), marker.name]
		if Game.get_object_state(id, "dead", false) or _is_alive(id):
			continue
		marker.spawn(into, id)


func _is_alive(id: String) -> bool:
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie.get("spawn_id") == id:
			return true
	return false
