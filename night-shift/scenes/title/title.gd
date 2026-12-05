extends Node2D
## The title: live, in the engine, with the game's own tiles.
## Black rock, a jagged crack running down into the dark, warm light bleeding up
## out of it, embers drifting up, and the worker standing small at the lip with
## his back to us. The mouse is the torch: its light lands on the rock.
## Bottom left: "it's warm down here" and a blinking block cursor. The menu is
## plain lowercase text. Sound: the hum and far drips, nothing else (no music).
## Once per launch, after 60 s without input: three slow taps from below.
## Never anything of the Thing, here or in any menu.
## Once you've finished it (Settings.finished): he isn't there. Only his torch,
## lying on the step at the lip, still on, its beam going down into the crack.
## The mouse does nothing to the light any more; it's not yours.

const TILE := 16
## The rock: '#' solid, '.' open (the cave), 'c' the crack (open, warm).
const MAP := [
	"########################################",
	"#######.....####...######.....##########",
	"####..............................######",
	"###.....................................",
	"##......................................",
	"#.......................................",
	"#.......................................",
	"##......................................",
	"##......................................",
	"#.......................................",
	"##.....................................#",
	"###....................................#",
	"####..................................##",
	"#####...............................####",
	"##################cccc##################",
	"###################ccc##################",
	"###################cc###################",
	"###################ccc##################",
	"####################ccc#################",
	"#####################cc#################",
	"####################cc##################",
	"####################ccc#################",
	"#####################cc#################",
	"#####################cc#################",
]
const CRACK_TOP := Vector2(20.5 * TILE, 14 * TILE)
const WORKER_FEET := Vector2(18.2 * TILE, 14 * TILE)
const IDLE_TAPS := 60.0
const SAVE_CONFIRM := "start a new shift? your last one will be lost."

const COL_TITLE := Color(0.86, 0.80, 0.70)
const COL_DIM := Color(0.40, 0.39, 0.37)

var idle := 0.0
var taps_played := false
var _t := 0.0
var _torch: PointLight2D
var _torch_target := Vector2(300, 150)
var _warm: PointLight2D
var _lip: PointLight2D
var _glow: Sprite2D
var _embers: Node2D
var _ember_list: Array = []
var _hum: AudioStreamPlayer
var _next_drip := 2.0
var _ui: CanvasLayer
var menu: MenuList
var _title: Control
var _confirm: MenuList
var _confirm_label: Label
var settings_menu: SettingsMenu
var _controls: Label
var _busy := false
var finished := false            # (Settings.finished when the title opened)
var _left_torch: PointLight2D    # his torch, on the step
var _left_glow: Sprite2D
const LEFT_TORCH_AT := Vector2(18.6 * TILE, 14 * TILE - 2)   # on the lip, by the crack
const LEFT_TORCH_AIM := 1.12                                 # rad: down, into the crack


func _ready() -> void:
	AudioDirector.silence_all(false)        # (the ending's last second mutes everything)
	get_tree().paused = false
	var dark := CanvasModulate.new()
	dark.color = Color(0.085, 0.08, 0.09)
	add_child(dark)
	_build_rock()
	_build_lights()
	_embers = Node2D.new()
	var em := CanvasItemMaterial.new()
	em.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_embers.material = em
	_embers.z_index = 3
	_embers.draw.connect(_draw_embers)
	add_child(_embers)
	for i in 46:
		_ember_list.append(_new_ember(true))
	finished = Settings.finished
	if finished:
		_torch.enabled = false
		_torch.visible = false
		_build_left_torch()
	else:
		var worker := Node2D.new()
		worker.name = "Worker"
		worker.z_index = 2
		worker.position = WORKER_FEET
		worker.draw.connect(_draw_worker.bind(worker))
		add_child(worker)
	_build_audio()
	_build_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ------------------------------------------------------------------ the rock

