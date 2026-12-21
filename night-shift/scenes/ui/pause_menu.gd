extends Control
## Esc: the pause menu. Everything stops (the tree is paused: creatures, holds,
## grabs, breath, timers, the voice), so pausing can never skip a hold.
##   resume                   (or Esc again)
##   restart from checkpoint  back to your last checkpoint, like after a death
##                            but without dying: the way out if you're ever stuck
##   controls                 the keys (from the real InputMap: Controls)
##   settings                 the same settings as the title (SettingsMenu)
##   quit to title            (the game is saved at every checkpoint)
## The PSX UI pack's pause screen (PsxUi): the game dimmed behind, the pack's
## "PAUSE" lettering, ">>  resume" and so on. The controls and the settings
## are full screens on the pack's smear, like the title's.

signal restart_requested
signal quit_requested

var menu: MenuList
var settings_menu: SettingsMenu
var _controls: Label
var _box: Control
var _sub: TextureRect               # the smear, behind the controls
var _sub_head: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.0, 0.01, 0.80)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_box = Control.new()
	_box.position = Vector2(40, 96)
	_box.size = Vector2(320, 190)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	# PAUSE, in the pixel font like everything else (light: it's over the game).
	var title := Control.new()
	title.name = "PauseText"
	title.size = Vector2(320, 44)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.draw.connect(func(): PsxUi.draw_heading(title, Vector2(0, 34), "PAUSE", PsxUi.SIZE_HEAD,
			PsxUi.HEAD_LIGHT, PsxUi.HEAD_LIGHT_RIM))
	_box.add_child(title)
	menu = MenuList.new()
	menu.position = Vector2(0, 48)
	menu.font_size = PsxUi.SIZE_MENU
	menu.spacing = 27.0
	_box.add_child(menu)
	menu.set_items([
		{"id": "resume", "text": "resume", "quiet": true},
		{"id": "restart", "text": "restart from checkpoint"},
		{"id": "controls", "text": "controls"},
		{"id": "settings", "text": "settings"},
		{"id": "quit", "text": "quit to title"},
	])
	menu.activated.connect(_on_menu)
	_sub = PsxUi.backdrop(self)
	move_child(_sub, get_child_count() - 1)
	_sub.visible = false
	_sub_head = Control.new()
	_sub_head.size = Vector2(640, 70)
	_sub_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_head.draw.connect(func(): PsxUi.draw_heading(_sub_head, Vector2(22, 50), "CONTROLS"))
	_sub_head.visible = false
	add_child(_sub_head)
	_controls = Label.new()
	_controls.position = Vector2(40, 84)
	PsxUi.style_list(_controls)
	_controls.visible = false
	add_child(_controls)
	settings_menu = SettingsMenu.new()
	settings_menu.backdrop = false
	settings_menu.visible = false
	settings_menu.closed.connect(func():
		_box.visible = true
		menu.active = true
		menu.select_id("settings"))
	add_child(settings_menu)
	# The version in a corner, so bug reports say which build.
	var ver := Label.new()
	ver.text = "v" + str(ProjectSettings.get_setting("application/config/version", "0"))
	# Bottom left (the game's own is bottom right), in the box so it goes when
	# the controls or the settings cover the screen.
	ver.position = Vector2(8, 360 - 24) - _box.position
	PsxUi.style(ver, PsxUi.SIZE_NOTE, Color(PsxUi.COL_DIM, 0.8))
	_box.add_child(ver)


func _on_menu(id: String) -> void:
	match id:
		"resume":
			close()
		"restart":
			close(true)
			restart_requested.emit()
		"controls":
			_show_controls()
		"settings":
			_box.visible = false
			menu.active = false
			settings_menu.open()
		"quit":
			visible = false
			quit_requested.emit()


func _show_controls() -> void:
	_controls.text = "\n".join(Controls.lines()) + "\n\n[%s] back" % Controls.keys_text(["pause"])
	_controls.visible = true
	_sub.visible = true
	_sub_head.visible = true
	_box.visible = false
	menu.active = false


func controls_open() -> bool:
	return _controls != null and _controls.visible


func settings_open() -> bool:
	return settings_menu != null and settings_menu.visible


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_box.visible = true
	_controls.visible = false
	_sub.visible = false
	_sub_head.visible = false
	settings_menu.visible = false
	menu.active = true
	menu.select(0, false)
	get_tree().paused = true
	AudioDirector.menu_sound("pause")


## Back out one level (the controls), or close. `quiet`: no back sound (the
## restart plays its own confirm).
func close(quiet := false) -> void:
	if settings_open():
		return                              # (the settings handle their own Esc)
	if not quiet:
		AudioDirector.menu_sound("back")
	if controls_open():
		_controls.visible = false          # back to the menu first
		_sub.visible = false
		_sub_head.visible = false
		_box.visible = true
		menu.active = true
		menu.select_id("controls")
		return
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or settings_open():
		return
	if event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
