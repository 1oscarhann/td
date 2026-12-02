extends SceneTree
## Writes licenses/ from the engine itself (so it always matches the Godot the
## game ships with): run with
##   godot --headless --path . -s res://tools/write_licenses.gd
##   licenses/GODOT.txt        the engine's MIT licence
##   licenses/THIRDPARTY.txt   every component inside the engine + its licence
##   licenses/OFL.txt          SIL Open Font License 1.1 (the game's font:
##                             Open Sans, Godot's built-in default font)
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://licenses"))
	_write("res://licenses/GODOT.txt", "Godot Engine (https://godotengine.org)\n\n" + Engine.get_license_text())
	var info: Dictionary = Engine.get_license_info()
	var out := "Third-party components inside the Godot Engine, and their licences.\n\n"
	var font_parts := []
	for c in Engine.get_copyright_info():
		out += "- %s\n" % c.name
		for p in c.parts:
			out += "    files: %s\n    copyright: %s\n    license: %s\n" % [", ".join(p.files), "; ".join(p.copyright), p.license]
			for f in p.files:
				if str(f).contains("fonts"):
					font_parts.append("%s (%s): %s" % [c.name, ", ".join(p.files), p.license])
	out += "\n\nLicence texts\n=============\n"
	for k in info:
		out += "\n----- %s -----\n\n%s\n" % [k, info[k]]
	_write("res://licenses/THIRDPARTY.txt", out)
	var ofl := str(info.get("OFL-1.1", ""))
	_write("res://licenses/OFL.txt", "The game's font is Open Sans (Godot's built-in default font),\nCopyright 2020 The Open Sans Project Authors, under the SIL Open Font License 1.1:\n\n" + ofl)
	print("fonts in the engine: ", font_parts)
	quit()

func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("wrote ", path, " (", text.length(), " chars)")
