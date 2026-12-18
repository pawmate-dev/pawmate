## Port of Flutter `CoupleHeaderAvatars` / `CoupleHeaderButton`.
class_name CoupleHeaderAvatars
extends Control

const AVATAR_SIZE := 44.0
const OVERLAP := 8.0

var member_avatar := ""
var partner_avatar := ""
var member_nickname := ""
var partner_nickname := ""
var member_label := ""
var partner_label := ""
var avatar_size := AVATAR_SIZE


## Formats role/nickname accessible labels like Flutter's CoupleHeaderAvatars.
static func _label(role: String, nickname: String) -> String:
	return role if nickname.is_empty() else role + ": " + nickname


## Places the partner portrait first on the right and the member portrait on top at the left, matching Flutter overlap geometry.
func _init(
	member_avatar_value := "",
	partner_avatar_value := "",
	member_nickname_value := "",
	partner_nickname_value := "",
	member_role := "",
	partner_role := "",
	size_value := AVATAR_SIZE
):
	member_avatar = member_avatar_value
	partner_avatar = partner_avatar_value
	member_nickname = member_nickname_value
	partner_nickname = partner_nickname_value
	member_label = member_role
	partner_label = partner_role
	avatar_size = size_value
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(avatar_size * (2.0 - OVERLAP / AVATAR_SIZE), avatar_size)
	# Right portrait first so the left portrait always paints on top.
	var partner := _portrait(partner_avatar, _label(partner_role, partner_nickname), avatar_size)
	add_child(partner)
	partner.position = Vector2(custom_minimum_size.x - avatar_size, 0)
	var member := _portrait(member_avatar, _label(member_role, member_nickname), avatar_size)
	add_child(member)
	member.position = Vector2.ZERO


## Builds one overlapping circular portrait with paper backing and crayon frame.
static func _portrait(avatar_base64: String, label_value: String, pixels: float) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(pixels, pixels)
	root.size = Vector2(pixels, pixels)
	root.tooltip_text = label_value
	root.accessibility_name = label_value
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var circle := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PawmateColors.PAPER
	style.set_corner_radius_all(int(pixels / 2.0))
	circle.add_theme_stylebox_override("panel", style)
	circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(circle)
	circle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := pixels * 5.0 / AVATAR_SIZE
	var avatar_node := ClippedAvatar.create(avatar_base64, pixels - inset * 2.0)
	root.add_child(avatar_node)
	avatar_node.position = Vector2(inset, inset)
	var doodle := ProfileDoodleIcon.new(false, false, false, pixels)
	root.add_child(doodle)
	doodle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	doodle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return root


## Wraps the pair in Flutter's keyboard-accessible ripple-free header button.
static func button(label_value: String, action: Callable, child: Control) -> Button:
	var hit := Button.new()
	hit.accessibility_name = label_value
	hit.tooltip_text = label_value
	hit.custom_minimum_size = Vector2(80, 48)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed"]:
		hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = PawmateColors.INK
	focus.set_border_width_all(2)
	hit.add_theme_stylebox_override("focus", focus)
	if action.is_valid():
		hit.pressed.connect(action)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(child)
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return hit