func _build_rock() -> void:
	var ts := TileSetBuilder.build()
	var variants := TileSetBuilder.variant_count(ts)
	var back := TileMapLayer.new()
	back.tile_set = ts
	add_child(back)
	var rock := TileMapLayer.new()
	rock.tile_set = ts
	rock.z_index = 1
	add_child(rock)
	for y in MAP.size():
		for x in (MAP[y] as String).length():
			var cell := Vector2i(x, y)
			var h := absi(x * 73856093 ^ y * 19349663) % 10
			var v := mini(2 if h >= 8 else (1 if h >= 6 else 0), variants - 1)
			if _solid(x, y):
				rock.set_cell(cell, 0, Vector2i(_solid_tile(x, y), v))
			else:
				back.set_cell(cell, 0, Vector2i(TileSetBuilder.WALL_STONE, v))


func _solid(x: int, y: int) -> bool:
	if y < 0 or y >= MAP.size():
		return true
	var row: String = MAP[y]
	if x < 0 or x >= row.length():
		return true
	return row[x] == "#"


func _solid_tile(x: int, y: int) -> int:
	if not _solid(x, y - 1):
		return TileSetBuilder.FLOOR_STONE
	if not _solid(x, y + 1):
		return TileSetBuilder.CEIL_STONE
	if not _solid(x - 1, y) or not _solid(x + 1, y):
		return TileSetBuilder.SIDE_STONE
	return TileSetBuilder.ROCK


# ------------------------------------------------------------------ light

func _build_lights() -> void:
	# Deep in the crack: warm, and the rock only lets it out through the crack.
	_warm = PointLight2D.new()
	_warm.texture = LightTextures.radial(512)
	_warm.texture_scale = 1.5
	_warm.color = Color(1.0, 0.50, 0.20)
	_warm.energy = 1.9
	_warm.position = Vector2(21 * TILE, 21 * TILE)
	_warm.shadow_enabled = true
	_warm.shadow_item_cull_mask = GameState.LIGHT_ENV
	add_child(_warm)
	# Just inside the lip: what gets out lights the rock above, warm, and the
	# rock either side keeps it to a fan coming up out of the crack.
	_lip = PointLight2D.new()
	_lip.texture = LightTextures.radial(512)
	_lip.texture_scale = 0.9
	_lip.color = Color(1.0, 0.56, 0.26)
	_lip.energy = 1.5
	_lip.position = CRACK_TOP + Vector2(0, 18)
	_lip.shadow_enabled = true
	_lip.shadow_item_cull_mask = GameState.LIGHT_ENV
	add_child(_lip)
	# The lip itself and the ground he stands on, warm from below.
	var edge := PointLight2D.new()
	edge.texture = LightTextures.radial(256)
	edge.texture_scale = 0.45
	edge.color = Color(1.0, 0.55, 0.25)
	edge.energy = 0.7
	edge.position = CRACK_TOP + Vector2(0, -4)
	add_child(edge)
	# The heat haze over the crack: a soft warm glow, added on top.
	_glow = Sprite2D.new()
	_glow.texture = LightTextures.ellipse(128, 128)
	_glow.scale = Vector2(0.55, 1.3)
	_glow.position = CRACK_TOP + Vector2(0, -10)
	_glow.modulate = Color(1.0, 0.45, 0.15, 0.22)
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow.material = gm
	_glow.z_index = 2
	add_child(_glow)
	var deep := Sprite2D.new()
	deep.texture = LightTextures.ellipse(128, 128)
	deep.scale = Vector2(0.35, 1.6)
	deep.position = Vector2(21 * TILE, 19 * TILE)
	deep.modulate = Color(1.0, 0.40, 0.12, 0.30)
	deep.material = gm
	deep.z_index = 2
	add_child(deep)
	# The torch: you're behind him with it, and it lands where you point.
	_torch = PointLight2D.new()
	var tex := LightTextures.radial(256)
	tex.gradient.add_point(0.3, Color(0.9, 0.9, 0.9, 1.0))
	tex.gradient.add_point(0.55, Color(0.35, 0.35, 0.35, 1.0))
	_torch.texture = tex
	_torch.texture_scale = 0.55
	_torch.color = Color(1.0, 0.88, 0.68)
	_torch.energy = 1.8
	_torch.position = _torch_target
	add_child(_torch)


