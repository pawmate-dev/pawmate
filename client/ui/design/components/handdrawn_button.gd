## Port of Flutter `HanddrawnButton` (FilledButton primary / OutlinedButton secondary).
class_name HanddrawnButton
extends Button

var primary := true
var icon_symbol := ""
var label_text := ""
var _icon: MaterialIcon
var _label: Label


## Creates a 14px-radius filled/outlined button StyleBox with Flutter padding.
static func _shape(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(14)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box


## Builds the 52px-tall filled/outlined paper button with optional 20px Material icon and 8px gap before the label.
func _init(text := "", action: Callable = Callable(), is_primary := true, icon_name := ""):
	label_text = text
	primary = is_primary
	icon_symbol = icon_name
	text = ""
	custom_minimum_size = Vector2(0, 52)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = label_text
	if action.is_valid():
		pressed.connect(action)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	center.add_child(row)
	_icon = (
		MaterialIcon.create(icon_symbol, 20.0, _foreground())
		if not icon_symbol.is_empty()
		else null
	)
	if _icon:
		row.add_child(_icon)
	_label = Label.new()
	_label.text = label_text
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", PawmateTheme.font(500))
	_label.add_theme_font_size_override("font_size", 14)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(_label)
	_apply_style()


## Returns the correct enabled/disabled label and icon color for primary/secondary buttons.
func _foreground() -> Color:
	if not primary:
		return PawmateColors.PAPER if disabled else PawmateColors.INK
	return PawmateColors.PAPER


## Installs normal/hover/pressed/focus/disabled styles for the selected button variant.
func _apply_style():
	if primary:
		add_theme_stylebox_override("normal", _shape(PawmateColors.INK, PawmateColors.INK, 2))
		add_theme_stylebox_override("hover", _shape(PawmateColors.INK, PawmateColors.INK, 2))
		add_theme_stylebox_override(
			"pressed", _shape(PawmateColors.INK.lightened(0.08), PawmateColors.INK, 2)
		)
		add_theme_stylebox_override(
			"disabled",
			_shape(
				Color(PawmateColors.SOFT_BROWN, 100.0 / 255.0),
				Color(PawmateColors.SOFT_BROWN, 100.0 / 255.0),
				2
			)
		)
		var focus := _shape(Color.TRANSPARENT, PawmateColors.INK, 2)
		focus.border_color = PawmateColors.LAVENDER
		add_theme_stylebox_override("focus", focus)
	else:
		add_theme_stylebox_override(
			"normal", _shape(Color.TRANSPARENT, PawmateColors.SOFT_BROWN, 2)
		)
		add_theme_stylebox_override(
			"hover", _shape(Color(PawmateColors.SOFT_BROWN, 0.08), PawmateColors.SOFT_BROWN, 2)
		)
		add_theme_stylebox_override(
			"pressed", _shape(Color(PawmateColors.SOFT_BROWN, 0.16), PawmateColors.SOFT_BROWN, 2)
		)
		add_theme_stylebox_override(
			"disabled", _shape(Color.TRANSPARENT, Color(PawmateColors.SOFT_BROWN, 0.4), 2)
		)
		add_theme_stylebox_override("focus", _shape(Color.TRANSPARENT, PawmateColors.LAVENDER, 2))
	var fg := _foreground()
	if _label:
		_label.add_theme_color_override("font_color", fg)
	if _icon:
		_icon.add_theme_color_override("font_color", fg)


## Overrides the child label font size (used by card tiles in the matching game).
func set_font_size(pixels: int):
	if _label:
		_label.add_theme_font_size_override("font_size", pixels)


## Updates the localized label, accessibility name and tooltip together.
func set_label(value: String):
	label_text = value
	if _label:
		_label.text = value
	accessibility_name = value


## Enables or disables interaction and updates visible disabled colors.
func set_enabled(value: bool):
	disabled = not value
	if _label:
		_label.add_theme_color_override("font_color", _foreground())
	if _icon:
		_icon.add_theme_color_override("font_color", _foreground())
