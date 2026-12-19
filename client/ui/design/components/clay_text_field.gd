## A recessed native input with an inline caption that rises on focus.
class_name ClayTextField
extends VBoxContainer

signal text_changed(value: String)

var edit: LineEdit
var _panel: PanelContainer
var _label: Label
var _error_label: Label
var _prefix_x := 12.0
var _focused := false
var _has_error := false

var text: String:
	get:
		return edit.text
	set(value):
		edit.text = value
		_update_label()


## The current input is recessed and gains a distinct ring on focus or error.
static func _border(border: Color) -> StyleBoxFlat:
	var box := PawmateColors.surface(PawmateColors.WELL, 17, 3, true)
	if border != PawmateColors.INK:
		box.border_color = (
			PawmateColors.ERROR if border == PawmateColors.ERROR else PawmateColors.FOCUS
		)
		box.set_border_width_all(2)
	box.content_margin_left = 12
	box.content_margin_right = 12
	return box


## Builds the filled rounded border, optional 24px prefix icon, native LineEdit, floating label, backing patch and error label.
func _init(label_text := "", hint_text := "", icon_symbol := "", enabled := true):
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	var field_box := Control.new()
	field_box.custom_minimum_size = Vector2(0, 56)
	field_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(field_box)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", _border(PawmateColors.INK))
	field_box.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)
	if not icon_symbol.is_empty():
		var icon_slot := CenterContainer.new()
		icon_slot.custom_minimum_size = Vector2(48, 0)
		icon_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon_slot)
		icon_slot.add_child(MaterialIcon.create(icon_symbol, 24.0, PawmateColors.SOFT_BROWN))
	edit = LineEdit.new()
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.size_flags_vertical = Control.SIZE_SHRINK_END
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


## Tracks focus state to switch the recessed surface to its focus ring.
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
	if _has_error:
		border = PawmateColors.ERROR
	elif _focused:
		border = PawmateColors.LAVENDER
	_panel.add_theme_stylebox_override("panel", _border(border))
	_label.add_theme_color_override(
		"font_color", PawmateColors.INK if _focused else PawmateColors.SOFT_BROWN
	)
	_update_label()


## Chooses inline vs floating label typography based on focus/text presence.
func _update_label():
	var floating := _focused or not edit.text.is_empty()
	_label.add_theme_font_size_override("font_size", 12 if floating else 16)
	_layout_label()


## Leave a caption line inside the field. The native container controls
## input placement even when the Android keyboard resizes the viewport.
func _layout_label():
	var floating := _focused or not edit.text.is_empty()
	_label.position = Vector2(_prefix_x, 3 if floating else 16)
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
