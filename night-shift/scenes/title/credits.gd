extends Control
## The credits: lowercase text scrolling slowly up over the menus' smear (the
## PSX UI pack's, dimmed so the words read), the hum under it; after the
## ending, one long ring-mod piano note first (ObsydianX). The credits in the
## menus' font (PsxUi), the licence wall in the small pixel one.
## Read from CREDITS.md (shipped with the game), so
## there's one list. Then Godot's own licence (in full), then every library
## inside the engine and its licence (Engine.get_copyright_info() and
## get_license_info(), verbatim, case kept: it's a licence notice), faster.
##
## The first time, they can't be skipped: no key does anything until the
## credits proper have gone by (Settings.credits_seen). After that, any key,
## a click or the end goes back to the title. If you've finished the game,
## the window's name changes as you leave (Settings.finished).

const SOURCE := "res://CREDITS.md"
const SPEED := 14.0              # px per second
const SPEED_LEGAL := 300.0       # the licence wall (~37k px in Pixelify 11: ~2 min; skippable by then)
const TITLE_SCENE := "res://scenes/title/title.tscn"
## The smear, dimmed (its top is near white: light words wouldn't read).
const BG_DIM := Color(0.42, 0.40, 0.41)

var text_label: Label
var legal_label: Label
var _hum: AudioStreamPlayer
var _leaving := false
var _end_wait := 0.0
var _locked := false             # the first viewing: no skipping
var from_ending := false
var speed := SPEED


func _ready() -> void:
	AudioDirector.silence_all(false)        # (the ending's last second mutes everything)
	from_ending = GameState.has_meta("credits_from_ending") and bool(GameState.get_meta("credits_from_ending"))
	if GameState.has_meta("credits_from_ending"):
		GameState.remove_meta("credits_from_ending")
	_locked = not Settings.credits_seen
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	PsxUi.backdrop(self, BG_DIM).name = "Backdrop"
	move_child(bg, 0)                        # (black under it, for the fade out)
	text_label = Label.new()
	text_label.text = credits_text() + "\n\n\n" + godot_text()
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_label.position = Vector2(0, 370)
	text_label.size = Vector2(640, 10)
	PsxUi.style(text_label, PsxUi.SIZE_NOTE, PsxUi.COL_TEXT)
	text_label.add_theme_constant_override("line_spacing", 0)
	add_child(text_label)
	legal_label = Label.new()
	legal_label.text = legal_text()
	legal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legal_label.size = Vector2(600, 10)
	legal_label.add_theme_font_size_override("font_size", GameFonts.DISPLAY_SIZE)
	legal_label.add_theme_constant_override("line_spacing", 1)
	legal_label.add_theme_color_override("font_color", Color(0.5, 0.48, 0.46))
	add_child(legal_label)
	_hum = AudioStreamPlayer.new()
	_hum.stream = AudioDirector.get_stream("hum")
	_hum.bus = AudioDirector.AMBIENCE_BUS
	_hum.volume_db = -60.0
	add_child(_hum)
	_hum.play()
	create_tween().tween_property(_hum, "volume_db", -20.0, 2.0)
	if from_ending:
		AudioDirector.play_ui("credits_piano", -6.0)
	await get_tree().process_frame             # (the labels have their sizes now)
	_place_legal()


func _place_legal() -> void:
	legal_label.position = Vector2(20, text_label.position.y + text_label.size.y + 80.0)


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


## Godot's own licence, in full (it's short).
static func godot_text() -> String:
	return "~ godot engine ~\n\n" + Engine.get_license_text()


## Every third-party piece inside the engine: who, what licence; then each
## licence's text. As the engine reports it, case kept.
static func legal_text() -> String:
	var out := PackedStringArray()
	out.append("~ inside godot engine ~")
	out.append("")
	for c in Engine.get_copyright_info():
		out.append(String(c.name))
		for p in c.parts:
			for who in p.copyright:
				out.append("(c) " + String(who))       # (Pixelify's © is a 2 px dot at 11 px)
			out.append(String(p.license))
		out.append("")
	out.append("")
	out.append("~ the licences ~")
	var li := Engine.get_license_info()
	for k in li:
		out.append("")
		out.append(String(k))
		out.append("")
		out.append(String(li[k]))
	return "\n".join(out)


func _process(delta: float) -> void:
	if _leaving:
		return
	text_label.position.y -= speed * delta
	_place_legal()
	# The credits proper have gone: the first viewing's done, the licence wall
	# goes faster, and from here it can be skipped.
	if speed == SPEED and legal_label.position.y < 300.0:
		speed = SPEED_LEGAL
		if not Settings.credits_seen:
			Settings.mark_credits_seen()
		_locked = false
	if legal_label.position.y + legal_label.size.y < 0.0:
		_end_wait += delta
		if _end_wait > 1.5:
			leave()


func _input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		if _locked:
			return                              # the first time, you watch them
		leave()


func leave() -> void:
	if _leaving:
		return
	_leaving = true
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_property(_hum, "volume_db", -60.0, 0.6)
	await tw.finished
	if Settings.finished:
		Settings.apply_window_title()           # "it's warm in here", for good
	get_tree().change_scene_to_file(TITLE_SCENE)


## F3-style line for the tests.
func debug_line() -> String:
	return "CREDITS: y %.0f  speed %.0f  %s  %s" % [text_label.position.y, speed, "locked" if _locked else "skippable",
			"from the ending" if from_ending else "from the title"]
