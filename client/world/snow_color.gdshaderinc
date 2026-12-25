// The same two mip-filtered wind scales shade the base and near layers.
// The finer scale vanishes before it can turn into dots on the island map.
uniform sampler2D deposits : filter_linear_mipmap, repeat_enable;

vec3 snow_tint(vec2 point, vec3 n) {
	float broad = texture(deposits, (point + vec2(512., 873.)) / 1024.).r;
	vec2 swept = mat2(vec2(.82, -.57), vec2(.57, .82)) * point;
	float fine = texture(deposits, swept / 128.).r;
	float distant = smoothstep(.24, 1.8, length(fwidth(point)));
	float field = mix(broad, fine, mix(.38, .08, distant));
	field = mix(field, .55, .44 * distant);
	float lee = clamp(smoothstep(.28, .75, field) * .75 + .15 + .16 * n.x - .1 * n.z, 0., 1.);
	return mix(vec3(.655, .741, .835), vec3(.875, .889, .898), lee);
}
