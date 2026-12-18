## Port of Flutter `ChatComposer` / `_ComposePaperPainter`.
class_name ChatComposer
extends VBoxContainer

signal text_changed(value: String)
signal attachments_pressed
signal stickers_pressed
signal send_pressed

var input: TextEdit
var attachments_button: CrayonIconButton
var stickers_button: CrayonIconButton
var send_button: CrayonIconButton
var send_icon: ComposerDoodleIcon
var error_label: Label
var _paper: ComposePaper
var _container: MarginContainer
var _has_error := false
var input_label := ""


class ComposePaper:
	extends PanelContainer
	var is_focused := false

	## Builds the Flutter ChatComposer row: 44px crayon buttons, 28px doodles, 4px gaps, rounded 16px paper and centered 1-4 line TextEdit.
	func _init():
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = PawmateSpace.MEDIUM
		empty.content_margin_right = PawmateSpace.MEDIUM
		empty.content_margin_top = PawmateSpace.SMALL
		empty.content_margin_bottom = PawmateSpace.SMALL
		add_theme_stylebox_override("panel", empty)
		custom_minimum_size.y = 44
		resized.connect(queue_redraw)

	## Draws the fixed card fill and seeded soft-brown 1.5px crayon outline regardless of focus.
	func _draw():
		if size.x <= 2 or size.y <= 2:
			return
		var rect := Rect2(Vector2.ZERO, size).grow(-1)
		var points := CrayonStrokes.rrect(rect, PawmateSpace.CHAT_BUBBLE_RADIUS, 6)
		draw_colored_polygon(points, PawmateColors.CARD)
		var strokes := CrayonStrokes.new(self, 4409)
		strokes.stroke_paths([points], PawmateColors.SOFT_BROWN, 1.5)


var text: String:
	get:
		return input.text
	set(value):
		input.text = value
		_resize_input()


## Builds the Flutter ChatComposer row: 44px crayon buttons, 28px doodles, 4px gaps, rounded 16px paper and centered 1-4 line TextEdit.
func _init(label_text := ""):
	input_label = label_text
	add_theme_constant_override("separation", 0)
	var outer := MarginContainer.new()
	outer.add_theme_constant_override("margin_left", int(PawmateSpace.SMALL))
	outer.add_theme_constant_override("margin_right", int(PawmateSpace.SMALL))
	outer.add_theme_constant_override("margin_top", int(PawmateSpace.SMALL))
	outer.add_theme_constant_override("margin_bottom", int(PawmateSpace.SMALL))
	add_child(outer)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 0)
	outer.add_child(row)
	attachments_button = CrayonIconButton.new(
		"", ComposerDoodleIcon.new("add", true, 28), func(): attachments_pressed.emit()
	)
	row.add_child(attachments_button)
	_gap(row, PawmateSpace.TINY)
	_paper = ComposePaper.new()
	_paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_paper)
	_container = MarginContainer.new()
	_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paper.add_child(_container)
	input = TextEdit.new()
	input.accessibility_name = label_text
	input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	input.scroll_fit_content_height = false
	input.scroll_fit_content_width = false
	input.custom_minimum_size.y = 19
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	input.add_theme_font_override("font", PawmateTheme.font(400))
	input.add_theme_font_size_override("font_size", 14)
	input.add_theme_color_override("font_color", PawmateColors.INK)
	input.add_theme_color_override("caret_color", PawmateColors.INK)
	input.add_theme_color_override("font_placeholder_color", PawmateColors.INK)
	for state in ["normal", "focus", "read_only"]:
		input.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	input.text_changed.connect(_on_text_changed)
	input.resized.connect(_resize_input)
	input.focus_entered.connect(func(): _paper.is_focused = true)
	input.focus_exited.connect(func(): _paper.is_focused = false)
	_container.add_child(input)
	_gap(row, PawmateSpace.TINY)
	stickers_button = CrayonIconButton.new(
		"", ComposerDoodleIcon.new("stickers", true, 28), func(): stickers_pressed.emit()
	)
	row.add_child(stickers_button)
	send_icon = ComposerDoodleIcon.new("send", false, 28)
	send_button = CrayonIconButton.new("", send_icon, func(): send_pressed.emit())
	row.add_child(send_button)
	error_label = Label.new()
	error_label.visible = false
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error_label.add_theme_font_override("font", PawmateTheme.font(400))
	error_label.add_theme_font_size_override("font_size", 14)
	error_label.add_theme_color_override("font_color", PawmateColors.ERROR)
	var error_wrap := MarginContainer.new()
	error_wrap.add_theme_constant_override("margin_top", int(PawmateSpace.SMALL))
	error_wrap.add_child(error_label)
	add_child(error_wrap)
	_resize_input()


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _gap(parent: Node, width: float):
	var gap := Control.new()
	gap.custom_minimum_size.x = width
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)


## Updates the floating-label state and emits the component text_changed signal.
func _on_text_changed():
	_resize_input()
	text_changed.emit(input.text)


## Grows the editor between one and four visible lines and keeps the paper min-height at 44px.
func _resize_input():
	if input == null:
		return
	var lines := clampi(input.get_total_visible_line_count(), 1, 4)
	var line_height := input.get_line_height() if input.get_line_height() > 0 else 19
	input.custom_minimum_size.y = maxf(19.0, lines * line_height)


## Applies localized accessibility names and tooltips to the composer controls.
func set_labels(input_value: String, attachments: String, stickers: String, send: String):
	input_label = input_value
	input.accessibility_name = input_value
	attachments_button.accessibility_name = attachments
	attachments_button.tooltip_text = attachments
	stickers_button.accessibility_name = stickers
	stickers_button.tooltip_text = stickers
	send_button.accessibility_name = send
	send_button.tooltip_text = send


## Updates the disabled/enabled wax send icon and button state without changing geometry.
func set_send_enabled(enabled: bool):
	send_icon.enabled = enabled
	send_icon.queue_redraw()
	send_button.disabled = not enabled


## Shows or clears the composer's red validation line below the input row.
func set_error(message: String):
	_has_error = not message.is_empty()
	error_label.text = message
	error_label.visible = _has_error
