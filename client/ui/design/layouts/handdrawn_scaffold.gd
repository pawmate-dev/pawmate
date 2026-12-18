## Port of Flutter `HanddrawnScaffold`: paper AppBar + SafeArea page body.
class_name HanddrawnScaffold
extends VBoxContainer

var title := ""
var body: Control
var actions: Array[Control] = []
var on_back := Callable()


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(
	title_value := "",
	body_value: Control = null,
	action_nodes: Array = [],
	back_action: Callable = Callable()
):
	title = title_value
	body = body_value
	actions.assign(action_nodes)
	on_back = back_action
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	var bar := HBoxContainer.new()
	bar.custom_minimum_size.y = 56
	bar.add_theme_constant_override("separation", 0)
	bar.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(bar)
	if back_action.is_valid():
		var back := CrayonIconButton.new("", MaterialIcon.create("arrow_back", 24.0), back_action)
		back.custom_minimum_size = Vector2(56, 56)
		bar.add_child(back)
	if not title.is_empty():
		var title_label := Label.new()
		title_label.text = title
		title_label.add_theme_font_override("font", PawmateTheme.font(700))
		title_label.add_theme_font_size_override("font_size", 22)
		title_label.add_theme_color_override("font_color", PawmateColors.INK)
		title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		title_label.clip_text = true
		bar.add_child(title_label)
	else:
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(spacer)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 0)
	right.alignment = BoxContainer.ALIGNMENT_END
	bar.add_child(right)
	for action in actions:
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right.add_child(action)
	if body:
		add_child(body)


## Helper equivalent to SafeArea + SingleChildScrollView(contentPadding).
static func scroll_body(content: Control, padding: Array = [24, 0, 24, 0]) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", int(padding[0]))
	margin.add_theme_constant_override("margin_top", int(padding[1]))
	margin.add_theme_constant_override("margin_right", int(padding[2]))
	margin.add_theme_constant_override("margin_bottom", int(padding[3]))
	scroll.add_child(margin)
	margin.add_child(content)
	return scroll
