class_name SettingsMenu
extends Control
## Settings, from the title and from the pause menu, in the PSX UI pack's
## options-screen look (PsxUi): the smear full screen, "SETTINGS" in dark
## capitals top left, rows in capitals, volumes as tick-bar sliders, on / off
## as "[ ON / OFF ]". Everything is saved to user://settings.cfg as it changes.
##   volume: master / effects / ambience / creature   left / right, 10% steps
##   fullscreen, vsync                                on / off
##   brightness                                       the brightness screen again
##   text size (the bottom text)                      normal / large
##   screen shake                                     on / off
##   keys                                             rebinding (the InputMap)
## (No text speed setting, on purpose.) Esc goes back.

signal closed

const LIST_AT := Vector2(40, 74)

## (Old: the pause menu asked for a dark backdrop. The smear's always there now.)
var backdrop := false
## The smear's tint (the title after the ending: warm).
var tint := Color.WHITE
var list: MenuList
var keys: MenuList
var _head: Control
var _head_text := "SETTINGS"
var _bg: TextureRect
var _hint: Label
var _bright: BrightnessScreen
var _dim: ColorRect
## The action waiting for a key ("" = none).
var capturing := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 1)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_bg = PsxUi.backdrop(self)
	move_child(_dim, 0)
	_head = Control.new()
	_head.size = Vector2(640, 70)
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.draw.connect(func(): PsxUi.draw_heading(_head, Vector2(22, 50), _head_text))
	add_child(_head)
	_hint = _label(Vector2(40, 330), PsxUi.SIZE_NOTE, PsxUi.COL_DIM)
	list = _list(300.0, 200.0)
	list.activated.connect(_on_activated)
	list.adjusted.connect(_on_adjusted)
	keys = _list(230.0, 330.0)
	keys.visible = false
	keys.activated.connect(_on_key_row)
	keys.adjusted.connect(func(id, _d): _on_key_row(id))
	Settings.changed.connect(func(_k): if visible: _refresh())


