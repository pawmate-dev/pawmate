## Port of Flutter `HanddrawnTextField` backed by Material OutlineInputBorder
## visuals (filled card, 2px ink / 3px lavender focus, floating label).
class_name HanddrawnTextField
extends VBoxContainer

signal text_changed(value: String)

var edit: LineEdit
var _panel: PanelContainer
var _label: Label
var _float_bg: ColorRect
var _error_label: Label
var _prefix_x := 12.0
var _prefix_icon := ""
var _label_text := ""
var _focused := false
var _has_error := false

var text: String:
	get:
		return edit.text
	set(value):
		edit.text = value
		_update_label()


## Creates Flutter's OutlineInputBorder stylebox: 14px radius, horizontal 12px content margin, 0 vertical margin.
static func _border(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(14)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 0
	box.content_margin_bottom = 0
	return box


## Builds the filled rounded border, optional 24px prefix icon, native LineEdit, floating label, backing patch and error label.
func _init(label_text := "", hint_text := "", icon_symbol := "", enabled := true):
	_label_text = label_text
	_prefix_icon = icon_symbol
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	var field_box := Control.new()
	field_box.custom_minimum_size = Vector2(0, 56)
	field_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(field_box)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", _border(PawmateColors.CARD, PawmateColors.INK, 2))
	field_box.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)
	if icon_symbol.is_empty():
		var left := Control.new()
		left.custom_minimum_size.x = 12
		row.add_child(left)
	else:
		var icon_slot := CenterContainer.new()
		icon_slot.custom_minimum_size = Vector2(48, 0)
		icon_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon_slot)
		icon_slot.add_child(MaterialIcon.create(icon_symbol, 24.0, PawmateColors.SOFT_BROWN))
	edit = LineEdit.new()
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	edit.custom_minimum_size.y = 40
	edit.editable = enabled
	edit.placeholder_text = ""
	edit.tooltip_text = hint_text
	edit.accessibility_name = label_text
	edit.add_theme_font_override("font", PawmateTheme.font(400))
	edit.add_theme_font_size_override("font_size", 16)
	edit.add_theme_color_override("font_color", PawmateColors.INK)
	edit.add_theme_color_override("caret_color", PawmateColors.INK)
	for state in ["normal", "focus", "read_only"]:
		edit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	row.add_child(edit)
	var right := Control.new()
	right.custom_minimum_size.x = 12
	row.add_child(right)
	_float_bg = ColorRect.new()
	_float_bg.color = PawmateColors.CARD
	_float_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_bg.visible = false
	field_box.add_child(_float_bg)
	_label = Label.new()
	_label.text = label_text
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", PawmateTheme.font(400))
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	field_box.add_child(_label)
	_prefix_x = 60.0 if not icon_symbol.is_empty() else 12.0
	edit.focus_entered.connect(_on_focus.bind(true))
	edit.focus_exited.connect(_on_focus.bind(false))
	edit.text_changed.connect(_on_text_changed)
	edit.resized.connect(_layout_label)
	field_box.resized.connect(_layout_label)
	_error_label = Label.new()
	_error_label.visible = false
	_error_label.add_theme_font_override("font", PawmateTheme.font(400))
	_error_label.add_theme_font_size_override("font_size", 12)
	_error_label.add_theme_color_override("font_color", PawmateColors.ERROR)
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var error_margin := MarginContainer.new()
	error_margin.add_theme_constant_override("margin_left", 12)
	error_margin.add_theme_constant_override("margin_right", 12)
	error_margin.add_theme_constant_override("margin_top", 4)
	error_margin.add_child(_error_label)
	add_child(error_margin)
	_layout_label.call_deferred()


## Tracks focus state to switch the OutlineInputBorder to its 3px lavender focus style.
func _on_focus(value: bool):
	_focused = value
	_render_state()


## Updates the floating-label state and emits the component text_changed signal.
func _on_text_changed(value: String):
	_update_label()
	text_changed.emit(value)


## Applies normal, focused or error border colors/widths to the input panel.
func _render_state():
	var border := PawmateColors.INK
	var width := 2
	if _has_error:
		border = PawmateColors.ERROR
		width = 3 if _focused else 2
	elif _focused:
		border = PawmateColors.LAVENDER
		width = 3
	_panel.add_theme_stylebox_override("panel", _border(PawmateColors.CARD, border, width))
	_label.add_theme_color_override(
		"font_color", PawmateColors.INK if _focused else PawmateColors.SOFT_BROWN
	)
	_update_label()


## Chooses inline vs floating label typography based on focus/text presence.
func _update_label():
	var floating := _focused or not edit.text.is_empty()
	_label.add_theme_font_size_override("font_size", 12 if floating else 16)
	_float_bg.visible = floating
	_layout_label()


## Positions the Material floating label on the top border with a card-colored backing.
func _layout_label():
	if _label == null:
		return
	var floating := _focused or not edit.text.is_empty()
	var font := PawmateTheme.font(400)
	var text_size := font.get_string_size(
		_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if floating else 16
	)
	var label_width := text_size.x + 6
	if floating:
		_float_bg.position = Vector2(_prefix_x - 3, -8)
		_float_bg.size = Vector2(label_width, 18)
		_label.position = Vector2(_prefix_x, -8)
	else:
		_label.position = Vector2(_prefix_x, 16)
	_label.reset_size()


## Enables or disables interaction and updates visible disabled colors.
func set_enabled(value: bool):
	edit.editable = value


## Shows or clears the composer's red validation line below the input row.
func set_error(message: String):
	_has_error = not message.is_empty()
	_error_label.text = message
	_error_label.visible = _has_error
	_render_state()
