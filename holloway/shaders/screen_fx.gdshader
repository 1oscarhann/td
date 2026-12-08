shader_type canvas_item;
// Full-screen post effect: colour drain (greyscale), darken, vignette, flash.
// Drawn by the ScreenFX autoload on a ColorRect over the game (below captions).

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float greyscale : hint_range(0.0, 1.0) = 0.0;
uniform float darken : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);

void fragment() {
	vec3 col = texture(screen_texture, SCREEN_UV).rgb;
	// Perceptual luminance, so reds and greens drain to believable greys.
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(grey), greyscale);
	col *= 1.0 - darken;
	float edge = length(UV - vec2(0.5)) * 1.4;
	col *= mix(1.0, smoothstep(1.0, 0.25, edge), vignette);
	col = mix(col, flash_color.rgb, flash_color.a);
	COLOR = vec4(col, 1.0);
}
