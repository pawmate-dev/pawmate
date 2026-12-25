// One camera-local patch. Height and compression use world-space samples,
// so view rotation and snapped patch updates cannot rotate the tracks.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

#include "res://world/snow_color.gdshaderinc"
#include "res://world/snow_tracks.gdshaderinc"
uniform sampler2D field : filter_linear, repeat_disable;
uniform vec2 origin;
uniform float detail = 1.;
varying vec2 at;
varying float cover;
varying float blend;
uniform vec2 focus;

vec3 layer(vec2 p) {
	vec2 samples = textureLod(field, (p * 8. + .5) / 161., 0.).rg;
	float radius = distance(origin + p, focus);
	float border = max(abs(p.x - 10.), abs(p.y - 10.));
	float fade = (1. - smoothstep(5., 9.35, radius)) * detail * (1. - smoothstep(9., 10., border));
	vec2 print_depth = footprint(origin + p);
	float loose = max(0., samples.g);
	float depth = loose - min(.078, loose * .72) * print_depth.x + .022 * print_depth.y;
	return vec3(samples.r + depth * fade - .012 * (1. - fade), loose, fade);
}

void vertex() {
	at = VERTEX.xz + vec2(10.);
	vec3 h = layer(at);
	VERTEX.y = h.x;
	cover = h.y;
	blend = h.z;
	// Smooth the wind drift normals over a wider baseline than a tread.
	float dx = layer(at + vec2(.09, 0.)).x - layer(at - vec2(.09, 0.)).x;
	float dz = layer(at + vec2(0., .09)).x - layer(at - vec2(0., .09)).x;
	NORMAL = normalize(vec3(-dx, .18, -dz));
}

void fragment() {
	if (cover < .004 || blend < .005) {
		discard;
	}
	vec2 mark = footprint(origin + at);
	float top = smoothstep(.075, .235, cover);
	float crust = smoothstep(.032, .066, cover);
	vec3 tint = mix(vec3(.535, .635, .74), vec3(.704, .776, .853), crust);
	tint = mix(tint, vec3(.86, .873, .865), top);
	vec3 base = snow_tint(origin + at, vec3(0., 1., 0.));
	tint = mix(base, tint, .82 * blend);
	float fine = (1. - smoothstep(.046, .13, length(fwidth(at)))) * blend;
	tint = mix(tint, vec3(.412, .516, .635), mark.x * .78 * fine);
	tint += vec3(.085, .079, .063) * mark.y * fine;
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	ROUGHNESS = .98;
}

void light() {
	// Snow must still receive the same directional cast shadows as clay.
	float facing = clamp(dot(NORMAL, LIGHT), 0., 1.);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * facing / PI;
}
