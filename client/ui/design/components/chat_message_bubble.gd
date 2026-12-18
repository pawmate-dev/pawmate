## Port of Flutter `ChatMessageBubble` / `ChatBubblePainter` / `_MessageText`.
class_name ChatMessageBubble
extends MarginContainer

var text := ""
var own := false
var status := ""
var timestamp := ""
var delivery := ""
var is_group_end := true
var on_retry := Callable()
var content_widget: Control
var _row: HBoxContainer
var _surface: BubbleSurface
var _flow: HFlowContainer
var _meta_width := 0.0
var _max_width := 320.0
var _content_width := 0.0


class BubbleSurface:
	extends PanelContainer
	var own := false
	var is_group_end := true

	## Creates the aligned bubble row, BubbleSurface painter child and the content HFlow container; schedules Flutter-like inline wrapping.
	func _init(is_own: bool, group_end: bool):
		own = is_own
		is_group_end = group_end
		var edges := StyleBoxEmpty.new()
		edges.content_margin_left = (
			PawmateSpace.MEDIUM
			+ (0.0 if own else (PawmateSpace.CHAT_BUBBLE_TAIL if is_group_end else 0.0))
		)
		edges.content_margin_right = (
			PawmateSpace.MEDIUM + (PawmateSpace.CHAT_BUBBLE_TAIL if own and is_group_end else 0.0)
		)
		edges.content_margin_top = PawmateSpace.CHAT_BUBBLE_VERTICAL_PADDING
		edges.content_margin_bottom = PawmateSpace.CHAT_BUBBLE_VERTICAL_PADDING
		add_theme_stylebox_override("panel", edges)
		resized.connect(queue_redraw)

	## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
	func _quad(a: Vector2, control: Vector2, b: Vector2, out: PackedVector2Array):
		for step in range(1, 13):
			var t := step / 12.0
			out.append(a.lerp(control, t).lerp(control.lerp(b, t), t))

	## Computes Flutter's canonical left-facing bubble path then mirrors it for own messages.
	func _outline() -> PackedVector2Array:
		var width := maxf(size.x, 2.0)
		var height := maxf(size.y, 2.0)
		var tail := PawmateSpace.CHAT_BUBBLE_TAIL if is_group_end else 0.0
		var left := tail + 1.0
		var right := width - 1.0
		var bottom := height - 1.0
		var r1 := clampf(PawmateSpace.CHAT_BUBBLE_RADIUS, 0.0, (height - 2.0) / 2.0)
		var r3 := PawmateSpace.CHAT_BUBBLE_JOINED_RADIUS
		var points := PackedVector2Array()
		points.append(Vector2(left + r1, 1))
		points.append(Vector2(right - r1, 1))
		_quad(Vector2(right - r1, 1), Vector2(right, 1), Vector2(right, 1 + r1), points)
		points.append(Vector2(right, bottom - r1))
		_quad(
			Vector2(right, bottom - r1), Vector2(right, bottom), Vector2(right - r1, bottom), points
		)
		points.append(Vector2(left + r3, bottom))
		if is_group_end:
			_quad(Vector2(left + r3, bottom), Vector2(left, bottom), Vector2(1, bottom), points)
			_quad(Vector2(1, bottom), Vector2(left, bottom - 3), Vector2(left, bottom - 10), points)
		else:
			_quad(
				Vector2(left + r3, bottom),
				Vector2(left, bottom),
				Vector2(left, bottom - r3),
				points
			)
			points.append(Vector2(left, bottom))
		points.append(Vector2(left, 1 + r1))
		_quad(Vector2(left, 1 + r1), Vector2(left, 1), Vector2(left + r1, 1), points)
		if own:
			for index in points.size():
				points[index].x = width - points[index].x
		if points[0].distance_to(points[points.size() - 1]) > 0.01:
			points.append(points[0])
		return points

	## Paints the deterministic seeded crayon artwork; geometry never depends on frame time.
	func _draw():
		if size.x <= 2 or size.y <= 2:
			return
		var outline := _outline()
		draw_colored_polygon(outline, PawmateColors.ROSE_PAPER if own else PawmateColors.CARD)
		var strokes := CrayonStrokes.new(self, 3301 + (17 if own else 0))
		strokes.stroke_paths([outline], PawmateColors.SOFT_BROWN, 1.7)


## Creates the aligned bubble row, BubbleSurface painter child and the content HFlow container; schedules Flutter-like inline wrapping.
func _init(
	text_value := "",
	is_own := false,
	status_value := "",
	time := "",
	delivery_value := "",
	group_end := true,
	retry := Callable(),
	content: Control = null
):
	text = text_value
	own = is_own
	status = status_value
	timestamp = _format_time(time)
	delivery = delivery_value
	is_group_end = group_end
	on_retry = retry
	content_widget = content
	add_theme_constant_override("margin_top", int(PawmateSpace.CHAT_BUBBLE_GAP))
	add_theme_constant_override("margin_bottom", int(PawmateSpace.CHAT_BUBBLE_GAP))
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_END if own else BoxContainer.ALIGNMENT_BEGIN
	_row.add_theme_constant_override("separation", 0)
	add_child(_row)
	_surface = BubbleSurface.new(own, is_group_end)
	_surface.size_flags_horizontal = Control.SIZE_SHRINK_END if own else Control.SIZE_SHRINK_BEGIN
	_surface.mouse_filter = Control.MOUSE_FILTER_PASS
	_row.add_child(_surface)
	_flow = HFlowContainer.new()
	_flow.add_theme_constant_override("h_separation", 0)
	_flow.add_theme_constant_override("v_separation", 0)
	_surface.add_child(_flow)
	resized.connect(_rebuild)
	if on_retry.is_valid():
		_surface.mouse_filter = Control.MOUSE_FILTER_STOP
		_surface.tooltip_text = status
		_surface.gui_input.connect(_on_surface_input)
	call_deferred("_rebuild")


