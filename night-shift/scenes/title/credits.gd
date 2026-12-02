extends Control
## The credits: lowercase text scrolling slowly up over black, the hum under it.
## Read from CREDITS.md (shipped with the game), so there's one list. Any key,
## a click or the end goes back to the title.

const SOURCE := "res://CREDITS.md"
const SPEED := 14.0              # px per second
const TITLE_SCENE := "res://scenes/title/title.tscn"

var text_label: Label
var _hum: AudioStreamPlayer
var _leaving := false
var _end_wait := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	text_label = Label.new()
	text_label.text = credits_text()
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_label.position = Vector2(0, 370)
	text_label.size = Vector2(640, 10)
	text_label.add_theme_font_size_override("font_size", 10)
	text_label.add_theme_constant_override("line_spacing", 3)
	text_label.add_theme_color_override("font_color", Color(0.74, 0.72, 0.68))
	add_child(text_label)
	_hum = AudioStreamPlayer.new()
	_hum.stream = AudioDirector.get_stream("hum")
	_hum.bus = AudioDirector.AMBIENCE_BUS
	_hum.volume_db = -60.0
	add_child(_hum)
	_hum.play()
	create_tween().tween_property(_hum, "volume_db", -20.0, 2.0)


## CREDITS.md as plain lowercase lines (the markdown marks taken off).
static func credits_text() -> String:
	var src := FileAccess.get_file_as_string(SOURCE)
	if src == "":
		return "it's warm down here\n\n(credits.md is missing)"
	var out := PackedStringArray()
	for raw in src.split("\n"):
		var l := raw.strip_edges(false, true)
		if l.begins_with("## "):
			if out.size() > 0 and out[out.size() - 1] != "":
				out.append("")
			out.append("~ " + l.substr(3).strip_edges() + " ~")
			continue
		if l.begins_with("# "):
			l = l.substr(2)
		elif l.begins_with("- "):
			l = l.substr(2)
		elif l.begins_with("  "):
			l = l.strip_edges()
		out.append(l)
	return "\n".join(out).to_lower()


func _process(delta: float) -> void:
	if _leaving:
		return
	text_label.position.y -= SPEED * delta
	if text_label.position.y + text_label.size.y < 0.0:
		_end_wait += delta
		if _end_wait > 1.5:
			leave()


func _input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		leave()


func leave() -> void:
	if _leaving:
		return
	_leaving = true
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_property(_hum, "volume_db", -60.0, 0.6)
	await tw.finished
	get_tree().change_scene_to_file(TITLE_SCENE)
