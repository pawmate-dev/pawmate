// One double-sided sheet per window, no screen copy or shadow caster.
shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
#include "res://world/atmosphere.gdshaderinc"

void fragment() {
	float lit = 1. - smoothstep(.12, .72, island_light.x);
	float edge = 1. - abs(dot(NORMAL, VIEW));
	float glint = 1. - smoothstep(.04, .075, abs(fract(UV.x + UV.y * .43) - .51));
	ALBEDO = mix(vec3(.51, .78, .83) + .15 * glint, vec3(1., .68, .32), lit);
	ALPHA = .29 + .26 * edge + .18 * glint + .28 * lit;
}
