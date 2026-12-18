shader_type canvas_item;
render_mode unshaded;

uniform sampler2D background : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float amount = 1.0;
uniform vec4 shade : source_color;

void fragment() {
	// Mipmaps keep the soft focus inexpensive even on a high-DPI phone.
	vec3 scene = textureLod(background, SCREEN_UV, amount * 3.1).rgb;
	COLOR = vec4(mix(scene, shade.rgb, shade.a * amount), 1.0);
}
