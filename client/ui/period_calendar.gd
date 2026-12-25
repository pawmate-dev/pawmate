## A paired month view. Civil dates are independent of time zones and DST.
extends ClayScaffold

const PERIOD_DAYS := 7

var state
var strings: AppLocalizations
var month: int
var column := VBoxContainer.new()
var month_heading := Label.new()
var grid := GridContainer.new()
var summary := Label.new()
var storage := Label.new()
var previous: ClayButton
var next: ClayButton
var share: ClayButton
var marked_dates := {}
## Each highlighted cell points back to the single synchronized start date.
var covered := {}
var ranges := PackedStringArray()
var cells := {}
var hint := Label.new()


## An absolute month index keeps December and January navigation symmetric.
func _init(app):
	state = app.state
	strings = app.l10n
	super(
		strings.t("periodCalendar"),
		ClayScaffold.scroll_body(column, [0, 0, 0, 12]),
		[],
		app.close_modal
	)
	column.add_theme_constant_override("separation", 12)
	var nav := HBoxContainer.new()
	column.add_child(nav)
	previous = arrow("‹", "periodPrevious", -1)
	next = arrow("›", "periodNext", 1)
	nav.add_child(previous)
	month_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	month_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	month_heading.add_theme_font_size_override("font_size", 20)
	month_heading.add_theme_color_override("font_color", PawmateColors.INK)
	nav.add_child(month_heading)
	nav.add_child(next)
	column.add_child(hint)
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 3)
	column.add_child(grid)
	column.add_child(summary)
	column.add_child(storage)
	share = ClayButton.new(strings.t("periodImport"), state.share_local_periods, false)
	column.add_child(share)
	state.periods_changed.connect(refresh)
	state.connection.connect(refresh)
	for label in [hint, summary, storage]:
		label.add_theme_color_override("font_color", PawmateColors.INK)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	storage.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	var today := Time.get_date_dict_from_system()
	month = today.year * 12 + today.month - 1
	show_month(0)
	state.sync_periods()


## Give the compact navigation arrows spoken names in the current language.
func arrow(symbol: String, key: String, step: int) -> ClayButton:
	var button := ClayButton.new(symbol, show_month.bind(step), false)
	button.custom_minimum_size = Vector2(48, 48)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.accessibility_name = strings.t(key)
	button.tooltip_text = button.accessibility_name
	return button


## Use UTC only for arithmetic on midnight dates, never to derive local today.
func show_month(step: int):
	month += step
	previous.set_enabled(month > 12)
	next.set_enabled(month < 119999)
	month_heading.text = "%04d-%02d" % [floori(month / 12.0), month % 12 + 1]
	cells.clear()
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for weekday in strings.t("periodDays").split(" "):
		var label := Label.new()
		label.text = weekday
		label.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
	var first := Time.get_unix_time_from_datetime_string(month_heading.text + "-01")
	for blank in (Time.get_date_dict_from_unix_time(first).weekday + 6) % 7:
		grid.add_child(Control.new())
	for index in 31:
		var date := Time.get_date_string_from_unix_time(first + index * 86400)
		if not date.begins_with(month_heading.text + "-"):
			break
		var button := ClayButton.new("", Callable(), false)
		button.custom_minimum_size = Vector2(44, 44)
		button.pressed.connect(toggle_date.bind(date))
		grid.add_child(button)
		cells[date] = button
	refresh()


## A tap anywhere in a marked interval removes its start, never adds a second start.
func toggle_date(date: String):
	state.toggle_period(covered.get(date, date))


## Derive seven inclusive days from civil midnights. Include starts from the
## preceding month and let the latest start own any overlapping dates.
func expand_periods():
	covered.clear()
	ranges.clear()
	var starts := marked_dates.keys()
	starts.sort()
	var first := Time.get_unix_time_from_datetime_string(month_heading.text + "-01")
	for start in starts:
		var stamp := Time.get_unix_time_from_datetime_string(start)
		var finish := stamp + (PERIOD_DAYS - 1) * 86400
		if finish < first or start > month_heading.text + "-31":
			continue
		var last := Time.get_date_string_from_unix_time(finish)
		ranges.append(start.substr(5) + " – " + last.substr(5))
		for offset in PERIOD_DAYS:
			covered[Time.get_date_string_from_unix_time(stamp + offset * 86400)] = start


## Update in place to retain keyboard focus when either partner edits a date.
func refresh():
	marked_dates = state.visible_periods()
	expand_periods()
	for date in cells:
		decorate(date, cells[date])
	hint.text = strings.t("periodPairHint" if state.paired_days() else "periodHint")
	share.visible = (
		state.paired_days()
		and not state.period_starts.is_empty()
		and not state.data.get("period_imported", false)
	)
	update_summary()


## A check distinguishes the first day from the dots on the remaining six.
func decorate(date: String, button: ClayButton):
	var start := marked_dates.has(date)
	button.primary = covered.has(date)
	var prefix := ""
	var description := ""
	if button.primary:
		button._apply_style(PawmateColors.PERIOD_RED, PawmateColors.CARD)
		prefix = "✓" if start else "•"
		description = strings.t("periodMarked" if start else "periodDay")
	else:
		button._apply_style()
	button.set_label(prefix + str(date.right(2).to_int()))
	button.accessibility_name = (date + " " + description).strip_edges()
	button.tooltip_text = button.accessibility_name


## Multiple starts can fall in one month. Never silently replace a prior mark.
func update_summary():
	summary.text = strings.t("periodEmpty")
	if not ranges.is_empty():
		summary.text = strings.t("periodDay") + "  " + " · ".join(ranges)
	storage.text = strings.t(state.period_status())
