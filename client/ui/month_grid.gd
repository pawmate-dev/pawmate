## Reusable civil calendar. UTC arithmetic avoids daylight-saving skips.
## Flat arrow controls, seven equal columns and a capped width keep the grid
## centred on tablets and inside the panel on narrow phones.
extends VBoxContainer
signal selected(day: String)
const MAX_WIDTH := 364.
const CELL_HEIGHT := 44.
var cursor := Time.get_date_dict_from_system()
var marked: Dictionary
var strings: AppLocalizations
var body: VBoxContainer


func _init(locale: AppLocalizations, days: Dictionary):
	strings = locale
	marked = days
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	resized.connect(_fit)
	show_month(0)


func _fit():
	if is_instance_valid(body):
		body.custom_minimum_size.x = minf(maxf(size.x, 1.), MAX_WIDTH)


func show_month(offset: int):
	body = null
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
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_theme_constant_override("separation", 8)
	add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var previous := ClayIconButton.new(
		strings.t("prevMonth"), MaterialIcon.create("chevron_left", 26.0), show_month.bind(-1)
	)
	previous.name = "PreviousMonth"
	header.add_child(previous)
	var title := Label.new()
	title.text = "%04d-%02d" % [cursor.year, month]
	title.add_theme_color_override("font_color", PawmateColors.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	var next := ClayIconButton.new(
		strings.t("nextMonth"), MaterialIcon.create("chevron_right", 26.0), show_month.bind(1)
	)
	next.name = "NextMonth"
	header.add_child(next)
	var grid := GridContainer.new()
	grid.name = "MonthGrid"
	grid.columns = 7
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 4)
	body.add_child(grid)
	for day in strings.t("weekdays").split(" "):
		var label := Label.new()
		label.text = day
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
		grid.add_child(label)
	var first := Time.get_unix_time_from_datetime_dict(cursor)
	for i in Time.get_date_dict_from_unix_time(first).weekday:
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad.custom_minimum_size.y = CELL_HEIGHT
		grid.add_child(pad)
	for i in 31:
		var day := Time.get_date_string_from_unix_time(first + i * 86400)
		if not day.begins_with(title.text):
			break
		var button := ClayButton.new(str(i + 1), selected.emit.bind(day), false)
		button.accessibility_name = day
		button.custom_minimum_size = Vector2(0, CELL_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fill: Color = PawmateColors.MINT if marked.has(day) else PawmateColors.WELL
		for state in ["normal", "hover", "pressed"]:
			var shade := fill
			if state == "hover":
				shade = fill.lightened(.05)
			elif state == "pressed":
				shade = fill.darkened(.05)
			var style := PawmateColors.surface(shade, 7, 0)
			if day == Time.get_date_string_from_system():
				style.border_color = PawmateColors.FOCUS
				style.set_border_width_all(2)
			button.add_theme_stylebox_override(state, style)
		grid.add_child(button)
	while grid.get_child_count() < 42:
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(0, CELL_HEIGHT)
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.add_theme_stylebox_override(
			"panel", PawmateColors.surface(Color(PawmateColors.WELL, .45), 7, 0)
		)
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(empty)
	_fit()
