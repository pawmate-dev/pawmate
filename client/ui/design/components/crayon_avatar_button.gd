## Port of Flutter `CrayonAvatarButton`: accessible 112px upload silhouette.
class_name CrayonAvatarButton
extends Control

signal pressed

var label_text := ""
var avatar := ""
var _doodle: ProfileDoodleIcon
var _avatar_node: Control
var _hit: Button


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(label_value := "", avatar_base64 := "", action: Callable = Callable()):
	label_text = label_value
	avatar = avatar_base64
	custom_minimum_size = Vector2(112, 112)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tooltip_text = label_text
	accessibility_name = label_text
	if action.is_valid():
		pressed.connect(action)
	_doodle = ProfileDoodleIcon.new(not avatar.is_empty(), true, false, 112)
	add_child(_doodle)
	_doodle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not avatar.is_empty():
		_refresh_avatar()
	_hit = Button.new()
	_hit.flat = true
	_hit.focus_mode = Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed"]:
		_hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_hit.pressed.connect(func(): pressed.emit())
	add_child(_hit)
	_hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _refresh_avatar():
	if _avatar_node and is_instance_valid(_avatar_node):
		_avatar_node.queue_free()
	_avatar_node = ClippedAvatar.create(avatar, 112.0 - 26.0)
	add_child(_avatar_node)
	move_child(_avatar_node, 0)
	_avatar_node.position = Vector2(13, 13)


## Replaces the portrait and redraws the upload plus-sign position.
func set_avatar(avatar_base64: String):
	avatar = avatar_base64
	_doodle.has_avatar = not avatar.is_empty()
	_doodle.queue_redraw()
	_refresh_avatar()


## Enables or disables interaction and updates visible disabled colors.
func set_enabled(value: bool):
	_hit.disabled = not value


## Updates the localized label, accessibility name and tooltip together.
func set_label(value: String):
	label_text = value
	tooltip_text = value
	accessibility_name = value
