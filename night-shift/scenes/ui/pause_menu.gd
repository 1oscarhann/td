extends Control
## Esc: the pause menu. Pauses the game.
##   Resume                   (or Esc again)
##   Restart from checkpoint  back to your last checkpoint, like after a death
##                            but without dying: the way out if you're ever stuck.
##   Controls                 the keys (from the real InputMap: Controls)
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
	for t in ["Resume", "Restart from checkpoint", "Controls"]:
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
	_buttons[2].pressed.connect(_show_controls)
	_controls = Label.new()
	_controls.position = Vector2(180, 60)
	_controls.custom_minimum_size = Vector2(280, 0)
	_controls.add_theme_font_size_override("font_size", 10)
	_controls.add_theme_color_override("font_color", Color(0.86, 0.86, 0.8))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.02, 0.03, 0.92)
	sb.set_content_margin_all(10.0)
	sb.border_color = Color(0.3, 0.3, 0.32)
	sb.set_border_width_all(1)
	_controls.add_theme_stylebox_override("normal", sb)
	_controls.visible = false
	add_child(_controls)
	_box = box
	# The version in a corner, so bug reports say which build.
	var ver := Label.new()
	ver.text = "v" + str(ProjectSettings.get_setting("application/config/version", "0"))
	ver.position = Vector2(8, 360 - 18)
	ver.add_theme_font_size_override("font_size", 9)
	ver.add_theme_color_override("font_color", Color(0.6, 0.6, 0.56, 0.7))
	add_child(ver)


var _controls: Label
var _box: Control


func _show_controls() -> void:
	_controls.text = "controls\n\n" + "\n".join(Controls.lines()) + "\n\n[esc] back"
	_controls.visible = true
	_box.visible = false


func controls_open() -> bool:
	return _controls != null and _controls.visible


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	get_tree().paused = true
	_buttons[0].grab_focus()


func close() -> void:
	if controls_open():
		_controls.visible = false          # back to the menu first
		_box.visible = true
		_buttons[2].grab_focus()
		return
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if controls_open():
			return
		match key.keycode:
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
