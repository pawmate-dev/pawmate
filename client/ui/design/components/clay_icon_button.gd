## Focusable icon with a 44px hit area and a localized tooltip.
class_name ClayIconButton
extends Button

var icon_control: Control


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(label: String, icon: Control, action: Callable):
	accessibility_name = label
	tooltip_text = label
	custom_minimum_size = Vector2(44, 44)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flat = true
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = PawmateColors.INK
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(8)
	add_theme_stylebox_override("focus", focus)
	if action.is_valid():
		pressed.connect(action)
	icon_control = icon
	icon_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(icon_control)
	button_down.connect(func(): center.position.y = 2)
	button_up.connect(func(): center.position.y = 0)
	mouse_exited.connect(func(): center.position.y = 0)
