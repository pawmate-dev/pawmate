## Port of Flutter `CoupleAvatar`.
class_name CoupleAvatar
extends VBoxContainer

var avatar := ""
var nickname := ""
var label := ""


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(avatar_base64 := "", nickname_value := "", label_value := ""):
	avatar = avatar_base64
	nickname = nickname_value
	label = label_value
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 0)
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(80, 80)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(frame)
	frame.add_child(ProfileDoodleIcon.new(false, false, false, 80))
	var inner := ClippedAvatar.create(avatar, 80.0 - 18.0)
	frame.add_child(inner)
	inner.position = Vector2(9, 9)
	var gap := Control.new()
	gap.custom_minimum_size.y = PawmateSpace.SMALL
	add_child(gap)
	var name_label := Label.new()
	name_label.text = nickname
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_override("font", PawmateTheme.font(500))
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", PawmateColors.INK)
	add_child(name_label)
	var role_label := Label.new()
	role_label.text = label
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_label.add_theme_font_size_override("font_size", 14)
	role_label.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	add_child(role_label)
