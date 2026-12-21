class_name MenuList
extends Control
## The menus' one look, the PSX UI pack's (PsxUi): ">>  new shift" in light
## grey; the selected item goes white with a soft pink-grey halo. Greyed-out
## items are dark.
## Sounds (AudioDirector.menu_sound, ObsydianX): a glitch grain when the
## selection moves, a piano cluster on enter, the drum grain when a choice
## flips, the synth grain when a slider moves, the drum low when a greyed-out
## item is clicked. An item with "quiet": true makes none on enter or change:
## whoever handles it plays its own (a new shift's hit, back's lower cluster).
## Used by the title, the pause menu, the settings and the yes / no question.
##
## Items: {id, text, value ("" = none), enabled, slider (0..1, a tick bar),
## choices (["on", "off"]: drawn "[ ON / OFF ]", the current one lit), quiet}.
## Items with a value change with left / right or a click on the value.
## Keys: up / down (W / S, arrows), enter / space / E, left / right (A / D).
## A horizontal list (yes / no) moves with left / right as well.

signal activated(id: String)
signal adjusted(id: String, dir: int)

var items: Array = []
var selected := -1
## null: PsxUi.font_for(font_size) (tight at big sizes, plain at small).
var font: Font = null
var font_size := PsxUi.SIZE_MENU
var spacing := 26.0
## Drawn before every item (the pack's ">>"). "" for none.
var prefix := ">>  "
## Draw the words in capitals (the settings, like the pack's options screen).
var upper := false
## Where a value column starts (settings rows), in px from the left, and how
## wide it is (sliders and "[ A / B ]" choices fit in it).
var value_x := 220.0
var value_w := 150.0
## Side by side (yes / no) instead of one under another: each item_w wide.
var horizontal := false
var item_w := 90.0
## False: ignores the keyboard (another menu is on top of it).
var active := true
var _warm: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_items(list: Array) -> void:
	items = []
	for it in list:
		var d: Dictionary = {"id": str(it.get("id", "")), "text": str(it.get("text", "")),
				"value": str(it.get("value", "")), "enabled": bool(it.get("enabled", true)),
				"slider": float(it.get("slider", -1.0)), "choices": it.get("choices", []),
				"quiet": bool(it.get("quiet", false))}
		items.append(d)
	_warm.resize(items.size())
	for i in _warm.size():
		if _warm[i] == null:
			_warm[i] = 0.0
	_fit()
	if selected < 0 or selected >= items.size() or not items[selected].enabled:
		selected = _first_enabled()
	queue_redraw()


