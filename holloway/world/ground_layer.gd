extends TileMapLayer
## Floor layer. Every floor tile in the tileset carries a navigation square;
## this removes it wherever something solid sits on `solid_layer`, so you can
## paint floor everywhere and zombies still won't path through furniture.
## (Uses TileMapLayer's runtime tile-data hooks; runs in game, not editor.)

@export var solid_layer: TileMapLayer


func _use_tile_data_runtime_update(coords: Vector2i) -> bool:
	return solid_layer != null and solid_layer.get_cell_source_id(coords) != -1


func _tile_data_runtime_update(_coords: Vector2i, tile_data: TileData) -> void:
	tile_data.set_navigation_polygon(0, null)
