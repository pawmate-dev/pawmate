// Distant snow follows the actual island normals. Only metre-scale variation
// survives minification. No high frequency noise is baked into terrain vertices.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

#include "res://world/snow_color.gdshaderinc"
#include "res://world/snow_tracks.gdshaderinc"
uniform float track_detail = 0.;
varying vec3 world;
varying vec3 slope;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	slope = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(slope);
	float field = texture(deposits, (world.xz + vec2(512., 873.)) / 1024.).r;
	float cover = smoothstep(.47, .84, n.y + (field - .5) * .24);
	vec3 snow = snow_tint(world.xz, n);
	vec3 rock = mix(vec3(.395, .446, .522), vec3(.564, .612, .674), field);
	vec3 pigment = mix(rock, snow, cover);
	if (track_detail > 0.) {
		vec2 mark = footprint(world.xz);
		float fine = (1. - smoothstep(.046, .13, length(fwidth(world.xz)))) * track_detail;
		pigment = mix(pigment, vec3(.412, .516, .635), mark.x * .78 * fine);
		pigment += vec3(.085, .079, .063) * mark.y * fine;
	}
	ALBEDO = OUTPUT_IS_SRGB ? pigment : pow(pigment, vec3(2.2));
	ROUGHNESS = .98;
}

void light() {
	// Snow must still receive the same directional cast shadows as clay.
	float facing = clamp(dot(NORMAL, LIGHT), 0., 1.);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * facing / PI;
}