func _process(delta: float) -> void:
	_t += delta
	idle += delta
	# The torch trails the mouse a little (it's heavy), and shakes a touch.
	var m := get_local_mouse_position()
	if Rect2(Vector2.ZERO, Vector2(640, 360)).has_point(m):
		_torch_target = m
	_torch.position = _torch.position.lerp(_torch_target, 1.0 - exp(-delta * 14.0))
	_torch.energy = 1.8 + 0.06 * sin(_t * 23.0) * sin(_t * 7.3)
	if _left_torch != null:
		# The battery's going: a slow sag and a rare stutter.
		var stutter := 0.35 if fmod(_t, 9.7) < 0.09 else 0.0
		_left_torch.energy = 2.1 + 0.08 * sin(_t * 0.6) - stutter
		_left_glow.modulate.a = 0.75 - stutter
	# The warm light breathes and flickers like something burning far down.
	_warm.energy = 1.9 + 0.25 * sin(_t * 0.9) + 0.12 * sin(_t * 5.3 + 1.0) * sin(_t * 3.1)
	_lip.energy = 1.5 + 0.2 * sin(_t * 1.3 + 0.4) + 0.08 * sin(_t * 6.1)
	_glow.modulate.a = 0.22 + 0.04 * sin(_t * 0.9) + 0.02 * sin(_t * 5.3)
	_update_embers(delta)
	_update_audio(delta)
	if _title != null:
		_title.queue_redraw()


# ------------------------------------------------------------------ embers

func _new_ember(anywhere := false) -> Dictionary:
	var y := randf_range(15.0, 23.0) * TILE
	var x := CRACK_TOP.x + randf_range(-14.0, 14.0)
	if anywhere:
		y = randf_range(4.0, 23.0) * TILE
	return {"p": Vector2(x, y), "v": randf_range(9.0, 22.0), "ph": randf() * TAU,
			"sway": randf_range(3.0, 9.0), "life": 0.0, "max": randf_range(6.0, 12.0),
			"size": 1.0 if randf() < 0.75 else 2.0, "hot": randf_range(0.6, 1.0)}


func _update_embers(delta: float) -> void:
	for i in _ember_list.size():
		var e: Dictionary = _ember_list[i]
		e.life += delta
		e.p.y -= e.v * delta
		e.p.x += sin(_t * 0.9 + e.ph) * e.sway * delta + 1.5 * delta
		if e.life > e.max or e.p.y < 2.0 * TILE:
			_ember_list[i] = _new_ember()
	_embers.queue_redraw()


func _draw_embers() -> void:
	for e: Dictionary in _ember_list:
		var k: float = clampf(float(e.life) / 0.8, 0.0, 1.0) * clampf((float(e.max) - float(e.life)) / 2.5, 0.0, 1.0)
		# They cool as they rise.
		var up: float = clampf((CRACK_TOP.y - float(e.p.y)) / 180.0, 0.0, 1.0)
		var flick := 0.75 + 0.25 * sin(_t * 9.0 + float(e.ph) * 3.0)
		var c := Color(1.0, lerpf(0.62, 0.30, up), lerpf(0.25, 0.10, up), k * flick * float(e.hot) * lerpf(1.0, 0.35, up))
		var s: float = e.size
		_embers.draw_rect(Rect2(Vector2(e.p).round(), Vector2(s, s)), c)


# ------------------------------------------------------------------ his torch

## After the ending: the torch he dropped, on the step, still on. The beam goes
## down into the crack (the rock's shadows keep it in there); the same cold
## white as the ending's.
func _build_left_torch() -> void:
	var body := Node2D.new()
	body.name = "LeftTorch"
	body.z_index = 2
	body.position = LEFT_TORCH_AT
	body.draw.connect(_draw_left_torch.bind(body))
	add_child(body)
	_left_torch = PointLight2D.new()
	_left_torch.name = "LeftTorchBeam"
	_left_torch.texture = load("res://art/ending/beam.png")
	_left_torch.texture_scale = 0.32
	_left_torch.offset = Vector2(256 * 0.32, 0)            # the cone's tip at the lens
	_left_torch.color = Color(0.86, 0.93, 1.0)
	_left_torch.energy = 2.1
	_left_torch.position = LEFT_TORCH_AT + Vector2(6, 1)
	_left_torch.rotation = LEFT_TORCH_AIM
	_left_torch.shadow_enabled = true
	_left_torch.shadow_item_cull_mask = GameState.LIGHT_ENV
	add_child(_left_torch)
	_left_glow = Sprite2D.new()
	_left_glow.texture = LightTextures.radial(32)
	_left_glow.position = _left_torch.position
	_left_glow.scale = Vector2.ONE * 0.4
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_left_glow.material = gm
	_left_glow.modulate = Color(0.86, 0.93, 1.0, 0.75)
	_left_glow.z_index = 3
	add_child(_left_glow)


