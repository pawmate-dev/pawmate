// Shared by linear GLB paint and sRGB procedural meshes.
render_mode specular_disabled;

#include "res://world/atmosphere.gdshaderinc"
#include "res://world/snow_color.gdshaderinc"

global uniform vec4 island_walker;
uniform int finish_slot = 0;
uniform bool plant = false;
uniform bool autumn = false;
uniform bool linear_paint = true;
uniform bool meadow = false;
uniform bool winter_paving = false;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	// Pin the top seam of each curtain. Drips use a quadratic fall,
	// with a separate release time for each joint along the gutter.
	if (!linear_paint && !meadow) {
		if (UV2.x == 3.) {
			VERTEX.z -= .065 * gust(world.xz) * (1. - smoothstep(.85, 1.98, VERTEX.y));
		} else if (UV2.x == 8.) {
			float age = fract(island_weather.x * .76 + hash(floor(world.xz + .25)));
			if (island_weather.z < .01 || age > .49) {
				VERTEX = vec3(0.);
			} else {
				VERTEX.y -= 8.6 * age * age;
			}
		}
	}
	if (plant) {
		float tip = smoothstep(.08, 2.8, VERTEX.y);
		float wave = gust(world.xz);
		VERTEX.xz += vec2(.074, -.048) * wave * (tip + .083 * smoothstep(.05, .3, VERTEX.y));
	}
	if (autumn && COLOR.g > COLOR.r) {
		COLOR.rgb = vec3(.84, .49, .105);
	}
	if (OUTPUT_IS_SRGB && linear_paint) {
		COLOR.rgb = mix(12.92 * COLOR.rgb, 1.055 * pow(COLOR.rgb, vec3(1. / 2.4)) - .055,
				step(vec3(.0031308), COLOR.rgb));
	}
}

