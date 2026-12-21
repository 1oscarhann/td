class_name PsxUi
extends RefCounted
## The menus' look: FREE PSX UI by rohhsa, skin 01 (dark rust), with our words.
## The pack's art is a smeared, grainy dark-rust screen with condensed white
## lettering: ">> new game", a soft pink-grey glow on the selected item, dark
## embossed capitals for headings, "[ ON / OFF ]" choices and tick-bar sliders.
## Its words are baked into its pictures, so tools/import_psxui.py wipes them
## off and the game draws its own here, in the game's own pixel font (Pixelify
## Sans, GameFonts.DISPLAY), so the menus match every other screen.
##
## Used by the title, the pause menu, the settings, the controls, the credits
## and the yes / no question (MenuList draws the items).

const BG := "res://art/ui/psx/bg.png"
const PANEL := "res://art/ui/psx/panel.png"

## The sizes (px at 640x360). Pixelify is only even at multiples of 11 (one,
## two or four game pixels per font pixel: see GameFonts), so these are the
## only ones used: items, a heading, small notes.
const SIZE_TITLE_MENU := 22
const SIZE_MENU := 22
const SIZE_ROW := 22
const SIZE_HEAD := 44
const SIZE_NOTE := 11
const SIZES := [SIZE_NOTE, SIZE_ROW, SIZE_MENU, SIZE_TITLE_MENU, SIZE_HEAD]
## The controls list is long lines of small print: the game's terminal font
## (VT323, GameFonts.TEXT) at its clean size, like the checklist.
const SIZE_LIST := GameFonts.TEXT_SIZE

const COL_TEXT := Color(0.80, 0.77, 0.78)        # an item
const COL_SEL := Color(1.0, 0.98, 0.98)          # the selected item
const COL_GLOW := Color(0.80, 0.56, 0.64)        # its halo (pink-grey, as the pack's)
const COL_OFF := Color(0.36, 0.31, 0.33)         # greyed out
const COL_DIM := Color(0.58, 0.53, 0.55)         # notes, hints, the other choice
const COL_HEAD := Color(0.27, 0.20, 0.22)        # a heading on the bright smear: dark
const COL_HEAD_RIM := Color(0.96, 0.92, 0.93, 0.55)  # ...with a light rim under it
const HEAD_LIGHT := Color(0.86, 0.83, 0.84)        # PAUSE, over the dimmed game
const HEAD_LIGHT_RIM := Color(0.0, 0.0, 0.0, 0.7)

## The menu font (one weight: a pixel font has no bold).
static func font() -> Font:
	return GameFonts.display()


## The controls list's font (style_list()).
static func list_font() -> Font:
	return GameFonts.text()


## Every size uses the same font (kept so callers can ask by size).
static func font_for(_size: int) -> Font:
	return font()


## A Label in the menu font.
static func style(l: Control, size := SIZE_ROW, col := COL_TEXT) -> void:
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)


## A Label as the controls list: the terminal font, its own line height.
static func style_list(l: Control, col := COL_TEXT) -> void:
	l.add_theme_font_override("font", list_font())
	l.add_theme_font_size_override("font_size", SIZE_LIST)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", 0)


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
## them (half a font pixel down and right: a whole one reads as a double image)
## so they read on the bright smear (top left of every screen). PAUSE uses it
## light on dark (HEAD_LIGHT / HEAD_LIGHT_RIM).
static func draw_heading(ci: CanvasItem, pos: Vector2, text: String, size := SIZE_HEAD,
		col := COL_HEAD, rim := COL_HEAD_RIM) -> void:
	var f := font()
	var px := float(maxi(1, size / 22))
	ci.draw_string(f, pos + Vector2(px, px), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, rim)
	ci.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## The selected item's halo, then the item (the pack's selection layer). The
## pack's is soft; in a pixel font it's stepped: three hard rings, each one font
## pixel wider and fainter.
static func draw_glow_string(ci: CanvasItem, f: Font, pos: Vector2, text: String, size: int,
		col: Color, glow: float) -> void:
	if glow > 0.01:
		var g := COL_GLOW
		var px := maxi(1, size / 11)
		for ring in [[3, 0.14], [2, 0.26], [1, 0.42]]:
			ci.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(ring[0]) * px * 2,
					Color(g.r, g.g, g.b, float(ring[1]) * glow))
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
