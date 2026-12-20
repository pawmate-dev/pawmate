// The Blender palette is linear glTF COLOR_0. Convert per vertex for the
// compatibility renderer and keep all repeated props on one matte shader.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform bool autumn = false;
void vertex() {
 if (autumn && COLOR.g > COLOR.r) COLOR.rgb=vec3(.84,.49,.105);
	if (OUTPUT_IS_SRGB) {
		COLOR.rgb = max(1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, vec3(0.0));
	}
}

void fragment() {
	// Lift midtones toward warm porcelain while retaining dark eyes and hair.
	float value = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	float wash = 0.095 * smoothstep(0.12, 0.50, value);
	ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.97, 0.91), wash);
	ROUGHNESS = 0.86;
	// A little warm bounce keeps the shaded side of the clay readable.
	EMISSION = COLOR.rgb * vec3(0.085, 0.074, 0.062);
}
