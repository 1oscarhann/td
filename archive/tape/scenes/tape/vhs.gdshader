shader_type canvas_item;
// THE TAPE: the footage (a 320x180 SubViewport) shown full screen through a
// worn VHS tape. In order: slight fisheye, tracking wobble (every line drifts,
// a band rolls up the frame, the head-switch noise at the bottom), chroma
// bleed (sharp brightness, smeared colour, in YIQ), washed-out colour, tape
// noise (dropouts, grain), scanlines. Uniforms the player drives:
//   focus   0 sharp .. 1 very soft (the auto-focus hunting)
//   glitch  0 .. 1  a cut between clips: the picture tears and rolls
//   blue    0 .. 1  the VCR's blue screen (the end)
//   tracking 0 .. 1 the tape breaking up (running, impacts): the lines
//                   drift harder, a second band rips through fast, blocks
//                   of lines tear sideways, the picture hops
//   dropout 0 .. 1  more of the white dropout streaks
//   gain    ~0.7 .. 1.6  the auto-exposure: brighter and noisier as it
//                   opens up in the dark, pumping

uniform float t = 0.0;
uniform float focus = 0.0;
uniform float glitch = 0.0;
uniform float blue = 0.0;
uniform float tracking = 0.0;
uniform float dropout = 0.0;
uniform float gain = 1.0;
uniform vec2 src = vec2(320.0, 180.0);
uniform float fisheye = 0.07;
// The footage (the SubViewport's texture), sampled here rather than through
// TEXTURE: a built-in can't be handed to a function.
uniform sampler2D tape_tex : filter_linear, repeat_disable;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(vec2(i, 0.0)), hash(vec2(i + 1.0, 0.0)), f * f * (3.0 - 2.0 * f));
}

vec3 rgb2yiq(vec3 c) {
	return vec3(dot(c, vec3(0.299, 0.587, 0.114)), dot(c, vec3(0.596, -0.274, -0.322)), dot(c, vec3(0.211, -0.523, 0.312)));
}

vec3 yiq2rgb(vec3 c) {
	return vec3(c.x + 0.956 * c.y + 0.621 * c.z, c.x - 0.272 * c.y - 0.647 * c.z, c.x - 1.106 * c.y + 1.703 * c.z);
}

// A soft sample: the focus blur (a small cross of taps, wider as focus goes up).
vec3 soft(vec2 uv, float amount) {
	vec3 c = texture(tape_tex, uv).rgb;
	if (amount <= 0.01) {
		return c;
	}
	vec2 px = amount * 2.2 / src;
	c += texture(tape_tex, uv + vec2(px.x, 0.0)).rgb + texture(tape_tex, uv - vec2(px.x, 0.0)).rgb;
	c += texture(tape_tex, uv + vec2(0.0, px.y)).rgb + texture(tape_tex, uv - vec2(0.0, px.y)).rgb;
	c += texture(tape_tex, uv + px * 0.7).rgb + texture(tape_tex, uv - px * 0.7).rgb;
	return c / 7.0;
}

