## Flutter Material `TextButton` / `TextButton.icon` visual replacement.
class_name PawmateTextButton
extends Button

var label := ""
var icon_symbol := ""
var _label_node: Label
var _icon_node: MaterialIcon
var _tint := PawmateColors.INK
var wrapping := false


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(
	text_value := "",
	action: Callable = Callable(),
	icon_name := "",
	tint := PawmateColors.INK,
	wrap := false
):
	label = text_value
	icon_symbol = icon_name
	_tint = tint
	wrapping = wrap
	self.text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(0, 56 if wrapping else 40)
	accessibility_name = text_value
	if action.is_valid():
		pressed.connect(action)
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = PawmateColors.INK
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(8)
	add_theme_stylebox_override("focus", focus)
	var content: Container
	if wrapping:
		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 12)
		margin.add_theme_constant_override("margin_right", 12)
		margin.add_theme_constant_override("margin_top", 6)
		margin.add_theme_constant_override("margin_bottom", 6)
		add_child(margin)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content = margin
	else:
		var center := CenterContainer.new()
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content = center
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	if not icon_symbol.is_empty():
		_icon_node = MaterialIcon.create(icon_symbol, 18.0, tint)
		row.add_child(_icon_node)
	_label_node = Label.new()
	_label_node.text = text_value
	_label_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label_node.add_theme_font_override("font", PawmateTheme.font(500))
	_label_node.add_theme_font_size_override("font_size", 14)
	_label_node.add_theme_color_override("font_color", tint)
	_label_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_node.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART if wrapping else TextServer.AUTOWRAP_OFF
	)
	if wrapping:
		_label_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_label_node)
	if wrapping:
		custom_minimum_size.x = 48.0
	else:
		_update_min_width()


## Buttons are not containers in Godot, so reflect icon + text width in the
## outer button minimum size. Without this, HBox END/CENTER children collapse
## to zero width and the anchored content overflows outside the card.
func _update_min_width():
	if _label_node == null or wrapping:
		return
	var text_width := (
		PawmateTheme
		. font(500)
		. get_string_size(_label_node.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		. x
	)
	var width := text_width + 24.0
	if not icon_symbol.is_empty():
		width += 18.0 + 8.0
	custom_minimum_size.x = ceilf(maxf(48.0, width))


## Updates the localized label, accessibility name and tooltip together.
func set_label(value: String):
	label = value
	_label_node.text = value
	accessibility_name = value
	_update_min_width()


## Changes label and icon color for disabled or semantic states.
func set_tint(tint: Color):
	_tint = tint
	_label_node.add_theme_color_override("font_color", tint)
	if _icon_node:
		_icon_node.add_theme_color_override("font_color", tint)


## Enables or disables interaction and updates visible disabled colors.
func set_enabled(value: bool):
	disabled = not value
	var tint := Color(_tint, 0.38) if not value else _tint
	if _label_node:
		_label_node.add_theme_color_override("font_color", tint)
	if _icon_node:
		_icon_node.add_theme_color_override("font_color", tint)
