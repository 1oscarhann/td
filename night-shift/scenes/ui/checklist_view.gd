extends Control
## Reading the NIGHT SHIFT CHECKLIST full-screen: a laminated staff sheet with
## the controls (Controls.lines(), from the real InputMap) as tick boxes, in
## the game's pixel font. E (interact) or Esc puts it back. Pauses the game.

var _sheet: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_sheet = Control.new()
	_sheet.position = Vector2(110, 8)        # VT323 at 20 is 10 px a letter: a wider sheet
	_sheet.size = Vector2(420, 344)
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)


func open() -> void:
	visible = true
	get_tree().paused = true
	_sheet.queue_redraw()


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _draw_sheet() -> void:
	var s := _sheet
	var font := GameFonts.text()                 # the terminal font (art pass 2)
	var fs := GameFonts.TEXT_SIZE
	var paper := Color(0.9, 0.89, 0.83)
	var ink := Color(0.16, 0.16, 0.17)
	s.draw_rect(Rect2(Vector2.ZERO, s.size), paper)
	s.draw_rect(Rect2(Vector2(0, 0), Vector2(s.size.x, 32)), Color(0.78, 0.2, 0.15))
	s.draw_string(font, Vector2(14, 24), "NIGHT SHIFT CHECKLIST", HORIZONTAL_ALIGNMENT_LEFT, -1, GameFonts.TEXT_LARGE, Color(0.98, 0.96, 0.9))
	s.draw_string(font, Vector2(14, 52), "staff only. read before your shift.", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.4, 0.38, 0.36))
	var y := 76.0
	for line in Controls.lines(false):
		s.draw_rect(Rect2(14, y - 11, 10, 10), ink, false, 1.0)
		s.draw_string(font, Vector2(32, y), line, HORIZONTAL_ALIGNMENT_LEFT, s.size.x - 40, fs, ink)
		y += 20.0
	y -= 6.0
	s.draw_line(Vector2(14, y), Vector2(s.size.x - 14, y), Color(0.6, 0.58, 0.55), 1.0)
	s.draw_string(font, Vector2(14, y + 20), "lock up at 2. nobody comes in after 2.", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.4, 0.38, 0.36))
	s.draw_string(font, Vector2(14, s.size.y - 8), "[%s] put it back" % Controls.keys_text(["interact"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.5, 0.48, 0.45))
	# The laminate's shine across a corner.
	s.draw_line(Vector2(s.size.x - 60, 34), Vector2(s.size.x - 14, 80), Color(1, 1, 1, 0.35), 2.0)
