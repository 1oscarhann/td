shader_type spatial;
// THE TAPE: the Thing's skin. PS1: vertices snapped to a coarse screen grid
// (it wobbles as it moves), its texture nearest-filtered, plain lambert. And
// wet: hard, banded highlights wherever the torch catches it, broken up by
// the skin's wet patches (the texture's alpha), so in the dark it's mostly
// glints. (The fog still eats it: Godot adds it after.)
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 snap_res = vec2(160.0, 90.0);
// How wet (the highlight's strength), how tight the highlight is, and how much
// of the skin is wet regardless of the patches.
uniform float wet = 1.0;
uniform float gloss = 48.0;
uniform float wet_floor = 0.3;
// Eyeshine: light thrown straight back where it came from (an animal's eyes
// in a torch beam). Bright only when the light is beside the lens.
uniform float shine = 0.0;
// A faint light of its own (its eyes: two points even where the torch isn't).
uniform float glow = 0.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (clip.w > 0.05) {
		vec2 ndc = clip.xy / clip.w;
		ndc = floor(ndc * snap_res + 0.5) / snap_res;
		clip.xy = ndc * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	vec4 tx = texture(albedo_tex, UV);
	// (The vertex colours are written as sRGB, like the palette.)
	ALBEDO = tx.rgb * pow(COLOR.rgb, vec3(2.2)) * tint.rgb;
	// Wet where the texture says (its alpha: the wet patches, the raw flesh);
	// the light() below reads it back out of ROUGHNESS. (The vertex colour's
	// alpha: how wet that part is at most.)
	float w = mix(wet_floor, 1.0, step(0.5, tx.a)) * COLOR.a;
	ROUGHNESS = 1.0 - w * 0.9;
	METALLIC = 0.0;
	EMISSION = ALBEDO * glow;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += max(ndl, 0.0) * ATTENUATION * LIGHT_COLOR / PI;
	float w = (1.0 - ROUGHNESS) / 0.9;
	vec3 h = normalize(LIGHT + VIEW);
	float sp = pow(max(dot(NORMAL, h), 0.0), gloss);
	// Two hard bands, like an old renderer's highlight: a wet sheen, a glint.
	sp = step(0.5, sp) * 0.3 + step(0.88, sp) * 0.7;
	SPECULAR_LIGHT += sp * w * wet * ATTENUATION * LIGHT_COLOR / PI * 0.35 * step(0.0, ndl);
	DIFFUSE_LIGHT += shine * pow(max(dot(VIEW, LIGHT), 0.0), 6.0) * ATTENUATION * LIGHT_COLOR / PI;
}
