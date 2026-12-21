extends CanvasLayer
## THE TAPE's player: what you see when you press play on the camcorder.
##
## The footage (TapeWorld, a small 3D scene) renders at 320x180 into its own
## SubViewport (its own 3D world: nothing in the game sees it, it sees nothing
## of the game) and is shown full screen through a worn VHS tape (vhs.gdshader).
##  - Top left, the VCR's own on-screen display: PLAY and a triangle, crisp.
##  - Bottom right, burnt into the footage: TONIGHT's date (the real system
##    clock) and a time a few minutes AFTER now. One take. Never explained.
##  - Esc or E stops it any time (E only once you've let go of the E that
##    started it). You miss the end.
##  - The sound (TapeSound): everything the camcorder's mic heard, on the
##    footage's clock. None in manual mode (tests, screenshots).
## The whole thing (the 3D world, its textures, the viewport) is built at
## start() and freed with this node when it closes: no cost to the game.

signal closed(seconds: float, completed: bool)

const SRC := Vector2i(320, 180)
const WORLD_PATH := "res://scenes/tape/tape_world.gd"
const VHS_PATH := "res://scenes/tape/vhs.gdshader"
const MONTHS := ["JAN.", "FEB.", "MAR.", "APR.", "MAY", "JUNE", "JULY", "AUG.", "SEP.", "OCT.", "NOV.", "DEC."]
## The take starts this long AFTER now (s), by the stamp: 4:07 from now.
const AHEAD := 247

var context: Dictionary = {}
var t := 0.0
var world = null
var playing := false
## Tests and the screenshot tool drive the time by hand (seek()).
var manual := false

var _vp: SubViewport
var _screen: TextureRect
var _mat: ShaderMaterial
var _stamp: Label
var _osd: Control
var sound: TapeSound
var _closing := false
var _armed := false
var _now_local := 0


func start() -> void:
	layer = 45
	var now := float(context.get("now", Time.get_unix_time_from_system()))
	_now_local = int(now) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	# The footage: its own little world.
	_vp = SubViewport.new()
	_vp.size = SRC
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_vp.use_debanding = false
	_vp.positional_shadow_atlas_size = 0
	_vp.audio_listener_enable_3d = false
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	world = (load(WORLD_PATH) as GDScript).new()
	world.name = "TapeWorld"
	_vp.add_child(world)
	world.build(context)
	world.cam.current = true
	# The camcorder's own timestamp, burnt into the picture (it gets the tape).
	_stamp = Label.new()
	GameFonts.use_text(_stamp, GameFonts.TEXT_SIZE)
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stamp.add_theme_color_override("font_color", Color(0.96, 0.95, 0.88))
	_stamp.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_stamp.add_theme_constant_override("shadow_offset_x", 1)
	_stamp.add_theme_constant_override("shadow_offset_y", 1)
	_stamp.add_theme_constant_override("line_spacing", -4)
	_stamp.size = Vector2(150, 40)
	_stamp.position = Vector2(SRC.x - 150 - 12, SRC.y - 40 - 10)
	_vp.add_child(_stamp)
	# Full screen, through the tape.
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	_screen = TextureRect.new()
	_screen.texture = _vp.get_texture()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.stretch_mode = TextureRect.STRETCH_SCALE
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load(VHS_PATH)
	_mat.set_shader_parameter("src", Vector2(SRC))
	_mat.set_shader_parameter("tape_tex", _vp.get_texture())
	_screen.material = _mat
	add_child(_screen)
	_build_osd()
	# Sound: the world goes quiet, the tape takes over.
	AudioDirector.set_world_silent(true)
	sound = TapeSound.new()
	sound.name = "TapeSound"
	add_child(sound)
	sound.build(world)
	if not manual:
		sound.start()
	playing = true
	_tick()


## The VCR's on-screen display: PLAY and a triangle (VT323 has no ▶, so the
## triangle is drawn). Crisp, on top of the tape: it's the deck's, not the tape's.
func _build_osd() -> void:
	_osd = Control.new()
	_osd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_osd.position = Vector2(22, 14)
	add_child(_osd)
	var l := Label.new()
	l.text = "PLAY"
	GameFonts.use_text(l, GameFonts.TEXT_LARGE)
	l.add_theme_color_override("font_color", Color(0.92, 0.96, 0.92))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	_osd.add_child(l)
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array([Vector2(47, 8), Vector2(47, 22), Vector2(58, 15)])
	shadow.color = Color(0, 0, 0, 0.7)
	_osd.add_child(shadow)
	var tri := Polygon2D.new()
	tri.polygon = PackedVector2Array([Vector2(46, 7), Vector2(46, 21), Vector2(57, 14)])
	tri.color = Color(0.92, 0.96, 0.92)
	_osd.add_child(tri)


func _process(delta: float) -> void:
	if not playing or _closing:
		return
	if not Input.is_action_pressed("interact"):
		_armed = true
	if manual:
		return
	t += delta
	_tick()
	sound.update(t)
	if t >= world.length:
		stop(true)


## Jump to `at` (tests, screenshots): the picture, no sound.
func seek(at: float) -> void:
	t = clampf(at, 0.0, world.length)
	_tick()


func _tick() -> void:
	world.apply(t)
	_mat.set_shader_parameter("t", t + 3.7)
	_mat.set_shader_parameter("focus", world.focus(t))
	_mat.set_shader_parameter("glitch", world.glitch(t))
	_mat.set_shader_parameter("blue", world.blue(t))
	_mat.set_shader_parameter("tracking", world.tracking(t))
	_mat.set_shader_parameter("dropout", world.dropout(t))
	_mat.set_shader_parameter("gain", world.gain(t))
	_stamp.visible = world.blue(t) < 0.5
	_stamp.text = stamp_text(t)


## The timestamp at tape time `at`: "DEC. 5 2026" over "11:42:07 PM". A few
## minutes from now.
func stamp_text(at: float) -> String:
	var secs := _now_local + AHEAD + int(at)
	var d := Time.get_datetime_dict_from_unix_time(secs)
	var h := int(d.hour)
	var ap := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%s %d %d\n%d:%02d:%02d %s" % [MONTHS[int(d.month) - 1], int(d.day), int(d.year), h12, int(d.minute), int(d.second), ap]


func _input(event: InputEvent) -> void:
	if not playing or _closing:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") \
			or (event.is_action_pressed("interact") and _armed and t > 0.4):
		get_viewport().set_input_as_handled()
		stop(false)


## Close the tape (the end, Esc/E, or a restart). Frees everything.
func stop(completed: bool) -> void:
	if _closing:
		return
	_closing = true
	playing = false
	if sound != null:
		sound.stop_all()
	AudioDirector.set_world_silent(false)
	closed.emit(t, completed)
	queue_free()


func is_open() -> bool:
	return playing and not _closing


func debug_line() -> String:
	if world == null:
		return "(not started)"
	return "%.1f/%.1f s  %s  focus %.2f  tracking %.2f  gain %.2f  torch %.2f%s%s  |  %s" % [t, world.length,
			world.beat(t), world.focus(t), world.tracking(t), world.gain(t), world.torch_power(t),
			"  GLITCH" if world.glitch(t) > 0.5 else "", "  BLUE" if world.blue(t) > 0.5 else "",
			world.thing.debug(t)] + ("\n    " + sound.debug(t) if sound != null else "")
