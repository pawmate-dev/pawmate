## Port of Flutter `CrayonNavigationBar` and its destination button.
## The 3D room keeps the bar hidden per product requirements, but the component
## stays available with the same hierarchy for pages that need tab navigation.
class_name CrayonNavigationBar
extends PanelContainer

var selected_index := 0
var unread_count := 0
var _row: HBoxContainer


class Destination:
	extends Button
	var symbol := "chat"
	var selected := false
	var unread := 0
	var _icon: NavigationDoodleIcon
	var badge_panel: PanelContainer

	## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
	func _init(
		symbol_value: String, label: String, is_selected: bool, unread_value: int, action: Callable
	):
		symbol = symbol_value
		selected = is_selected
		unread = unread_value
		accessibility_name = label
		tooltip_text = label
		custom_minimum_size = Vector2(64, 64)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		flat = true
		focus_mode = Control.FOCUS_ALL
		for state in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		if action.is_valid():
			pressed.connect(action)
		var center := CenterContainer.new()
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var stack := Control.new()
		stack.custom_minimum_size = Vector2(48, 48)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(stack)
		_icon = NavigationDoodleIcon.new(symbol, is_selected, false, 48.0)
		stack.add_child(_icon)
		if unread > 0:
			badge_panel = PanelContainer.new()
			var style := StyleBoxFlat.new()
			style.bg_color = PawmateColors.INK
			style.set_corner_radius_all(10)
			style.content_margin_left = 5
			style.content_margin_right = 5
			style.content_margin_top = 1
			style.content_margin_bottom = 1
			badge_panel.add_theme_stylebox_override("panel", style)
			badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stack.add_child(badge_panel)
			badge_panel.position = Vector2(30, -2)
			var count := Label.new()
			count.text = "99+" if unread > 99 else str(unread)
			count.add_theme_font_override("font", PawmateTheme.font(500))
			count.add_theme_font_size_override("font_size", 11)
			count.add_theme_color_override("font_color", PawmateColors.PAPER)
			count.autowrap_mode = TextServer.AUTOWRAP_OFF
			badge_panel.add_child(count)


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(
	index := 0,
	on_selected: Callable = Callable(),
	chat_label := "",
	games_label := "",
	life_label := "",
	unread := 0
):
	selected_index = index
	unread_count = unread
	var style := StyleBoxFlat.new()
	style.bg_color = PawmateColors.PAPER
	style.content_margin_left = PawmateSpace.LARGE
	style.content_margin_right = PawmateSpace.LARGE
	style.content_margin_top = PawmateSpace.SMALL
	style.content_margin_bottom = PawmateSpace.SMALL
	add_theme_stylebox_override("panel", style)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 0)
	add_child(_row)
	var labels := {"chat": chat_label, "games": games_label, "life": life_label}
	var index_value := 0
	for symbol in ["chat", "games", "life"]:
		var button := Destination.new(
			symbol,
			labels[symbol],
			index_value == selected_index,
			unread if symbol == "chat" else 0,
			func():
				if on_selected.is_valid():
					on_selected.call(index_value)
		)
		_row.add_child(button)
		index_value += 1
