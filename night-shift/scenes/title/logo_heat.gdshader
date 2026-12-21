shader_type canvas_item;
// The title logo's heat (art/ui/logo.png, tools/make_logo.py): rows of the
// warm part slide one game pixel sideways and back in bands that rise slowly
// (heat haze over something warm), and its embers breathe. Whole pixels only:
// the shift is always exactly one texel, never a smear.
// After the ending warm_from is 0: the whole name is warm.

uniform float warm_from = 0.40;   // UV.y where the warm line starts
uniform float speed = 1.3;
uniform float glow = 0.14;

void fragment() {
	float warm = step(warm_from, UV.y);
	float row = floor(UV.y / TEXTURE_PIXEL_SIZE.y);
	// two slow waves; only their peaks shift a row, so most rows sit still
	float wave = sin(row * 0.55 + TIME * speed) + 0.6 * sin(row * 0.21 - TIME * speed * 0.55);
	float off = (wave > 1.15 ? 1.0 : (wave < -1.15 ? -1.0 : 0.0)) * warm;
	vec4 c = texture(TEXTURE, UV + vec2(off * TEXTURE_PIXEL_SIZE.x, 0.0));
	float ember = clamp((c.r - c.g) * 3.0 - 0.3, 0.0, 1.0) * warm;
	c.rgb *= 1.0 + ember * glow * (0.5 + 0.5 * sin(TIME * 1.1));
	COLOR = c * COLOR;
}
