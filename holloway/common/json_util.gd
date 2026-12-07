class_name JsonUtil
## Tiny helpers for reading JSON data files.
##
## NOTE for exports: .json files are not resources, so add "*.json" to
## Project > Export > Resources > "Filters to export non-resource files",
## otherwise dialogue/chapter data will be missing from exported builds.


## Returns the parsed JSON (Dictionary/Array), or `fallback` on any error.
static func read_file(path: String, fallback: Variant = {}) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("JSON file not found: %s" % path)
		return fallback
	var json := JSON.new()
	var err := json.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		push_error("JSON parse error in %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return fallback
	return json.data


## JSON has no Vector2 type, so we store positions as [x, y].
static func vec2_to_array(v: Vector2) -> Array:
	return [v.x, v.y]


static func array_to_vec2(a: Variant, fallback := Vector2.ZERO) -> Vector2:
	if a is Array and a.size() >= 2:
		return Vector2(float(a[0]), float(a[1]))
	return fallback