## Sized to cover every item (the mouse hovers and clicks inside it).
func _fit() -> void:
	var w := 0.0
	var has_value := false
	for it in items:
		w = maxf(w, _f().get_string_size(_label(it), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		if it.value != "" or it.slider >= 0.0:
			has_value = true
	if has_value:
		w = maxf(w, value_x + value_w)
	if horizontal:
		custom_minimum_size = Vector2(item_w * items.size(), spacing)
	else:
		custom_minimum_size = Vector2(w + 12.0, spacing * items.size() + 4.0)
	size = custom_minimum_size


func _f() -> Font:
	return font if font != null else PsxUi.font_for(font_size)


func _label(it: Dictionary) -> String:
	var t: String = it.text.to_upper() if upper else it.text
	return prefix + t


func set_value(id: String, v: String) -> void:
	for it in items:
		if it.id == id:
			it.value = v
	queue_redraw()


func set_enabled(id: String, on: bool) -> void:
	for it in items:
		if it.id == id:
			it.enabled = on
	queue_redraw()


func selected_id() -> String:
	return items[selected].id if selected >= 0 and selected < items.size() else ""


func select_id(id: String, sound := false) -> void:
	for i in items.size():
		if items[i].id == id:
			select(i, sound)


func select(i: int, sound := true) -> void:
	if i < 0 or i >= items.size() or not items[i].enabled:
		return
	if i != selected and sound:
		AudioDirector.menu_sound("move")
	selected = i
	queue_redraw()


func _first_enabled() -> int:
	for i in items.size():
		if items[i].enabled:
			return i
	return -1


func move(step: int) -> void:
	if items.is_empty():
		return
	var i := selected
	for _n in items.size():
		i = clampi(i + step, 0, items.size() - 1)
		if items[i].enabled:
			select(i)
			return


func activate() -> void:
	if selected >= 0 and items[selected].enabled:
		_fire(selected)


## Enter (or a click) on item i: its sound, then the signal.
func _fire(i: int) -> void:
	if not items[i].quiet:
		AudioDirector.menu_sound("confirm")
	activated.emit(items[i].id)


## Left / right (or a click on the value) on item i.
func _adjust(i: int, dir: int) -> void:
	var it: Dictionary = items[i]
	if not it.quiet:
		if not (it.choices as Array).is_empty():
			AudioDirector.menu_sound("toggle")
		elif float(it.slider) >= 0.0:
			AudioDirector.menu_sound("adjust", 0.75 + 0.5 * clampf(float(it.slider) + 0.1 * dir, 0.0, 1.0))
		else:
			AudioDirector.menu_sound("confirm")
	adjusted.emit(it.id, dir)


func _has_value(i: int) -> bool:
	return i >= 0 and i < items.size() and (items[i].value != "" or float(items[i].slider) >= 0.0)


func _process(delta: float) -> void:
	var redraw := false
	for i in _warm.size():
		var target := 1.0 if i == selected and items[i].enabled else 0.0
		var w := move_toward(float(_warm[i]), target, delta * 7.0)
		if w != _warm[i]:
			_warm[i] = w
			redraw = true
	if redraw:
		queue_redraw()


func _row_at(pos: Vector2) -> int:
	var i := int(floor(pos.x / item_w)) if horizontal else int(floor(pos.y / spacing))
	return i if i >= 0 and i < items.size() else -1


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm != null:
		var i := _row_at(mm.position)
		if i >= 0 and items[i].enabled:
			select(i)
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var i := _row_at(mb.position)
		if i < 0:
			return
		if not items[i].enabled:
			AudioDirector.menu_sound("deny")
			accept_event()
			return
		select(i, false)
		if _has_value(i):
			_adjust(i, -1 if mb.position.x < value_x + value_w * 0.5 else 1)
		else:
			_fire(i)
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not active or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	var kc := key.keycode
	var left := kc in [KEY_LEFT, KEY_A] or event.is_action_pressed("move_left", true)
	var right := kc in [KEY_RIGHT, KEY_D] or event.is_action_pressed("move_right", true)
	if kc in [KEY_UP, KEY_W] or event.is_action_pressed("move_up", true):
		move(-1)
	elif kc in [KEY_DOWN, KEY_S] or event.is_action_pressed("move_down", true):
		move(1)
	elif horizontal and (left or right):
		move(-1 if left else 1)
	elif left or right:
		if _has_value(selected):
			_adjust(selected, -1 if left else 1)
		else:
			return
	elif not key.echo and (kc in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or event.is_action_pressed("interact")):
		if _has_value(selected):
			_adjust(selected, 1)
		else:
			activate()
	else:
		return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	var asc := _f().get_ascent(font_size)
	for i in items.size():
		var it: Dictionary = items[i]
		var w := float(_warm[i])
		var col := PsxUi.COL_OFF if not it.enabled else PsxUi.COL_TEXT.lerp(PsxUi.COL_SEL, w)
		var glow := w if it.enabled else 0.0
		var at := Vector2(item_w * i, asc) if horizontal else Vector2(0, spacing * i + asc)
		at = at.round()
		PsxUi.draw_glow_string(self, _f(), at, _label(it), font_size, col, glow)
		var sel: bool = i == selected and bool(it.enabled)
		if float(it.slider) >= 0.0:
			var mid := at.y - _f().get_ascent(font_size) * 0.36
			PsxUi.draw_slider(self, Vector2(value_x, mid), value_w - 74.0, float(it.slider), sel)
			_draw_right(at.y, it.value, col if sel else PsxUi.COL_DIM, 0.0)
		elif not (it.choices as Array).is_empty():
			_draw_choices(at.y, it, sel)
		elif it.value != "":
			var v: String = it.value.to_upper() if upper else it.value
			_draw_right(at.y, ("<  %s  >" % v) if sel else v, col if sel else PsxUi.COL_DIM, glow * 0.6)


## Right-aligned in the value column.
func _draw_right(y: float, text: String, col: Color, glow: float) -> void:
	var tw := _f().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	PsxUi.draw_glow_string(self, _f(), Vector2(roundf(value_x + value_w - tw), y), text, font_size, col, glow)


## "[ ON / OFF ]": the current choice lit (white, haloed when selected), the
## other dim; right-aligned in the value column, like the pack's.
func _draw_choices(y: float, it: Dictionary, sel: bool) -> void:
	var parts := []
	var ch: Array = it.choices
	parts.append(["[ ", PsxUi.COL_DIM, false])
	for k in ch.size():
		var word: String = str(ch[k])
		var cur: bool = word == str(it.value)
		parts.append([word.to_upper() if upper else word,(PsxUi.COL_SEL if sel else PsxUi.COL_TEXT) if cur else PsxUi.COL_OFF, cur and sel])
		if k < ch.size() - 1:
			parts.append([" / ", PsxUi.COL_DIM, false])
	parts.append([" ]", PsxUi.COL_DIM, false])
	var total := 0.0
	for p in parts:
		total += _f().get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := roundf(value_x + value_w - total)
	for p in parts:
		PsxUi.draw_glow_string(self, _f(), Vector2(x, y), p[0], font_size, p[1], 0.7 if p[2] else 0.0)
		x += _f().get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
