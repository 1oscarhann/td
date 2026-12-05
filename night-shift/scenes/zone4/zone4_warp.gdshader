shader_type canvas_item;
// Zone 4: the whole room breathes, and flinches from the light.
// A screen-space warp over the level (under the post effects and the UI):
//  - breathing: everything swells out from the middle of the screen and sinks
//    back, on the breath (0..1), with a slow uneven ripple through the tissue
//  - recoil: around where the torch beam hits, the surface is pushed away from
//    the light (it flinches), easing back slowly when the light leaves

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float breath = 0.5;
uniform float breath_amp = 1.8;     // px at the screen's edge
uniform vec2 hit = vec2(-1.0);     // screen uv of the beam's hit
uniform float recoil = 0.0;        // 0..1
uniform float recoil_px = 5.0;
uniform vec2 res = vec2(640.0, 360.0);
uniform float close = 0.0;         // 0..1: the Warm Room closing in (the edges bulge inwards)

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - vec2(0.5, 0.55);
	float b = breath * 2.0 - 1.0;
	// Swell: sample closer to the middle when it breathes in.
	vec2 off = -d * b * breath_amp * 2.0 / res;
	off += vec2(sin(uv.y * 23.0 + TIME * 0.9), cos(uv.x * 17.0 + TIME * 0.7)) * 0.45 / res * (0.6 + 0.4 * breath);
	// Closing in: sample nearer the middle the further out you are, so the
	// walls at the edges swell in towards him.
	off -= d * close * 0.32 * length(d * vec2(res.x / res.y, 1.0));
	if (recoil > 0.001 && hit.x >= 0.0) {
		vec2 a = vec2(res.x / res.y, 1.0);
		vec2 dh = (uv - hit) * a;
		float r = length(dh);
		float k = recoil * exp(-r * r / 0.010);
		// Sample from nearer the hit: what's around it looks pushed away.
		off -= normalize(dh + vec2(1e-5)) / a * k * recoil_px / res.y;
	}
	COLOR = vec4(texture(screen_tex, uv + off).rgb, 1.0);
}
