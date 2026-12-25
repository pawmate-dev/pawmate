## A tactile primary or secondary button with an optional leading glyph.
class_name ClayButton
extends Button

var primary := true
var icon_symbol := ""
var label_text := ""
var _icon: MaterialIcon
var _label: Label


## Builds the 52px-tall clay button with optional 20px Material icon and 8px gap before the label.
func _init(
	text := "",
	action: Callable = Callable(),
	is_primary := true,
	icon_name := "",
	custom_content := false
):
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
	# Custom cards provide their own visible title and icon. Building an
	# additional hidden label also shapes its text on every theme change.
	if custom_content:
		_apply_style()
		return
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


## Cocoa labels remain readable over the light primary and secondary glazes.
func _foreground() -> Color:
	return PawmateColors.SOFT_BROWN if disabled else PawmateColors.INK


func _apply_style(accent := PawmateColors.ROSE, foreground := _foreground()):
	var fill := accent if primary else PawmateColors.CARD
	add_theme_stylebox_override("normal", PawmateColors.surface(fill))
	add_theme_stylebox_override("hover", PawmateColors.surface(fill.lightened(.08)))
	add_theme_stylebox_override("pressed", PawmateColors.surface(fill.darkened(.045), 21, 1))
	add_theme_stylebox_override("disabled", PawmateColors.surface(PawmateColors.MINT_PAPER, 21, 1))
	add_theme_stylebox_override("focus", PawmateColors.focus_ring(21))
	if _label:
		_label.add_theme_color_override("font_color", foreground)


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
