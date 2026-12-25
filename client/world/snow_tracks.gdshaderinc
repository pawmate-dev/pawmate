// Track texels carry signed compression and the time the foot landed.
uniform sampler2D tracks : filter_linear, repeat_disable;
uniform vec2 track_origin;
uniform float clock;

vec2 footprint(vec2 p) {
	vec2 uv = (p - track_origin) / 24.;
	if (any(lessThan(uv, vec2(0.))) || any(greaterThanEqual(uv, vec2(1.)))) {
		return vec2(0.);
	}
	vec2 stamp = textureLod(tracks, uv, 0.).rg;
	float strength = 1. - smoothstep(15., 90., clock - stamp.g);
	return vec2(max(0., stamp.r), max(0., -stamp.r)) * strength;
}
