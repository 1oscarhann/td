extends CanvasLayer
## Screen-wide effects (autoload "ScreenFX"): greyscale colour drain, darken,
## vignette, white flash, and cinematic letterbox bars.
## Every effect is a plain property, so a cutscene's AnimationPlayer can
## keyframe it (through the Cutscene proxies) or code can tween it.
##
## Layer 85: above the HUD (10), below the fader (90) and captions (95), so
## captions keep their colour while the world drains to grey.

const SHADER := preload("res://shaders/screen_fx.gdshader")
const BAR_HEIGHT := 40.0  # letterbox bar height at letterbox = 1 (in 640x360 units)

var greyscale := 0.0:
	set(v):
		greyscale = clampf(v, 0.0, 1.0)
		_apply()
var darken := 0.0:
	set(v):
		darken = clampf(v, 0.0, 1.0)
		_apply()
var vignette := 0.0:
	set(v):
		vignette = clampf(v, 0.0, 1.0)
		_apply()
var flash_alpha := 0.0:
	set(v):
		flash_alpha = clampf(v, 0.0, 1.0)
		_apply()
var letterbox := 0.0:
	set(v):
		letterbox = clampf(v, 0.0, 1.0)
		_apply_bars()

var _rect: ColorRect
var _material: ShaderMaterial
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _tweens: Dictionary = {}  # property -> Tween


func _ready() -> void:
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_rect = _make_rect(Color.WHITE)
	_rect.material = _material
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top_bar = _make_rect(Color.BLACK)
	_top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bottom_bar = _make_rect(Color.BLACK)
	_bottom_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_apply()
	_apply_bars()


## Tweens any effect property: ScreenFX.tween_to("greyscale", 1.0, 2.0)
func tween_to(property: String, value: float, duration: float) -> Tween:
	if _tweens.has(property):
		(_tweens[property] as Tween).kill()
	var tween := create_tween()
	tween.tween_property(self, property, value, duration)
	_tweens[property] = tween
	return tween


## Quick full-screen flash that fades out (gunshots, impacts).
func flash(color := Color.WHITE, fade_time := 0.35) -> void:
	_material.set_shader_parameter("flash_color", Color(color, 1.0))
	flash_alpha = 1.0
	tween_to("flash_alpha", 0.0, fade_time)


func reset() -> void:
	for tween in _tweens.values():
		(tween as Tween).kill()
	_tweens.clear()
	greyscale = 0.0
	darken = 0.0
	vignette = 0.0
	flash_alpha = 0.0
	letterbox = 0.0


func _apply() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("greyscale", greyscale)
	_material.set_shader_parameter("darken", darken)
	_material.set_shader_parameter("vignette", vignette)
	var c: Color = _material.get_shader_parameter("flash_color") if _material.get_shader_parameter("flash_color") != null else Color.WHITE
	_material.set_shader_parameter("flash_color", Color(c, flash_alpha))
	# Skip the full-screen pass entirely when nothing is active.
	_rect.visible = greyscale > 0.0 or darken > 0.0 or vignette > 0.0 or flash_alpha > 0.0


func _apply_bars() -> void:
	if _top_bar == null:
		return
	var h := BAR_HEIGHT * letterbox
	_top_bar.offset_bottom = h
	_bottom_bar.offset_top = -h
	_top_bar.visible = letterbox > 0.0
	_bottom_bar.visible = letterbox > 0.0


func _make_rect(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect
