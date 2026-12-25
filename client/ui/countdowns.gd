## Local civil dates stay fixed when the device changes time zones or DST.
extends ClayScaffold

## Only the add form owns editable fields. The list refreshes at local midnight.
var host
var strings: AppLocalizations
var column := VBoxContainer.new()
var event_field: ClayTextField
var date_field: ClayButton
var date_error: Label
var target := ""
var today := ""
var confirming := -1
var original := {}


## Use the island modal stack so Back discards an unfinished entry.
func _init(app, adding := false, entry: Dictionary = {}):
	original = entry
	host = app
	strings = app.l10n
	var caption := strings.t("newDay" if adding else "countdowns")
	if not original.is_empty():
		caption = strings.t("dayEdit")
	super(caption, ClayScaffold.scroll_body(column, [8, 0, 8, 16]), [], app.close_modal)
	column.add_theme_constant_override("separation", 12)
	if adding:
		build_form()
	else:
		host.state.days_changed.connect(sync_list)
		host.state.connection.connect(sync_list)
		refresh_date()
		var timer := Timer.new()
		timer.wait_time = 1.0
		timer.autostart = true
		timer.timeout.connect(refresh_date)
		add_child(timer)


## Reject normalized overflow dates without passing invalid months to Time.
static func valid_date(value: String) -> bool:
	if not value.match("????-??-??"):
		return false
	var year := value.left(4).to_int()
	var month := value.substr(5, 2).to_int()
	var day := value.right(2).to_int()
	if year < 1 or month < 1 or month > 12 or day < 1 or day > 31:
		return false
	var first := Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": 1})
	return Time.get_date_string_from_unix_time(first + (day - 1) * 86400) == value


## Compare two date-only values at UTC midnight, independent of local clock time.
static func days_until(target: String, current: String) -> int:
	var end := Time.get_unix_time_from_datetime_string(target)
	var start := Time.get_unix_time_from_datetime_string(current)
	return roundi((end - start) / 86400.0)


## The date button opens a separate draft without rebuilding the event field.
func build_form():
	event_field = ClayTextField.new(strings.t("dayName"))
	event_field.edit.max_length = 80
	column.add_child(event_field)
	event_field.text = original.get("event", "")
	date_field = ClayButton.new(strings.t("dayTarget"), open_picker, false)
	column.add_child(date_field)
	date_error = Label.new()
	date_error.text = strings.t("dayInvalid")
	date_error.add_theme_color_override("font_color", PawmateColors.ERROR)
	date_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	date_error.hide()
	column.add_child(date_error)
	if original.has("date"):
		choose_day(original.date)
	if original.is_empty() and not host.state.paired_days():
		line(column, strings.t("dayAfterPairing"))
	column.add_child(ClayButton.new(strings.t("build_save"), submit, true, "check"))


## Use the existing dialog slot so Android Back cancels only the wheel selection.
func open_picker():
	if is_instance_valid(host.dialog):
		return
	event_field.edit.release_focus()
	host.dialog = preload("res://ui/date_picker.gd").new(self)
	host.canvas.add_child(host.dialog)


## Only a confirmed selection replaces the form's date.
func choose_day(value: String):
	target = value
	date_field.set_label(strings.t("dayTarget") + "   " + target)
	date_error.hide()


## Validate before changing the list, keeping both fields on failure.
func submit():
	var event := event_field.text.strip_edges()
	var valid := valid_date(target)
	var name_error := ""
	if event.is_empty():
		name_error = strings.t("dayMissing")
	elif RegEx.create_from_string("[\\x00-\\x1F\\x7F-\\x9F]").search(event):
		name_error = strings.t("dayInvalidName")
	event_field.set_error(name_error)
	date_error.visible = not valid
	if not name_error.is_empty() or not valid:
		return
	store(original, event, target)
	host.close_modal()


## Warn explicitly when edits cannot survive a restart.
func store(item: Dictionary, event: String, date: String, share := false):
	if not host.state.change_day(item, event, date, share):
		host.notify(strings.t("dayTemporary"))


## Remote reordering invalidates any open deletion confirmation.
func sync_list():
	confirm(-1)


## Publishing a previously private record requires an explicit action.
func share_day(item: Dictionary):
	store(item, item.event, item.date, true)
	sync_list()


## Avoid rebuilding controls and losing focus on ordinary timer ticks.
func refresh_date():
	var current := Time.get_date_string_from_system()
	if current != today:
		today = current
		render_list()


## Long names wrap independently of the date and the action button.
func line(parent: Control, value: String, prominent := false):
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", PawmateColors.INK)
	if prominent:
		label.add_theme_font_override("font", PawmateTheme.font(700))
		label.add_theme_font_size_override("font_size", 22)
	parent.add_child(label)


## Show direction in words as well as color, including an explicit today state.
func render_list():
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	column.add_child(ClayButton.new(strings.t("newDay"), host.add_countdown, true, "add"))
	var events: Array = host.state.countdowns()
	if host.state.paired_days():
		var key := "dayShared"
		if host.state.days_failed or not host.state.online or host.state.api.revoked:
			key = "dayUnavailable"
		elif not host.state.data.get("day_queue", []).is_empty():
			key = "dayPending"
		line(column, strings.t(key))
	if events.is_empty():
		line(column, strings.t("dayEmpty"))
	for i in events.size():
		var item: Dictionary = events[i]
		var delta := days_until(item.date, today)
		var tint := PawmateColors.SUN_PAPER
		var status := strings.t("dayToday")
		if delta != 0:
			tint = PawmateColors.MINT_PAPER if delta > 0 else PawmateColors.ROSE_PAPER
			var key := "dayFuture" if delta > 0 else "dayPast"
			if absi(delta) == 1:
				key += "One"
			status = strings.format(key, {"n": absi(delta)})
		var card := ClayCard.new(tint, 16)
		column.add_child(card)
		var details := VBoxContainer.new()
		card.add_child(details)
		var row := HBoxContainer.new()
		details.add_child(row)
		line(row, item.event)
		var edit := strings.format("dayEditName", {"name": item.event})
		var action: Callable = host.add_countdown.bind(item)
		row.add_child(ClayIconButton.new(edit, MaterialIcon.create("edit"), action))
		var caption := strings.format("dayRemove", {"name": item.event})
		row.add_child(ClayIconButton.new(caption, MaterialIcon.create("delete"), confirm.bind(i)))
		line(details, status, true)
		line(details, item.date)
		if not item.has("id") and not item.has("pending_id"):
			var key := "dayShare" if host.state.paired_days() else "dayQueueShare"
			var share := ClayButton.new(strings.t(key), share_day.bind(item), false)
			details.add_child(share)
		if confirming == i:
			details.add_child(ClayButton.new(strings.t("dayConfirm"), remove_day.bind(item)))
			details.add_child(ClayButton.new(strings.t("cancel"), confirm.bind(-1), false))


## Show confirmation inside the affected card so duplicate names are unambiguous.
func confirm(index: int):
	confirming = index
	render_list()


## Remove only the confirmed entry, even when dates coincide.
func remove_day(item: Dictionary):
	store(item, "", "")
	confirm(-1)
