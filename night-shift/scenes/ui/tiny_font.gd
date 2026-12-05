class_name TinyFont
## A hand-drawn 3x5 pixel font for the words painted on things in the world
## (the EXIT sign, the fuse box signs, the gauge, the W over the back door).
##
## Art pass 2: no TTF reads at 5-8 px; anything that small is either mush
## (anti-aliased) or broken letters (aliased off-grid). So the tiny words are
## drawn pixel by pixel from this table, the way a sign painter in a 640x360
## game would do it. Capitals only (lowercase is drawn as capitals).

const H := 5
const GAP := 1.0

## Each glyph: 5 rows, '#' = a pixel. Widths vary (M and W are 5 wide).
const GLYPHS := {
	"A": [".#.", "#.#", "###", "#.#", "#.#"],
	"B": ["##.", "#.#", "##.", "#.#", "##."],
	"C": [".##", "#..", "#..", "#..", ".##"],
	"D": ["##.", "#.#", "#.#", "#.#", "##."],
	"E": ["###", "#..", "##.", "#..", "###"],
	"F": ["###", "#..", "##.", "#..", "#.."],
	"G": [".##", "#..", "#.#", "#.#", ".##"],
	"H": ["#.#", "#.#", "###", "#.#", "#.#"],
	"I": ["###", ".#.", ".#.", ".#.", "###"],
	"J": ["..#", "..#", "..#", "#.#", ".#."],
	"K": ["#.#", "#.#", "##.", "#.#", "#.#"],
	"L": ["#..", "#..", "#..", "#..", "###"],
	"M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"],
	"N": ["#..#", "##.#", "#.##", "#..#", "#..#"],
	"O": [".#.", "#.#", "#.#", "#.#", ".#."],
	"P": ["##.", "#.#", "##.", "#..", "#.."],
	"Q": [".#.", "#.#", "#.#", "##.", ".##"],
	"R": ["##.", "#.#", "##.", "#.#", "#.#"],
	"S": [".##", "#..", ".#.", "..#", "##."],
	"T": ["###", ".#.", ".#.", ".#.", ".#."],
	"U": ["#.#", "#.#", "#.#", "#.#", "###"],
	"V": ["#.#", "#.#", "#.#", "#.#", ".#."],
	"W": ["#...#", "#...#", "#.#.#", "##.##", "#...#"],
	"X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
	"Y": ["#.#", "#.#", ".#.", ".#.", ".#."],
	"Z": ["###", "..#", ".#.", "#..", "###"],
	"0": ["###", "#.#", "#.#", "#.#", "###"],
	"1": [".#.", "##.", ".#.", ".#.", "###"],
	"2": ["##.", "..#", ".#.", "#..", "###"],
	"3": ["##.", "..#", ".#.", "..#", "##."],
	"4": ["#.#", "#.#", "###", "..#", "..#"],
	"5": ["###", "#..", "##.", "..#", "##."],
	"6": [".##", "#..", "###", "#.#", "###"],
	"7": ["###", "..#", ".#.", ".#.", ".#."],
	"8": ["###", "#.#", "###", "#.#", "###"],
	"9": ["###", "#.#", "###", "..#", "##."],
	"°": [".#.", "#.#", ".#.", "...", "..."],
	">": ["#..", ".#.", "..#", ".#.", "#.."],
	"<": ["..#", ".#.", "#..", ".#.", "..#"],
	"-": ["...", "...", "###", "...", "..."],
	".": [".", ".", ".", ".", "#"],
	",": [".", ".", ".", "#", "#"],
	"!": ["#", "#", "#", ".", "#"],
	"?": ["##.", "..#", ".#.", "...", ".#."],
	":": [".", "#", ".", "#", "."],
	"'": ["#", "#", ".", ".", "."],
	"/": ["..#", "..#", ".#.", "#..", "#.."],
	" ": ["..", "..", "..", "..", ".."],
}


static func _glyph(ch: String) -> Array:
	var g = GLYPHS.get(ch.to_upper())
	return g if g != null else GLYPHS["?"]


## The width in pixels of `text` at `scale`.
static func width(text: String, scale := 1) -> float:
	var w := 0.0
	for i in text.length():
		w += (float(String(_glyph(text[i])[0]).length()) + (GAP if i < text.length() - 1 else 0.0)) * scale
	return w


## Draws `text` with its top-left at `pos` (snapped to whole pixels).
static func draw(ci: CanvasItem, pos: Vector2, text: String, color: Color, scale := 1) -> void:
	var x := roundf(pos.x)
	var y := roundf(pos.y)
	for i in text.length():
		var g := _glyph(text[i])
		var gw := String(g[0]).length()
		for r in H:
			var row := String(g[r])
			var c := 0
			while c < gw:
				if row[c] != "#":
					c += 1
					continue
				var run := 1                      # one rect per run of pixels
				while c + run < gw and row[c + run] == "#":
					run += 1
				ci.draw_rect(Rect2(x + c * scale, y + r * scale, run * scale, scale), color)
				c += run
		x += (gw + GAP) * scale


## Draws `text` centred on x = `cx` (top at `top`).
static func draw_centered(ci: CanvasItem, cx: float, top: float, text: String, color: Color, scale := 1) -> void:
	draw(ci, Vector2(cx - floorf(width(text, scale) * 0.5), top), text, color, scale)
