## Circular clip helper matching Flutter ClipOval over avatar bytes.
class_name ClippedAvatar
extends TextureRect

static var _shader: Shader


## Lazily builds the circular clip shader equivalent to Flutter ClipOval.
static func _circle_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5);
	if (length(p) > 0.5) {
		discard;
	}
	COLOR = texture(TEXTURE, UV);
}
"""
	return _shader


## Creates a circular clipped avatar texture or falls back to the placeholder doodle.
static func create(encoded_base64: String, pixels: float) -> Control:
	if encoded_base64.is_empty():
		var placeholder := ProfileDoodleIcon.new(false, true, true, pixels)
		return placeholder
	var image := Image.new()
	var bytes := Marshalls.base64_to_raw(encoded_base64)
	if image.load_png_from_buffer(bytes) != OK and image.load_jpg_from_buffer(bytes) != OK:
		return ProfileDoodleIcon.new(false, true, true, pixels)
	var texture := ImageTexture.create_from_image(image)
	var node := ClippedAvatar.new()
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	node.material = ShaderMaterial.new()
	node.material.shader = _circle_shader()
	node.custom_minimum_size = Vector2(pixels, pixels)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node
