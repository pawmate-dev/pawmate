// One local island per client. x = animation clock, y = wind speed,
// z = precipitation and w = cloud cover. Frozen time preserves stills.
global uniform vec4 island_weather;
// Daylight, sun azimuth component, wetness and tide (metres).
global uniform vec4 island_light;

float gust(vec2 p) {
	return sin(dot(p, vec2(.39, -.51)) - island_weather.x * 1.45) * island_weather.y;
}

// Smooth irregular patches at metre and landscape scales.
float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float field(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + 1.), f.x), f.y);
}

float cloud(vec2 p) {
	vec2 q = p * .096 - vec2(.19, -.24) * island_weather.x;
	float cover = field(q * .54);
	return island_weather.w * (.28 + .72 * smoothstep(.32, .76, cover));
}

// Offset rain impacts per cell without particle nodes or a screen texture.
float impacts(vec2 p) {
	vec2 grid = p * 1.55;
	float seed = fract(dot(floor(grid), vec2(.754877, .56984)));
	float phase = fract(island_weather.x * 1.7 + seed);
	float r = length(fract(grid) - .5 + .19 * vec2(sin(seed * 31.), cos(seed * 57.)));
	return (1. - smoothstep(.012, .042, abs(r - phase * .37))) * (1. - phase) * island_weather.z;
}
