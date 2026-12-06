shader_type spatial;
// THE TAPE: the footage's walls, floors and props. PS1 / Backrooms: the game's
// own 16 px textures, nearest filtered, laid on in world space (one tile =
// 0.6 m, whatever the box's size), vertices snapped to a coarse screen grid
// (the wobble), plain lambert, no specular. Lit only by the camera's light.
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
// How many metres one repeat of albedo_tex covers (world_uv), or a plain UV scale.
uniform float tile_m = 2.4;
uniform bool world_uv = true;
// Vertex snapping: the grid in NDC (half the 320x180 target: chunky).
uniform vec2 snap_res = vec2(160.0, 90.0);
// A cutout texture (props with holes, planks): discard below this alpha.
uniform float alpha_cut = 0.5;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (clip.w > 0.05) {
		vec2 ndc = clip.xy / clip.w;
		ndc = floor(ndc * snap_res + 0.5) / snap_res;
		clip.xy = ndc * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	vec2 uv = UV;
	if (world_uv) {
		vec3 n = abs(wnrm);
		if (n.y > n.x && n.y > n.z) {
			uv = wpos.xz;
		} else if (n.x > n.z) {
			uv = vec2(wpos.z, -wpos.y);
		} else {
			uv = vec2(wpos.x, -wpos.y);
		}
		uv /= tile_m;
	}
	vec4 c = texture(albedo_tex, uv) * tint;
	if (c.a < alpha_cut) {
		discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