func _label(pos: Vector2, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	PsxUi.style(l, fs, col)
	add_child(l)
	return l


## A list like the pack's options: capitals, no ">>", values on the right.
func _list(value_x: float, value_w: float) -> MenuList:
	var m := MenuList.new()
	m.position = LIST_AT
	m.font_size = PsxUi.SIZE_ROW
	m.spacing = 22.0
	m.prefix = ""
	m.upper = true
	m.value_x = value_x
	m.value_w = value_w
	add_child(m)
	return m


func open() -> void:
	_dim.visible = true
	_bg.modulate = tint
	visible = true
	_show_keys(false)
	_refresh()
	list.select(0, false)


func is_open() -> bool:
	return visible


func _pct(v: float) -> String:
	return "%d%%" % int(round(v * 100.0))


func _onoff(b: bool) -> String:
	return "on" if b else "off"


## A volume row: the slider and its percentage.
func _vol(id: String, text: String) -> Dictionary:
	var v := float(Settings.volume[id])
	return {"id": id, "text": text, "value": _pct(v), "slider": v, "quiet": true}


func _toggle(id: String, text: String, on: bool) -> Dictionary:
	return {"id": id, "text": text, "value": _onoff(on), "choices": ["on", "off"]}


func _refresh() -> void:
	var sel := list.selected
	list.set_items([
		_vol("master", "master volume"),
		_vol("effects", "effects"),
		_vol("ambience", "ambience"),
		_vol("creature", "creature"),
		_toggle("fullscreen", "fullscreen", Settings.fullscreen),
		_toggle("vsync", "vsync", Settings.vsync),
		{"id": "brightness", "text": "brightness"},
		{"id": "text_size", "text": "text size", "value": Settings.text_size, "choices": ["normal", "large"]},
		_toggle("screen_shake", "screen shake", Settings.screen_shake),
		{"id": "keys", "text": "keys"},
		{"id": "back", "text": "back", "quiet": true},
	])
	if sel >= 0:
		list.selected = sel
	var rows := []
	for a: String in Settings.REBINDABLE:
		var k := "[press a key]" if capturing == a else Controls.keys_text([a])
		rows.append({"id": a, "text": Settings.action_name(a), "value": k})
	rows.append({"id": "reset", "text": "reset to defaults"})
	rows.append({"id": "back", "text": "back", "quiet": true})
	var ksel := keys.selected
	keys.set_items(rows)
	if ksel >= 0:
		keys.selected = ksel
	if keys.visible:
		_head_text = "KEYS"
		_hint.text = ("press the new key for %s   [esc] cancel" % Settings.action_name(capturing)) if capturing != "" \
				else "[enter] change a key (the second key, like the arrows, stays)   [esc] back"
	else:
		_head_text = "SETTINGS"
		_hint.text = "[left / right] change   [enter] open   [esc] back"
	_head.queue_redraw()


func _show_keys(on: bool) -> void:
	keys.visible = on
	keys.active = on
	list.visible = not on
	list.active = not on
	capturing = ""
	_refresh()


func _on_adjusted(id: String, dir: int) -> void:
	match id:
		"master", "effects", "ambience", "creature":
			Settings.set_volume(id, snappedf(float(Settings.volume[id]) + 0.1 * dir, 0.1))
			# on the bus it sets, pitched by the new level: you hear it
			AudioDirector.menu_sound("adjust", 0.75 + 0.5 * float(Settings.volume[id]), Settings.VOLUME_BUSES[id])
		"fullscreen":
			Settings.set_fullscreen(not Settings.fullscreen)
		"vsync":
			Settings.set_vsync(not Settings.vsync)
		"text_size":
			Settings.set_text_size("large" if Settings.text_size == "normal" else "normal")
		"screen_shake":
			Settings.set_screen_shake(not Settings.screen_shake)
	_refresh()


func _on_activated(id: String) -> void:
	match id:
		"brightness":
			open_brightness()
		"keys":
			_show_keys(true)
			keys.select(0, false)
		"back":
			close()


func open_brightness() -> void:
	list.active = false
	_bright = BrightnessScreen.new()
	add_child(_bright)
	_bright.done.connect(func():
		AudioDirector.menu_sound("back")
		_bright.queue_free()
		_bright = null
		list.active = true
		list.select_id("brightness"))
	_bright.open()


func _on_key_row(id: String) -> void:
	match id:
		"reset":
			Settings.reset_keys()
		"back":
			AudioDirector.menu_sound("back")
			_show_keys(false)
			list.select_id("keys")
		_:
			capturing = id
			keys.active = false
	_refresh()


func close() -> void:
	AudioDirector.menu_sound("back")
	visible = false
	capturing = ""
	closed.emit()


## Waiting for a key: the next key or mouse button is it (esc cancels).
func _input(event: InputEvent) -> void:
	if not visible or capturing == "":
		return
	var ev: InputEvent = null
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE and capturing != "pause":
			AudioDirector.menu_sound("back")
			_end_capture()
			get_viewport().set_input_as_handled()
			return
		var k := InputEventKey.new()
		k.physical_keycode = (event as InputEventKey).physical_keycode if (event as InputEventKey).physical_keycode != 0 else (event as InputEventKey).keycode
		ev = k
	elif event is InputEventMouseButton and event.pressed:
		var m := InputEventMouseButton.new()
		m.button_index = (event as InputEventMouseButton).button_index
		ev = m
	if ev == null:
		return
	Settings.rebind(capturing, ev)
	AudioDirector.menu_sound("confirm")
	_end_capture()
	get_viewport().set_input_as_handled()


func _end_capture() -> void:
	capturing = ""
	keys.active = true
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or capturing != "" or _bright != null:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if keys.visible:
			AudioDirector.menu_sound("back")
			_show_keys(false)
			list.select_id("keys")
		else:
			close()
		get_viewport().set_input_as_handled()
