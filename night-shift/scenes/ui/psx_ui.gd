class_name PsxUi
extends RefCounted
## The menus' look: FREE PSX UI by rohhsa, skin 01 (dark rust), with our words.
## The pack's art is a smeared, grainy dark-rust screen with condensed white
## lettering: ">> new game", a soft pink-grey glow on the selected item, dark
## embossed capitals for headings, "[ ON / OFF ]" choices and tick-bar sliders.
## Its words are baked into its pictures, so tools/import_psxui.py wipes them
## off and the game draws its own here, in Source Sans 3 (OFL: the closest free
## match to the pack's lettering), tracked tight like the pack's.
##
## Used by the title, the pause menu, the settings, the controls, the credits
## and the yes / no question (MenuList draws the items).

const BG := "res://art/ui/psx/bg.png"
const PANEL := "res://art/ui/psx/panel.png"
const PAUSE := "res://art/ui/psx/pause.png"
const FONT_PATH := "res://fonts/SourceSans3-Regular.ttf"
const FONT_BOLD_PATH := "res://fonts/SourceSans3-Semibold.ttf"

## The sizes (px at 640x360). Antialiased, so any size is clean, but these are
## the only ones used: the menus' item sizes, a heading, small notes.
const SIZE_TITLE_MENU := 30
const SIZE_MENU := 24
const SIZE_ROW := 19
const SIZE_HEAD := 40
const SIZE_NOTE := 15
const SIZE_LIST := 16          # the controls list
const SIZES := [SIZE_NOTE, SIZE_LIST, SIZE_ROW, SIZE_MENU, SIZE_TITLE_MENU, SIZE_HEAD]

## The pack's lettering is tracked tight: -1 px a letter at the big sizes
## (TIGHT_FROM and up). Below that, -1 px eats the spaces ("atahidingspot"),
## so small text keeps the font's own spacing.
const TRACKING := -1
const TIGHT_FROM := 22

const COL_TEXT := Color(0.80, 0.77, 0.78)        # an item
const COL_SEL := Color(1.0, 0.98, 0.98)          # the selected item
const COL_GLOW := Color(0.80, 0.56, 0.64)        # its halo (pink-grey, as the pack's)
const COL_OFF := Color(0.36, 0.31, 0.33)         # greyed out
const COL_DIM := Color(0.58, 0.53, 0.55)         # notes, hints, the other choice
const COL_HEAD := Color(0.27, 0.20, 0.22)        # a heading on the bright smear: dark
const COL_HEAD_RIM := Color(0.96, 0.92, 0.93, 0.55)  # ...with a light rim under it

static var _font: FontVariation
static var _bold: FontVariation


## The tight one (big sizes).
static func font() -> Font:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = load(FONT_PATH)
		_font.spacing_glyph = TRACKING
	return _font


## The right one for `size`: tight from TIGHT_FROM up, plain below.
static func font_for(size: int) -> Font:
	return font() if size >= TIGHT_FROM else load(FONT_PATH)


static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = load(FONT_BOLD_PATH)
		_bold.spacing_glyph = TRACKING
	return _bold


## A Label in the menu font.
static func style(l: Control, size := SIZE_ROW, col := COL_TEXT, heavy := false) -> void:
	l.add_theme_font_override("font", bold() if heavy else font_for(size))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)


## The smear, full screen, at the back of `parent`.
static func backdrop(parent: Node, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.name = "PsxBackdrop"
	r.texture = load(BG)
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate = tint
	parent.add_child(r)
	parent.move_child(r, 0)
	return r


## The pack's plain text block, stretched to `rect` (its rusty edges kept).
static func panel(parent: Node, rect: Rect2) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.name = "PsxPanel"
	p.texture = load(PANEL)
	p.patch_margin_left = 40
	p.patch_margin_right = 40
	p.patch_margin_top = 30
	p.patch_margin_bottom = 30
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


## A heading like the pack's "OPTIONS": capitals, dark, with a light rim under
## them so they read on the bright smear (top left of every screen).
static func draw_heading(ci: CanvasItem, pos: Vector2, text: String, size := SIZE_HEAD,
		col := COL_HEAD, rim := COL_HEAD_RIM) -> void:
	var f := bold()
	ci.draw_string(f, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, rim)
	ci.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## The selected item's soft halo, then the item (the pack's selection layer).
static func draw_glow_string(ci: CanvasItem, f: Font, pos: Vector2, text: String, size: int,
		col: Color, glow: float) -> void:
	if glow > 0.01:
		var g := COL_GLOW
		ci.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7,
				Color(g.r, g.g, g.b, 0.16 * glow))
		ci.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4,
				Color(g.r, g.g, g.b, 0.32 * glow))
		ci.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 2,
				Color(g.r, g.g, g.b, 0.45 * glow))
	ci.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## The pack's slider: a thin bar with end caps and ticks; the part up to the
## value is lit, with a small bright block on it.
static func draw_slider(ci: CanvasItem, pos: Vector2, w: float, v: float, lit: bool) -> void:
	var y := roundf(pos.y)
	var x0 := roundf(pos.x)
	var x1 := roundf(pos.x + w)
	var on := COL_SEL if lit else COL_TEXT
	var off := COL_OFF
	var xv := roundf(lerpf(x0, x1, clampf(v, 0.0, 1.0)))
	ci.draw_rect(Rect2(x0, y, xv - x0, 1), on)
	ci.draw_rect(Rect2(xv, y, x1 - xv, 1), off)
	for i in 11:
		var x := roundf(lerpf(x0, x1, i / 10.0))
		var h := 3.0 if i == 5 else 2.0
		ci.draw_rect(Rect2(x, y - h + 1, 1, h * 2 - 1), on if x <= xv else off)
	ci.draw_rect(Rect2(x0 - 1, y - 3, 2, 7), on)
	ci.draw_rect(Rect2(x1 - 1, y - 3, 2, 7), on if v >= 1.0 else off)
	ci.draw_rect(Rect2(xv - 1, y - 4, 3, 9), on)
