## Port of Flutter `ClayActionCard` with native button focus/activation.
class_name ClayActionCard
extends PanelContainer

var label := ""
var description := ""
var on_pressed: Callable
var color := PawmateColors.CARD
var hit: Button


## Composes illustration, 12px gap, 16px bold label, 8px gap, 14px description and a full-card focusable transparent Button.
func _init(
	label_text: String,
	description_text: String,
	illustration: Control,
	card_color: Color,
	action: Callable
):
	label = label_text
	description = description_text
	color = card_color
	on_pressed = action
	add_theme_stylebox_override("panel", ClayCard.stylebox(color, 0))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var content := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		content.add_theme_constant_override("margin_" + edge, int(PawmateSpace.LARGE))
	add_child(content)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	content.add_child(column)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(illustration)
	column.add_child(center)
	var gap1 := Control.new()
	gap1.custom_minimum_size.y = PawmateSpace.MEDIUM
	column.add_child(gap1)
	var title := Label.new()
	title.text = label
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(title)
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = PawmateSpace.SMALL
	column.add_child(gap2)
	var body := Label.new()
	body.text = description
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", PawmateColors.INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_hit_ignore(column)
	hit = Button.new()
	# Let ScrollContainer claim a vertical drag and cancel the pending tap.
	mouse_filter = Control.MOUSE_FILTER_PASS
	hit.mouse_filter = Control.MOUSE_FILTER_PASS
	hit.flat = true
	hit.focus_mode = Control.FOCUS_ALL
	hit.accessibility_name = label
	hit.tooltip_text = description
	for state in ["normal", "hover", "pressed"]:
		hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(PawmateColors.LAVENDER, 65.0 / 255.0)
	focus.set_corner_radius_all(16)
	hit.add_theme_stylebox_override("focus", focus)
	hit.pressed.connect(
		func():
			if on_pressed.is_valid():
				on_pressed.call()
	)
	add_child(hit)
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Makes decorative children ignore mouse input so the whole-card button remains clickable.
static func _hit_ignore(node: Node):
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_hit_ignore(child)
