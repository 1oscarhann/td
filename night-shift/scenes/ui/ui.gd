extends CanvasLayer
## Screen-space UI. No HUD on purpose: no health, no battery, no minimap.
## Just the bottom text, a fade layer, a title card, and two debug overlays:
## F3 (the Thing and the other creatures) and F4 (pacing).

@onready var fade_rect: ColorRect = $Fade
@onready var card: Label = $Card
@onready var debug_label: Label = $Debug
const HIDE_VIEW := preload("res://scenes/ui/hide_view.gd")

var _debug_rich: RichTextLabel
var _pacing_rich: RichTextLabel


var _hide_view: Control


func _ready() -> void:
	_hide_view = HIDE_VIEW.new()
	_hide_view.visible = false
	add_child(_hide_view)
	move_child(_hide_view, 0)          # under the fade: death still goes black over it
	_debug_rich = _make_overlay(Vector2(4, 4), 372.0)
	_pacing_rich = _make_overlay(Vector2(640 - 4 - 188, 4), 188.0)
	_make_build_tag()


## Testing only: the build number in the bottom-right corner, over everything
## (even the black of a death), so a screenshot always says which build it is.
## "Build 0.N" for a round; a bug-fix build of it adds a letter: 0.Na, 0.Nb...
## Set in project.godot (application/config/version).
func _make_build_tag() -> void:
	var l := Label.new()
	l.name = "BuildTag"
	l.text = build_name()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.position = Vector2(640 - 4 - 120, 360 - 14)
	l.size = Vector2(120, 12)
	l.add_theme_font_size_override("font_size", GameFonts.DISPLAY_SIZE)
	l.add_theme_color_override("font_color", Color(0.86, 0.86, 0.8, 0.5))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	add_child(l)                       # last child: drawn over the fade too


static func build_name() -> String:
	return "Build %s" % str(ProjectSettings.get_setting("application/config/version", "0"))


func _make_overlay(pos: Vector2, width: float) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = pos
	r.custom_minimum_size = Vector2(width, 0)
	r.size = Vector2(width, 10)
	r.add_theme_font_size_override("normal_font_size", GameFonts.DISPLAY_SIZE)
	r.add_theme_font_size_override("bold_font_size", GameFonts.DISPLAY_SIZE)
	r.add_theme_color_override("default_color", Color(0.86, 0.9, 0.86))
	r.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	r.add_theme_constant_override("shadow_offset_x", 1)
	r.add_theme_constant_override("shadow_offset_y", 1)
	r.add_theme_constant_override("line_separation", -1)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.6)
	bg.content_margin_left = 3.0
	bg.content_margin_right = 3.0
	bg.content_margin_top = 2.0
	bg.content_margin_bottom = 2.0
	r.add_theme_stylebox_override("normal", bg)
	r.visible = false
	add_child(r)
	return r


func fade_to(alpha: float, time: float) -> Tween:
	var tw := create_tween()
	tw.tween_method(_set_fade, fade_rect.color.a, alpha, time)
	return tw


## While a death (or a restart) holds the screen black, other fades (a door
## half way through its fade-in) can't lift it. Their tweens still run and
## finish, so nothing waiting on them hangs.
var _black_hold := false


func _set_fade(a: float) -> void:
	if not _black_hold:
		fade_rect.color.a = a


## Caught: cut straight to black. No gore, no animation.
func cut_to_black() -> void:
	_black_hold = true
	fade_rect.color.a = 1.0


## The death (or restart) is over: fades work again.
func release_black() -> void:
	_black_hold = false


func show_card(text: String) -> void:
	card.text = text
	card.modulate.a = 0.0
	card.visible = true
	create_tween().tween_property(card, "modulate:a", 0.8, 2.0)


## Inside a hiding spot: what you see from in there ("" = out).
func set_hide_view(kind: String) -> void:
	_hide_view.set_kind(kind)


## F3. `text` is BBCode.
func set_debug(shown: bool, text := "") -> void:
	debug_label.visible = false
	_debug_rich.visible = shown
	if shown:
		_debug_rich.text = text


## F4. `text` is BBCode.
func set_pacing_debug(shown: bool, text := "") -> void:
	_pacing_rich.visible = shown
	if shown:
		_pacing_rich.text = text