## Seven pixels of torch on its side, tipped toward the crack: the body, the
## grip ridges, the bright lens.
func _draw_left_torch(n: Node2D) -> void:
	var body := Color8(66, 70, 78)
	var dark := Color8(36, 38, 44)
	var lit := Color8(110, 114, 124)
	n.draw_rect(Rect2(-1, -2, 3, 2), body)
	n.draw_rect(Rect2(2, -1, 3, 2), body)
	n.draw_rect(Rect2(-1, -2, 3, 1), lit)
	n.draw_rect(Rect2(0, -1, 1, 1), dark)
	n.draw_rect(Rect2(3, 0, 1, 1), dark)
	n.draw_rect(Rect2(5, 0, 1, 2), Color8(172, 178, 188))
	n.draw_rect(Rect2(6, 1, 1, 1), Color8(236, 240, 248))


# ------------------------------------------------------------------ the worker

## Small, from behind, at the lip: dark work jacket, hands empty (you've got
## the torch), looking down into it.
func _draw_worker(w: Node2D) -> void:
	var jacket := Color8(40, 54, 58)
	var jacket_dark := Color8(28, 38, 42)
	var trousers := Color8(30, 30, 34)
	var hair := Color8(34, 26, 22)
	var skin := Color8(120, 96, 82)
	var sway := 0.5 * sin(_t * 0.7)
	# legs
	w.draw_rect(Rect2(-4, -12, 3, 12), trousers)
	w.draw_rect(Rect2(1, -12, 3, 12), trousers)
	# jacket (wider at the shoulders), the arms hanging
	w.draw_rect(Rect2(-5, -24, 10, 13), jacket)
	w.draw_rect(Rect2(-5, -24, 10, 1), jacket_dark)
	w.draw_rect(Rect2(-7, -23, 2, 10), jacket_dark)
	w.draw_rect(Rect2(5, -23, 2, 10), jacket_dark)
	w.draw_rect(Rect2(-7, -13, 2, 2), skin)
	w.draw_rect(Rect2(5, -13, 2, 2), skin)
	# a seam down the back
	w.draw_rect(Rect2(0, -22, 1, 10), jacket_dark)
	# neck and head, tipped forward a little, looking down
	w.draw_rect(Rect2(-1, -26, 2, 2), skin)
	w.draw_rect(Rect2(-3 + sway, -31, 6, 6), hair)
	w.draw_rect(Rect2(-3 + sway, -26, 1, 1), skin)
	w.draw_rect(Rect2(2 + sway, -26, 1, 1), skin)


# ------------------------------------------------------------------ sound

func _build_audio() -> void:
	AudioDirector.set_reverb(0.9, 0.35)
	_hum = AudioStreamPlayer.new()
	_hum.stream = AudioDirector.get_stream("hum")
	_hum.bus = AudioDirector.AMBIENCE_BUS
	_hum.volume_db = -60.0
	add_child(_hum)
	_hum.play()
	create_tween().tween_property(_hum, "volume_db", -19.0, 3.0)


func _update_audio(delta: float) -> void:
	_next_drip -= delta
	if _next_drip <= 0.0:
		_next_drip = randf_range(2.5, 7.0)
		# Far off: somewhere down there, or off to the sides.
		var at := Vector2(randf_range(-200.0, 840.0), randf_range(260.0, 480.0))
		AudioDirector.play_at("drip", at, randf_range(-20.0, -12.0), 0.15, 1400.0)
	if idle >= IDLE_TAPS and not Settings.title_taps_done:
		Settings.title_taps_done = true
		taps_played = true
		_taps()


## Three slow taps from somewhere below. Once per launch.
func _taps() -> void:
	var x := CRACK_TOP.x + randf_range(-60.0, 60.0)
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
	_title = Control.new()
	_title.position = Vector2(24, 318)
	_title.size = Vector2(300, 24)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.draw.connect(_draw_title)
	_ui.add_child(_title)
	menu = MenuList.new()
	menu.position = Vector2(26, 214)
	menu.font_size = GameFonts.DISPLAY_SIZE
	menu.spacing = 14.0
	_ui.add_child(menu)
	_refresh_menu()
	menu.activated.connect(_on_menu)
	var ver := Label.new()
	ver.text = "v" + str(ProjectSettings.get_setting("application/config/version", "0"))
	ver.position = Vector2(640 - 34, 360 - 18)
	ver.add_theme_font_size_override("font_size", GameFonts.DISPLAY_SIZE)
	ver.add_theme_color_override("font_color", Color(0.45, 0.44, 0.42, 0.8))
	_ui.add_child(ver)
	# The yes / no question (new shift over a save).
	_confirm_label = Label.new()
	_confirm_label.text = SAVE_CONFIRM
	_confirm_label.position = Vector2(26, 196)
	_confirm_label.add_theme_font_size_override("font_size", GameFonts.DISPLAY_SIZE)
	_confirm_label.add_theme_color_override("font_color", COL_TITLE)
	_confirm_label.visible = false
	_ui.add_child(_confirm_label)
	_confirm = MenuList.new()
	_confirm.position = Vector2(26, 216)
	_confirm.font_size = GameFonts.DISPLAY_SIZE
	_confirm.spacing = 14.0
	_confirm.set_items([{"id": "yes", "text": "yes"}, {"id": "no", "text": "no"}])
	_confirm.selected = 1
	_confirm.visible = false
	_confirm.activated.connect(_on_confirm)
	_ui.add_child(_confirm)
	settings_menu = SettingsMenu.new()
	settings_menu.visible = false
	settings_menu.closed.connect(_back_to_menu)
	_ui.add_child(settings_menu)
	_controls = Label.new()
	_controls.position = Vector2(26, 40)
	_controls.add_theme_font_size_override("font_size", GameFonts.DISPLAY_SIZE)
	_controls.add_theme_constant_override("line_spacing", 2)
	_controls.add_theme_color_override("font_color", Color(0.78, 0.76, 0.72))
	_controls.visible = false
	_ui.add_child(_controls)


func _refresh_menu() -> void:
	menu.set_items([
		{"id": "continue", "text": "continue", "enabled": SaveStates.has_save()},
		{"id": "new", "text": "new shift"},
		{"id": "settings", "text": "settings"},
		{"id": "controls", "text": "controls"},
		{"id": "credits", "text": "credits"},
		{"id": "quit", "text": "quit"},
	])


func _draw_title() -> void:
	var font := GameFonts.display()           # Pixelify Sans: the cover's font
	var text := "it's warm down here"
	var fs := GameFonts.DISPLAY_BIG
	_title.draw_string(font, Vector2(0, 18), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, COL_TITLE)
	# The block cursor, blinking.
	if fmod(_t, 1.06) < 0.53:
		var w := roundf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		_title.draw_rect(Rect2(w + 4.0, 4.0, 8.0, 14.0), COL_TITLE)


func _show_menu(on: bool) -> void:
	menu.visible = on
	menu.active = on
	_title.visible = on or _confirm.visible       # (the settings' hints sit down there)


func _on_menu(id: String) -> void:
	if _busy:
		return
	match id:
		"continue":
			_busy = true
			await _fade_out()
			SaveStates.continue_game()
		"new":
			if SaveStates.has_save():
				_show_menu(false)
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
			_controls.text = "controls\n\n" + "\n".join(Controls.lines()) + "\n\n[%s] back" % Controls.keys_text(["pause"])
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
	if id == "yes":
		_new_shift()
	else:
		_back_to_menu()
		menu.select_id("new")


func _new_shift() -> void:
	_busy = true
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
	await tw.finished


func _unhandled_input(event: InputEvent) -> void:
	var back := event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")
	if not back:
		return
	if _controls.visible:
		_back_to_menu()
		menu.select_id("controls")
	elif _confirm.visible:
		_on_confirm("no")
	else:
		return
	get_viewport().set_input_as_handled()