void fragment() {
	vec2 uv = UV;
	// The lens: a slight barrel, the corners pushed out (they go dark below).
	vec2 cc = uv * 2.0 - 1.0;
	float r2 = dot(cc, cc);
	cc *= 1.0 - fisheye + fisheye * r2 * 0.55;
	uv = cc * 0.5 + 0.5;
	// The picture hops (the tracking slipping).
	float hop = step(0.82, noise1(t * 7.0 + 11.0)) * tracking;
	uv.y += hop * (hash(vec2(floor(t * 20.0), 3.0)) - 0.5) * 0.08;
	float line = floor(uv.y * src.y);
	// Tracking: every line drifts a little; a slow wave; a band rolling up.
	float wob = (noise1(line * 0.35 + t * 9.0) - 0.5) * 0.9 / src.x;
	wob += sin(uv.y * 5.0 + t * 1.3) * 0.6 / src.x;
	float band_y = 1.0 - fract(t * 0.045);
	float band = smoothstep(0.045, 0.0, abs(uv.y - band_y));
	band *= 0.25 + 0.75 * smoothstep(0.55, 0.8, noise1(t * 0.23 + 3.0));   // the tracking drifts in and out
	wob += band * (hash(vec2(line, floor(t * 24.0))) - 0.3) * 5.0 / src.x;
	wob *= 1.0 + tracking * 2.5;
	// Breaking up: a second band ripping up the frame, blocks of lines torn.
	float band2 = smoothstep(0.09, 0.0, abs(uv.y - fract(0.3 - t * 0.7))) * tracking;
	wob += band2 * (hash(vec2(line, floor(t * 30.0))) - 0.5) * 22.0 / src.x;
	float blk = floor(uv.y * 30.0);
	float torn = step(1.0 - 0.28 * tracking, hash(vec2(blk, floor(t * 15.0))));
	wob += torn * tracking * (hash(vec2(blk, floor(t * 15.0) + 7.0)) - 0.5) * 30.0 / src.x;
	// The head-switch noise along the bottom.
	float bottom = smoothstep(0.955, 0.985, uv.y);
	wob += bottom * (hash(vec2(line, floor(t * 30.0))) * 14.0 + 4.0) / src.x;
	// A cut: the picture tears sideways and rolls.
	if (glitch > 0.0) {
		float tear = step(0.55, hash(vec2(floor(uv.y * 22.0), floor(t * 40.0))));
		wob += glitch * (tear * (hash(vec2(line, t)) - 0.5) * 60.0 + sin(uv.y * 40.0 + t * 50.0) * 6.0) / src.x;
		uv.y = fract(uv.y + glitch * glitch * 0.35 * sin(t * 13.0));
	}
	uv.x += wob;
	// Chroma bleed: brightness from here, colour smeared from the left.
	vec3 sharp = soft(uv, focus);
	vec3 yiq = rgb2yiq(sharp);
	vec3 smear = vec3(0.0);
	for (int i = 1; i <= 4; i++) {
		smear += rgb2yiq(soft(uv - vec2(float(i) * 1.15 / src.x, 0.0), focus));
	}
	smear /= 4.0;
	yiq.yz = mix(yiq.yz, smear.yz, 0.8);
	yiq.y += 0.012;                                 // a little warm/magenta cast
	// Washed out: less colour, lifted blacks, softened whites.
	yiq.yz *= 0.62;
	// The auto-exposure: brightness up (or down), and the noise with it.
	yiq.x *= gain;
	yiq.yz *= mix(1.0, gain, 0.5);
	yiq.x = yiq.x * 0.86 + 0.045;
	vec3 col = yiq2rgb(yiq);
	// Tape noise: grain, the odd white dropout streak, snow in the band.
	float g = hash(vec2(FRAGCOORD.x * 0.5 + t * 61.0, FRAGCOORD.y * 0.5 - t * 37.0));
	col += (g - 0.5) * 0.06 * (0.5 + gain * 0.5) * (1.0 + tracking);
	float drop = step(0.9965 - dropout * 0.014, hash(vec2(line, floor(t * 26.0))));
	float seg = step(0.5, hash(vec2(floor(uv.x * 9.0), line + floor(t * 26.0))));
	col = mix(col, vec3(0.85), drop * seg * 0.7);
	col += band * (g - 0.4) * 0.22;
	col += band2 * (g - 0.35) * 0.45;
	col = mix(col, vec3(g * 0.9), bottom * 0.35);
	if (glitch > 0.0) {
		col = mix(col, vec3(g), glitch * 0.55 * step(0.5, hash(vec2(floor(uv.y * 60.0), floor(t * 30.0)))));
	}
	// Scanlines (two screen lines per tape line), and the dark rim of the lens.
	col *= 0.86 + 0.14 * step(1.0, mod(FRAGCOORD.y, 2.0));
	col *= 1.0 - smoothstep(0.55, 1.35, r2) * 0.75;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		col = vec3(0.02);
	}
	// The end: the VCR's blue.
	vec3 vcr_blue = vec3(0.04, 0.10, 0.78) + (g - 0.5) * 0.015;
	col = mix(col, vcr_blue, blue);
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
