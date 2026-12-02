shader_type canvas_item;
// Zone 4's heat shimmer: bends what's already on screen, along the floors
// (rising off them), under the ceilings and up the walls. Strongest at the
// hot surface, fading away from it, soft at the strip's ends.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform bool from_top = false;   // a ceiling strip: strongest at the top
uniform bool side = false;       // a wall strip: strongest at the wall side
uniform float strength = 1.4;    // px
uniform vec2 res = vec2(640.0, 360.0);

void fragment() {
	float near = from_top ? 1.0 - UV.y : UV.y;
	float ends = smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x);
	if (side) {
		near = 1.0 - abs(UV.x - 0.5) * 2.0;
		ends = smoothstep(0.0, 0.1, UV.y) * smoothstep(1.0, 0.9, UV.y);
	}
	float k = near * near * ends;
	vec2 sp = SCREEN_UV * res;
	float wob = sin(sp.y * 0.55 + TIME * 4.3 + sp.x * 0.07) + 0.5 * sin(sp.y * 1.3 - TIME * 6.1);
	vec2 off = vec2(wob * strength * k, sin(sp.x * 0.21 + TIME * 3.0) * 0.4 * k) / res;
	COLOR = vec4(texture(screen_tex, SCREEN_UV + off).rgb, 1.0);
}
