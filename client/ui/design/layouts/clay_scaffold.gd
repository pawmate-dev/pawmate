## Shared modal header, back navigation and scrollable page body.
class_name ClayScaffold
extends VBoxContainer

var title := ""
var heading: Label
var body: Control
var actions: Array[Control] = []
var back: ClayIconButton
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
		back = ClayIconButton.new("", MaterialIcon.create("arrow_back", 24.0), back_action)
		back.custom_minimum_size = Vector2(56, 56)
		bar.add_child(back)
	if not title.is_empty():
		var title_label := Label.new()
		heading = title_label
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


## Update the existing header when a modal stays mounted across pages.
func set_title(value: String):
	title = value
	if heading:
		heading.text = value


## Helper equivalent to SafeArea + SingleChildScrollView(contentPadding).
static func scroll_body(content: Control, padding: Array = [24, 0, 24, 0]) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# A slim cocoa thumb keeps the scroller visible without competing with the cards.
	var bar := scroll.get_v_scroll_bar()
	var rail := StyleBoxEmpty.new()
	rail.content_margin_left = 4
	bar.add_theme_stylebox_override("scroll", rail)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var thumb := PawmateColors.surface(Color(PawmateColors.SOFT_BROWN, .35), 2, 0)
		thumb.content_margin_left = 4
		bar.add_theme_stylebox_override(state, thumb)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", int(padding[0]))
	margin.add_theme_constant_override("margin_top", int(padding[1]))
	margin.add_theme_constant_override("margin_right", int(padding[2]))
	margin.add_theme_constant_override("margin_bottom", int(padding[3]))
	scroll.add_child(margin)
	allow_scroll(content, scroll)
	margin.add_child(content)
	return scroll


## The owner provides the active locale whenever a page is mounted.
func label_back(label: String):
	if back:
		back.accessibility_name = label
		back.tooltip_text = label


## Buttons keep clicks and keyboard focus. Vertical drags must also reach
## the scroll view so it can cancel a pending button release. Observe future
## children as well, including downloaded attachments and refreshed devices.
static func allow_scroll(node: Node, scroll: ScrollContainer):
	if node is ScrollContainer or node is ScrollBar:
		return
	if node is Control and node.mouse_filter == Control.MOUSE_FILTER_STOP:
		node.mouse_filter = Control.MOUSE_FILTER_PASS
	var visit := allow_scroll.bind(scroll)
	if not node.child_entered_tree.is_connected(visit):
		node.child_entered_tree.connect(visit)
		if node is LineEdit or node is RichTextLabel:
			node.gui_input.connect(text_drag.bind(scroll, {"delta": Vector2.ZERO}))
		if node.is_inside_tree():
			for child in node.get_children():
				allow_scroll(child, scroll)


## Native selection consumes mouse motion even with PASS. Only claim
## vertical touch gestures, leaving horizontal caret selection intact.
static func text_drag(event: InputEvent, scroll: ScrollContainer, gesture: Dictionary):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		gesture.delta = Vector2.ZERO
		gesture.start = scroll.scroll_vertical
	elif (
		event is InputEventMouseMotion
		and event.button_mask & MOUSE_BUTTON_MASK_LEFT
		and gesture.has("start")
	):
		gesture.delta += event.relative
		var offset: Vector2 = gesture.delta
		if absf(offset.y) > maxf(8, absf(offset.x)):
			scroll.scroll_vertical = gesture.start - roundi(offset.y)