void fragment() {
	// Cut only foreground fragments along the sight line. A broad opening
	// keeps the next stretch of trail readable without stippling the bark.
	if (plant && island_walker.w > 0.) {
		vec3 relative = (VIEW_MATRIX * vec4(world - island_walker.xyz, 0.)).xyz;
		float radius = length(relative.xy * vec2(1., .8));
		float depth = smoothstep(.08, 2.4, relative.z);
		float edge = mix(1.15, 3.75, depth) * island_walker.w;
		float visibility = 1. - smoothstep(.05, .22, relative.z) * (1. - smoothstep(edge * .38, edge * 1.32, radius));
#ifdef CANOPY_FADE
		// Several overlapping leaf fans contribute to a single soft edge.
		if (visibility <= .001 || visibility >= 1.) {
			discard;
		}
		ALPHA = pow(visibility, 3.);
#else
		if (visibility < 1.) {
			discard;
		}
#endif
	}
#ifdef CANOPY_FADE
	else {
		discard;
	}
#endif
	vec3 paint = COLOR.rgb;
	if (meadow) {
		// Nested patches of turf, softened before their edges become subpixel.
		vec2 p = world.xz;
		float patchwork = 2.4 * field(.72 * p) + field(1.8 * p) - 1.7;
		float fleck = sin(17. * p.x + 2. * sin(p.y * 19.)) * sin(p.y * 24. + p.x * 7.);
		float detail = 1. - smoothstep(.025, .14, length(fwidth(p)));
		float shade = smoothstep(.23, .42, patchwork + .32 * fleck * detail);
		paint += (vec3(-.065, -.025, .015) * shade + vec3(.046, .042, .012) * smoothstep(.78, .96, fleck) * smoothstep(-.6, .6, patchwork) * detail) * (1. - smoothstep(1., 18., world.y)) * (1. - smoothstep(.15, .56, length(fwidth(p))));
		// Replace distant subpixel leaves by massed lights and cool notches.
		float ridge = field(.22 * p) + .45 * field(.53 * p);
		float brush = smoothstep(.59, .83, ridge) - .42;
		paint += vec3(.064, .056, .027) * brush * smoothstep(.8, 8., world.y);
		// The footpath uses the exact surface, so even steep sections stay flush.
		float trail = 6. + 6. * sin(p.y * .067) + 2. * sin(p.y * .13);
		float verge = abs(p.x - trail) + .34 * (field(p * 1.8) - .5);
		float path = (1. - smoothstep(.82, 1.28, verge)) * smoothstep(-182., -178., p.y) * (1. - smoothstep(-16., -12., p.y));
		paint = mix(paint, vec3(.76, .63, .44) + .065 * (field(p * 3.) - .5), path);
	}
	float pixel = length(fwidth(world));
	float fine = 1. - smoothstep(.025, .13, pixel);
	int finish = linear_paint || meadow ? 0 : int(UV2.x + .5);
	vec2 p = world.xz;
	// Let the branch geometry carry the leaf shadows. Keep broadleaf
	// fans continuous even where adjacent trees overlap in world space.
	if (plant && paint.g > paint.r) {
		paint *= .98 + .035 * NORMAL.y;
	}
	// Vertex paint isolates the tabletop from the pages and glazed cups.
	if (finish_slot == 1 && paint.r > paint.g + .08 && paint.g > paint.b) {
		finish = 1;
	}
	if (finish_slot == 2 && pixel < .02) {
		float yarn = sin(world.x * 260.) * sin(world.z * 240.);
		paint *= 1. + .025 * yarn * (1. - smoothstep(.004, .014, pixel));
	}
	if (finish_slot == 5) {
		paint *= .91 + .12 * field(world.xz * 19. + world.y * 7.);
	}
	if (finish == 1) {
		float line = sin(64. * p.y + 1.8 * sin(5. * p.x + 11. * p.y) + .8 * sin(29. * p.y));
		paint *= 1. - .078 * smoothstep(.54, .83, line) * (1. - smoothstep(.009, .049, pixel));
	}
	if (finish == 5) {
		float lit = 1. - smoothstep(.12, .72, island_light.x);
		paint = mix(paint, vec3(.96, .62, .29), lit);
		EMISSION = vec3(.88, .53, .18) * lit;
	}
	if (finish == 6) {
		float damp = 1. - smoothstep(.03, .32, world.y - island_light.w);
		paint += .037 * (field(p * 22.) - .5) * fine;
		paint *= mix(vec3(1.), vec3(.77, .71, .65), damp);
	}
	if ((finish == 2 || finish == 1 || finish == 4) && island_light.z > 0. && fine > 0.) {
		float pool = sin(p.x * 4. + sin(p.y * 6.)) + cos(p.y * 3. + sin(p.x * 7.));
		float wet = island_light.z * fine * smoothstep(.2, 1.25, pool);
		paint = mix(paint, vec3(.58, .77, .78), wet * .62) + impacts(p) * wet;
	}
	// Keep a thin winter coat on exposed paving beyond the powder mesh.
	// Retain some stone color and leave vertical curb faces visible.
	if (finish == 2 && winter_paving) {
		vec3 up = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		float coat = .94 * smoothstep(.25, .9, up.y);
		vec3 snow = snow_tint(p, up);
		paint = mix(paint, OUTPUT_IS_SRGB ? snow : pow(snow, vec3(2.2)), coat);
	}
	if (finish == 7) {
		paint += .13 * max(0., NORMAL.y);
	}
	paint *= 1. - cloud(p) * vec3(.23, .15, .073);
	// A narrow coloured rim follows curved silhouettes and fades at distance.
	float rim = 1. - smoothstep(.05, .29, dot(NORMAL, VIEW));
	ALBEDO = paint * (1. - .29 * rim * (1. - smoothstep(.03, .14, length(fwidth(world)))));
	ROUGHNESS = 1.;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float ramp = .55 * smoothstep(-.08, .10, facing) + .29 * smoothstep(.46, .63, facing) + .16 * smoothstep(.79, .94, facing);
	if ((!linear_paint && !meadow && UV2.x == 4.) || finish_slot == 3 || (finish_slot == 1 && ALBEDO.b > .57)) {
		float shine = dot(normalize(LIGHT + VIEW), NORMAL);
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * .13 * smoothstep(.94, .98, shine);
	}
	if (finish_slot == 4 && ALBEDO.r < .4) {
		float streak = smoothstep(.81, .86, dot(normalize(LIGHT + VIEW), NORMAL));
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * vec3(.042, .031, .023) * streak;
	}
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * ramp / PI;
}
