shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://world/atmosphere.gdshaderinc"
uniform sampler2D harbor : filter_linear, repeat_disable;
uniform bool landing = false;

uniform vec4 deep : source_color = vec4(0.31, 0.65, 0.69, 1.);
uniform vec4 shallow : source_color = vec4(0.49, 0.83, 0.76, 1.);
uniform vec4 foam : source_color = vec4(0.93, 1., 0.96, 1.);
uniform float swell = 1.;
varying vec2 world_xz;
varying float height;

void vertex() {
	vec2 p = VERTEX.xz;
	world_xz = p;
	// Three travelling swells with different bearings. Keep crests below
	// the pier deck even at spring high water.
	vec3 phase = vec3(dot(p, vec2(1.3, 1.7)), dot(p, vec2(-2.7, 1.0)), dot(p, vec2(.5, 4.3))) - island_weather.x * vec3(1.7, 2.2, 2.8);
	vec3 amplitude = vec3(.053, .029, .018) * swell * (.78 + .30 * island_weather.y);
	VERTEX.y += dot(amplitude, sin(phase));
	height = VERTEX.y + MODEL_MATRIX[3].y;
	vec3 slope = amplitude * cos(phase);
	NORMAL = normalize(vec3(-dot(slope, vec3(1.3, -2.7, .5)), 1., -dot(slope, vec3(1.7, 1., 4.3))));
}

// World-space pigment islands stay fixed below the drifting surface.
void fragment() {
	vec2 p = world_xz;
	float pixel = length(fwidth(p));
	float detail = 1. - smoothstep(.045, .27, pixel);
	float depth = max(0., height - UV.x);
	NORMAL = normalize(mix(NORMAL, VIEW_MATRIX[1].xyz, smoothstep(.1, .65, pixel)));
	float t = island_weather.x * .46 * swell;
	vec2 drift = vec2(t, -.53 * t) + .14 * gust(p);
	float ripple = field(p * vec2(1.6, 4.7) + drift);
	float swell_field = field(p * .91 - drift * .4);
	if (detail < .01) {
		NORMAL = VIEW_MATRIX[1].xyz;
	}
	vec2 bed = p + .13 * vec2(ripple, swell_field);
	float sand = field(bed * .72) * .56 + field(bed * 3.6) * .31 + field(bed * 9.) * .13;
	float stones = smoothstep(.50, .54, sand) + .52 * smoothstep(.62, .66, sand);
	vec3 floor_color = mix(vec3(.57, .84, .78), vec3(.21, .52, .53), stones * .64);
	floor_color += .13 * (floor(sand * 9.) / 9. - .5);
	vec3 ocean = mix(shallow.rgb, deep.rgb, smoothstep(.25, 5.8, depth + .76 * (sand - .5)));
	ocean = mix(ocean, floor_color, 1.0 * detail * (1. - smoothstep(.1, 5.4, depth)));
	// Refracted ribbons break around the edges of sandbars.
	float caustic = abs(field(bed * 3.4 + drift * .33) - .5);
	ocean += vec3(.072, .09, .067) * (1. - smoothstep(.015, .068, caustic)) * detail * (1. - smoothstep(1., 3.4, depth));
	float glint = ripple * .57 + swell_field * .43;
	float sky = .15 * smoothstep(.54, .58, glint) + .20 * smoothstep(.68, .7, glint);
	ocean = mix(ocean, vec3(.83, .98, 1.), sky * detail);
	float chop = field(p * vec2(3.1, 11.) - drift * 1.4);
	float spark = smoothstep(.84, .92, chop + .48 * (glint - .53));
	float lace = 1. - smoothstep(.02, .1, depth + .18 * (chop - .55));
	float surf = smoothstep(.63, .75, ripple + .22 * chop) * (1. - smoothstep(.02, .48, depth));
	// Reflected silhouettes use the same grid and orientation as the pier.
	vec2 uv = (p - vec2(-16., 8.) + vec2(.55 * (ripple - .5), .63 * (chop - .5))) / 32.;
	if (landing && all(greaterThanEqual(uv, vec2(0.))) && all(lessThanEqual(uv, vec2(1.)))) {
		vec4 echo = texture(harbor, uv);
		ocean = mix(ocean, echo.rgb, echo.a * (.55 + .27 * step(.4, ripple)));
	}
	// Silhouettes of a small shoal, kept clear of the deck and waterline.
	if (landing && depth > .35 && depth < 5. && detail > .4 && abs(p.x) < 12.) {
		vec2 fish = p - vec2(4.8 + 1.5 * sin(t * .53), 21.2 + .62 * sin(t * .8));
		for (int i = 0; i < 4; i++) {
			vec2 f = fish - vec2(.39 * float(i), .44 * sin(float(i) * 4.));
			f.y += .022 * sin(t * 8. + float(i));
			float body = length(f * vec2(4.9, 19.));
			float tail = length((f + vec2(.21, 0.)) * vec2(14., 16.));
			ocean = mix(ocean, vec3(.085, .34, .39), .56 * (1. - smoothstep(.75, 1., min(body, tail))));
		}
	}
	float shade = cloud(p);
	spark *= island_light.x * (1. - shade) * (.54 + .46 * sin(p.x * .52 + island_light.y * 5. + ripple));
	ocean += .44 * impacts(p) * detail;
	ocean *= 1. - shade * vec3(.28, .18, .09);
	ALBEDO = mix(ocean, foam.rgb, clamp(lace + (surf + spark) * detail, 0., 1.));
	ROUGHNESS = 1.;
}
