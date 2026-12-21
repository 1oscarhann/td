extends Node2D
## The title, in the PSX UI pack's look (PsxUi): its dark rust smear full
## screen, the logo top left (art/ui/logo.png, tools/make_logo.py): "it's
## warm" cold on the bright part of the smear, "down here" sunk into the dark
## part, melting, with a heat shimmer (logo_heat.gdshader) and the old
## blinking block cursor after it. The menu as the pack draws it:
## ">>  new shift", the selected one white with a soft halo.
## (The live crack scene this replaced is gone, on purpose.)
## Sound: a low drone (ObsydianX), the hum and far drips under it. Once per
## launch, after 60 s without input: three slow taps from below.
## Never anything of the Thing, here or in any menu.
## Once you've finished it (Settings.finished): the logo reads "it's warm in
## here" (like the window), the shimmer has taken the whole name, the smear
## has gone warm, and the cursor has stopped blinking.

const IDLE_TAPS := 60.0
const SAVE_CONFIRM := "start a new shift? your last one will be lost."
const NAME := "it's warm down here"
const NAME_AFTER := "it's warm in here"
## The smear after the ending: the cold white at the top has gone warm.
const WARM_TINT := Color(1.0, 0.80, 0.66)
const MENU_AT := Vector2(40, 124)
const LOGO := "res://art/ui/logo.png"
const LOGO_AFTER := "res://art/ui/logo_after.png"
const LOGO_AT := Vector2(20, 8)
## The block cursor, in the logo's own pixels (make_logo.py prints these):
## after the warm line's last letter, on its baseline.
const LOGO_CURSOR := Rect2(267, 36, 12, 28)
const LOGO_AFTER_CURSOR := Rect2(184, 34, 12, 28)
const CURSOR_COL := Color8(190, 58, 30)
const CURSOR_EDGE := Color8(20, 6, 8, 200)

var idle := 0.0
var taps_played := false
var _t := 0.0
var _hum: AudioStreamPlayer
var _drone: AudioStreamPlayer
var _next_drip := 2.0
var _ui: CanvasLayer
var _bg: TextureRect
var menu: MenuList
var _title: Control
var logo: TextureRect
var _panel: NinePatchRect
var _confirm: MenuList
var _confirm_label: Label
var settings_menu: SettingsMenu
var _controls: Label
var _busy := false
var finished := false            # (Settings.finished when the title opened)


func _ready() -> void:
	AudioDirector.silence_all(false)        # (the ending's last second mutes everything)
	get_tree().paused = false
	finished = Settings.finished
	_build_audio()
	_build_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	_t += delta
	idle += delta
	_update_audio(delta)
	if _title != null:
		_title.queue_redraw()


# ------------------------------------------------------------------ sound

func _build_audio() -> void:
	AudioDirector.set_reverb(0.9, 0.35)
	_hum = AudioStreamPlayer.new()
	_hum.stream = AudioDirector.get_stream("hum")
	_hum.bus = AudioDirector.AMBIENCE_BUS
	_hum.volume_db = -60.0
	add_child(_hum)
	_hum.play()
	create_tween().tween_property(_hum, "volume_db", -22.0, 3.0)
	_drone = AudioDirector.menu_drone(self, Settings.finished)
	if _drone != null:
		create_tween().tween_property(_drone, "volume_db", AudioDirector.MENU_DRONE_DB, 4.0)


func _update_audio(delta: float) -> void:
	_next_drip -= delta
	if _next_drip <= 0.0:
		_next_drip = randf_range(2.5, 7.0)
		# Far off: somewhere down there, or off to the sides.
		var at := Vector2(randf_range(-200.0, 840.0), randf_range(260.0, 480.0))
		AudioDirector.play_at("drip", at, randf_range(-22.0, -14.0), 0.15, 1400.0)
	if idle >= IDLE_TAPS and not Settings.title_taps_done:
		Settings.title_taps_done = true
		taps_played = true
		_taps()


## Three slow taps from somewhere below. Once per launch.
func _taps() -> void:
	var x := 320.0 + randf_range(-60.0, 60.0)
	for i in 3:
		AudioDirector.play_at("tap", Vector2(x, 520.0), -6.0 - float(i) * 0.5, 0.04, 1600.0, 0.85)
		await get_tree().create_timer(1.6, false).timeout
		if not is_inside_tree():
			return


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventJoypadButton:
		idle = 0.0


