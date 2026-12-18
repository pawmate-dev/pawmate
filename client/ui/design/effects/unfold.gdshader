shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D content : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 origin = vec2(0.5);
uniform float progress = 1.0;

void fragment() {
	// Inverse map each row of the premultiplied CanvasGroup. The leading
	// edge fans out first, the trailing edge stays near the trigger longer.
	float travel = smoothstep(0.0, 1.0, progress);
	float height = mix(0.045, 1.0, travel);
	float center_y = mix(origin.y, 0.5, travel);
	float y = (SCREEN_UV.y - center_y) / height + 0.5;
	float row = smoothstep(0.08, 0.92, y);
	float lead = origin.y < 0.5 ? row : 1.0 - row;
	float spread = smoothstep(0.0, 1.0, progress + (lead - 0.5) * 1.8 * progress * (1.0 - progress));
	float width = mix(0.032, 1.0, spread);
	float center_x = mix(origin.x, 0.5, spread);
	vec2 sample_uv = vec2((SCREEN_UV.x - center_x) / width + 0.5, y);
	if (any(lessThan(sample_uv, vec2(0.0))) || any(greaterThan(sample_uv, vec2(1.0)))) {
		discard;
	}
	COLOR = textureLod(content, sample_uv, 0.0) * smoothstep(0.0, 0.18, progress);
}
