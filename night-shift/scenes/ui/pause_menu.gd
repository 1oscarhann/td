extends Control
## Esc: the pause menu. Pauses the game.
##   Resume                   (or Esc again)
##   Restart from checkpoint  back to your last checkpoint, like after a death
##                            but without dying: the way out if you're ever stuck.
## Up/Down (or W/S) and Enter/E/Space, or the mouse.

signal restart_requested

var _buttons: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var box := VBoxContainer.new()
	box.position = Vector2(250, 130)
	box.custom_minimum_size = Vector2(140, 0)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var title := Label.new()
	title.text = "paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(0.8, 0.82, 0.78))
	box.add_child(title)
	for t in ["Resume", "Restart from checkpoint"]:
		var b := Button.new()
		b.text = t
		b.add_theme_font_size_override("font_size", 10)
		b.focus_mode = Control.FOCUS_ALL
		box.add_child(b)
		_buttons.append(b)
	_buttons[0].pressed.connect(close)
	_buttons[1].pressed.connect(func():
		close()
		restart_requested.emit())


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	get_tree().paused = true
	_buttons[0].grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.keycode:
			KEY_ESCAPE:
				close()
			KEY_W, KEY_UP:
				_move_focus(-1)
			KEY_S, KEY_DOWN:
				_move_focus(1)
			KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				var f := get_viewport().gui_get_focus_owner() as Button
				if f != null:
					f.pressed.emit()
			_:
				return
		get_viewport().set_input_as_handled()


func _move_focus(step: int) -> void:
	var f := get_viewport().gui_get_focus_owner() as Button
	var i := _buttons.find(f)
	_buttons[clampi(i + step, 0, _buttons.size() - 1) if i >= 0 else 0].grab_focus()