# ------------------------------------------------------------------ menu

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 10
	add_child(_ui)
	var back := Control.new()
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(back)
	_bg = PsxUi.backdrop(back, WARM_TINT if finished else Color.WHITE)
	logo = TextureRect.new()
	logo.texture = load(LOGO_AFTER if finished else LOGO)
	logo.position = LOGO_AT
	logo.size = logo.texture.get_size()
	logo.stretch_mode = TextureRect.STRETCH_KEEP
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heat := ShaderMaterial.new()
	heat.shader = load("res://scenes/title/logo_heat.gdshader")
	heat.set_shader_parameter("warm_from", 0.0 if finished else 0.40)
	logo.material = heat
	_ui.add_child(logo)
	_title = Control.new()
	_title.position = Vector2.ZERO
	_title.size = Vector2(640, 100)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.draw.connect(_draw_title)
	_ui.add_child(_title)
	menu = MenuList.new()
	menu.position = MENU_AT
	menu.font_size = PsxUi.SIZE_TITLE_MENU
	menu.spacing = 32.0
	_ui.add_child(menu)
	_refresh_menu()
	menu.activated.connect(_on_menu)
	var ver := Label.new()
	ver.text = "v" + str(ProjectSettings.get_setting("application/config/version", "0"))
	PsxUi.style(ver, PsxUi.SIZE_NOTE, Color(PsxUi.COL_DIM, 0.8))
	ver.position = Vector2(640 - 44, 360 - 24)
	_ui.add_child(ver)
	# The yes / no question (new shift over a save), on the pack's text block.
	_panel = PsxUi.panel(_ui, Rect2(90, 118, 460, 126))
	_panel.visible = false
	_confirm_label = Label.new()
	_confirm_label.text = SAVE_CONFIRM.replace("? ", "?\n")     # (two lines: the question, then what it costs)
	PsxUi.style(_confirm_label, PsxUi.SIZE_ROW, PsxUi.COL_SEL)
	_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_label.position = Vector2(20, 16)
	_confirm_label.size = Vector2(420, 54)
	_panel.add_child(_confirm_label)
	_confirm = MenuList.new()
	_confirm.horizontal = true
	_confirm.prefix = ""
	_confirm.upper = true
	_confirm.item_w = 80.0
	_confirm.font_size = PsxUi.SIZE_MENU
	_confirm.spacing = 30.0
	_confirm.set_items([{"id": "yes", "text": "yes", "quiet": true}, {"id": "no", "text": "no", "quiet": true}])
	_confirm.position = Vector2(230 - 70, 80)
	_confirm.selected = 1
	_confirm.activated.connect(_on_confirm)
	_panel.add_child(_confirm)
	_confirm.visible = false
	settings_menu = SettingsMenu.new()
	settings_menu.tint = _bg.modulate
	settings_menu.visible = false
	settings_menu.closed.connect(_back_to_menu)
	_ui.add_child(settings_menu)
	_controls = Label.new()
	_controls.position = Vector2(40, 84)
	PsxUi.style_list(_controls)
	_controls.visible = false
	_ui.add_child(_controls)


func _refresh_menu() -> void:
	menu.set_items([
		{"id": "continue", "text": "continue", "enabled": SaveStates.has_save(), "quiet": true},
		{"id": "new", "text": "new shift", "quiet": true},
		{"id": "settings", "text": "settings"},
		{"id": "controls", "text": "controls"},
		{"id": "credits", "text": "credits"},
		{"id": "quit", "text": "quit"},
	])


## The logo's cursor (or "CONTROLS" over the controls) top left.
func _draw_title() -> void:
	var on_menu := not (settings_menu != null and settings_menu.visible) and not (_controls != null and _controls.visible)
	if logo != null:
		logo.visible = on_menu
	if settings_menu != null and settings_menu.visible:
		return                                # (the settings draw their own)
	if _controls != null and _controls.visible:
		PsxUi.draw_heading(_title, Vector2(22, 50), "CONTROLS")
		return
	# The block cursor, blinking (still, after the ending), ember like the
	# warm line, with its dark edge.
	if finished or fmod(_t, 1.06) < 0.53:
		var r := LOGO_AFTER_CURSOR if finished else LOGO_CURSOR
		r.position += LOGO_AT
		_title.draw_rect(r.grow(1), CURSOR_EDGE)
		_title.draw_rect(r, CURSOR_COL)
		_title.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), CURSOR_COL.lightened(0.3))


func _show_menu(on: bool) -> void:
	menu.visible = on
	menu.active = on


func _on_menu(id: String) -> void:
	if _busy:
		return
	match id:
		"continue":
			_busy = true
			AudioDirector.play_ui("menu_start", -6.0)
			await _fade_out()
			SaveStates.continue_game()
		"new":
			if SaveStates.has_save():
				AudioDirector.menu_sound("confirm")
				_show_menu(false)
				_panel.visible = true
				_confirm_label.visible = true
				_confirm.visible = true
				_confirm.active = true
				_confirm.select(1, false)
			else:
				_new_shift()
		"settings":
			_show_menu(false)
			settings_menu.open()
		"controls":
			_show_menu(false)
			_controls.text = "\n".join(Controls.lines()) + "\n\n[%s] back" % Controls.keys_text(["pause"])
			_controls.visible = true
		"credits":
			_busy = true
			await _fade_out()
			get_tree().change_scene_to_file("res://scenes/title/credits.tscn")
		"quit":
			get_tree().quit()


func _on_confirm(id: String) -> void:
	_confirm.visible = false
	_confirm.active = false
	_confirm_label.visible = false
	_panel.visible = false
	if id == "yes":
		_new_shift()
	else:
		AudioDirector.menu_sound("back")
		_back_to_menu()
		menu.select_id("new")


func _new_shift() -> void:
	_busy = true
	AudioDirector.play_ui("menu_start", -4.0)
	await _fade_out()
	SaveStates.new_game()


func _back_to_menu() -> void:
	_controls.visible = false
	_show_menu(true)


func _fade_out() -> void:
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(fade)
	var tw := create_tween().set_parallel()
	tw.tween_property(fade, "color:a", 1.0, 0.8)
	tw.tween_property(_hum, "volume_db", -60.0, 0.8)
	if _drone != null:
		tw.tween_property(_drone, "volume_db", -60.0, 1.2)
	await tw.finished


func _unhandled_input(event: InputEvent) -> void:
	var back := event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")
	if not back:
		return
	if _controls.visible:
		AudioDirector.menu_sound("back")
		_back_to_menu()
		menu.select_id("controls")
	elif _confirm.visible:
		_on_confirm("no")
	else:
		return
	get_viewport().set_input_as_handled()
