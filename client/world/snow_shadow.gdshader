// Soft contact shadow beneath each falling snowflake, unaffected by lighting.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.16, 0.24, 0.33, 0.24);

void fragment() {
	vec2 p = UV * 2. - 1.;
	float falloff = 1. - smoothstep(0.28, 1., length(p));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * falloff;
}
