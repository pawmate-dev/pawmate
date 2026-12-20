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
	header.add_child(ClayButton.new("‹", show_month.bind(-1), false))
	var title := Label.new()
	title.text = "%04d-%02d" % [cursor.year, month]
	title.add_theme_color_override("font_color", PawmateColors.INK)
	header.add_child(title)
	header.add_child(ClayButton.new("›", show_month.bind(1), false))
	header.get_child(0).accessibility_name = strings.t("prevMonth")
	header.get_child(2).accessibility_name = strings.t("nextMonth")
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 0)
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
		var button := ClayButton.new(
			str(i + 1) + ("•" if marked.has(day) else ""), selected.emit.bind(day), marked.has(day)
		)
		button.accessibility_name = day
		button.custom_minimum_size = Vector2(44, 44)
		grid.add_child(button)
