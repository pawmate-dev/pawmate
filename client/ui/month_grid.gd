## Reusable civil calendar. UTC arithmetic avoids daylight-saving skips.
## Seven 44px columns may scroll horizontally on small portrait screens.
extends VBoxContainer
signal selected(day: String)
var cursor := Time.get_date_dict_from_system()
var marked: Dictionary
var strings: AppLocalizations


func _init(locale: AppLocalizations, days: Dictionary):
	strings = locale
	marked = days
	show_month(0)


func show_month(offset: int):
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var month: int = cursor.month + offset
	if month == 13:
		cursor.year += 1
		month = 1
	if month == 0:
		cursor.year -= 1
		month = 12
	cursor.month = month
	cursor.day = 1
	var header := HBoxContainer.new()
	add_child(header)
	var previous := ClayButton.new("‹", show_month.bind(-1), false)
	previous.custom_minimum_size = Vector2(44, 44)
	previous.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	header.add_child(previous)
	var title := Label.new()
	title.text = "%04d-%02d" % [cursor.year, month]
	title.add_theme_color_override("font_color", PawmateColors.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	var next := ClayButton.new("›", show_month.bind(1), false)
	next.custom_minimum_size = Vector2(44, 44)
	next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	header.add_child(next)
	header.get_child(0).accessibility_name = strings.t("prevMonth")
	header.get_child(2).accessibility_name = strings.t("nextMonth")
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 3)
	scroll.add_child(grid)
	ClayScaffold.allow_scroll(grid, scroll)
	for day in strings.t("weekdays").split(" "):
		var label := Label.new()
		label.text = day
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", PawmateColors.INK)
		grid.add_child(label)
	var first := Time.get_unix_time_from_datetime_dict(cursor)
	for i in Time.get_date_dict_from_unix_time(first).weekday:
		grid.add_child(Control.new())
	for i in 31:
		var day := Time.get_date_string_from_unix_time(first + i * 86400)
		if not day.begins_with(title.text):
			break
		var button := ClayButton.new(str(i + 1), selected.emit.bind(day), marked.has(day))
		button.accessibility_name = day
		button.custom_minimum_size = Vector2(44, 44)
		for state in ["normal", "hover", "pressed"]:
			var style := PawmateColors.surface(
				PawmateColors.MINT if marked.has(day) else PawmateColors.WELL,
				7,
				1,
				not marked.has(day)
			)
			if day == Time.get_date_string_from_system():
				style.border_color = PawmateColors.FOCUS
				style.set_border_width_all(2)
			button.add_theme_stylebox_override(state, style)
		grid.add_child(button)
	for i in range(grid.get_child_count() - 7, 42):
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(44, 44)
		empty.add_theme_stylebox_override(
			"panel", PawmateColors.surface(Color(PawmateColors.WELL, .45), 7, 0)
		)
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(empty)