## Formats server timestamps as the Flutter bubble's `h:mm am/pm` label.
static func _format_time(raw: String) -> String:
	if raw.length() < 16:
		return ""
	var hour := int(raw.substr(11, 2))
	var minute := int(raw.substr(14, 2))
	var hour12 := hour % 12
	if hour12 == 0:
		hour12 = 12
	return "%d:%02d %s" % [hour12, minute, "am" if hour < 12 else "pm"]


## Invokes the failed-message retry callback when the bubble is tapped.
func _on_surface_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if on_retry.is_valid():
			on_retry.call()


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _parent_width() -> float:
	var parent := get_parent()
	if parent is Control and parent.size.x > 1:
		return parent.size.x
	return maxf(1.0, get_viewport_rect().size.x - 32.0)


## Splits the final word/grapheme beside metadata like Flutter's WidgetSpan and sizes the bubble to min(natural, 96% parent width).
func _rebuild():
	if not is_inside_tree():
		return
	for child in _flow.get_children():
		_flow.remove_child(child)
		child.queue_free()
	_max_width = _parent_width() * PawmateSpace.CHAT_BUBBLE_WIDTH_FRACTION
	var tail_padding := PawmateSpace.CHAT_BUBBLE_TAIL if is_group_end else 0.0
	var h_padding := PawmateSpace.MEDIUM * 2.0 + tail_padding
	var content_max := maxf(40.0, _max_width - h_padding)
	var body_font := PawmateTheme.font(400)
	var body_width := body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var space_width := body_font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var suffix_text := ""
	var prefix_text := text
	var whitespace := RegEx.new()
	whitespace.compile("\\s+")
	var matches := whitespace.search_all(text)
	var split := 0
	if matches.size() > 0:
		split = matches[matches.size() - 1].get_end()
	suffix_text = text.substr(split)
	prefix_text = text.substr(0, split)
	var metadata_width := _measure_metadata()
	if suffix_text.is_empty():
		suffix_text = ""
	var suffix_width := body_font.get_string_size(suffix_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	if suffix_width + metadata_width + 6.0 > content_max and not text.is_empty():
		suffix_text = text.substr(text.length() - 1)
		prefix_text = text.substr(0, text.length() - 1)
		suffix_width = body_font.get_string_size(suffix_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var natural := h_padding + minf(content_max, body_width + 6.0 + metadata_width)
	if content_widget:
		natural = maxf(natural, content_widget.get_combined_minimum_size().x + h_padding)
		natural = minf(natural, _max_width)
	_surface.custom_minimum_size.x = ceilf(natural)
	var inner_width := _surface.custom_minimum_size.x - h_padding
	_flow.custom_minimum_size.x = maxf(20.0, inner_width)
	for token in _tokenize(prefix_text):
		_flow.add_child(_body_label(token))
	if not suffix_text.is_empty():
		_flow.add_child(_body_label(suffix_text))
	if not timestamp.is_empty() or (own and not delivery.is_empty()):
		var gap := Control.new()
		gap.custom_minimum_size.x = 6
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flow.add_child(gap)
		var meta := HBoxContainer.new()
		meta.add_theme_constant_override("separation", 4)
		meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meta.custom_minimum_size.y = 19
		meta.alignment = BoxContainer.ALIGNMENT_BEGIN
		if not timestamp.is_empty():
			var clock := Label.new()
			clock.text = timestamp
			clock.add_theme_font_override("font", PawmateTheme.font(400))
			clock.add_theme_font_size_override("font_size", 11)
			clock.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
			clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			meta.add_child(clock)
		if own and not delivery.is_empty():
			var icon := MessageStatusIcon.new(delivery)
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			meta.add_child(icon)
		_flow.add_child(meta)
	if content_widget and is_instance_valid(content_widget):
		_flow.add_child(content_widget)
		if content_widget.get_parent() != _flow:
			_flow.move_child(content_widget, 0)


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _measure_metadata() -> float:
	var width := 0.0
	if not timestamp.is_empty():
		width += (
			PawmateTheme.font(400).get_string_size(timestamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		)
	if own and not delivery.is_empty():
		width += 4.0 + (22.0 if delivery == "read" else 16.0)
	return width


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _body_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", PawmateTheme.font(400))
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", PawmateColors.INK)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## Splits text into wrapping tokens (whitespace-bearing Latin words and single CJK glyphs) for the inline flow layout.
func _tokenize(value: String) -> Array[String]:
	var tokens: Array[String] = []
	var word := ""
	for index in value.length():
		var ch := value.substr(index, 1)
		var code := ch.unicode_at(0)
		var is_cjk := code >= 0x2E80
		var is_space := ch.strip_edges().is_empty()
		if is_cjk:
			if not word.is_empty():
				tokens.append(word)
				word = ""
			tokens.append(ch)
		elif is_space:
			word += ch
			if index + 1 < value.length():
				var next_code := value.substr(index + 1, 1).unicode_at(0)
				if next_code >= 0x2E80:
					tokens.append(word)
					word = ""
		else:
			word += ch
	if not word.is_empty():
		tokens.append(word)
	return tokens
