## A temporary calendar selection over the untouched countdown form.
extends ClayPopup

const Wheel = preload("res://ui/date_wheel.gd")

## Only confirm publishes the draft. Back and scrim dismissal discard it.
var host
var form
var year: Wheel
var month: Wheel
var day: Wheel


## Initialize from the saved target or the device's local date for a new event.
func _init(page):
	form = page
	host = page.host
	super(host.trigger, host.reduced_motion)
	theme = host.screen.theme
	z_index = 40
	var initial: Dictionary = Time.get_date_dict_from_system()
	if not page.target.is_empty():
		initial = Time.get_datetime_dict_from_datetime_string(page.target, false)
	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	surface.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := ClayCard.new(PawmateColors.PAPER, 16)
	card.custom_minimum_size.x = minf(352, host.get_viewport().get_visible_rect().size.x - 32)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	heading(column, "dayChoose", 22)
	var wheels := HBoxContainer.new()
	wheels.add_theme_constant_override("separation", 8)
	column.add_child(wheels)
	year = add_wheel(wheels, "dayYear", initial.year, 9999)
	month = add_wheel(wheels, "dayMonth", initial.month, 12)
	day = add_wheel(wheels, "dayNumber", initial.day, 31)
	year.changed.connect(update_limit)
	month.changed.connect(update_limit)
	update_limit()
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	buttons.add_child(ClayButton.new(host.l10n.t("cancel"), host.close_dialog, false))
	buttons.add_child(ClayButton.new(host.l10n.t("dayAccept"), confirm))
	backdrop.gui_input.connect(on_backdrop)


## Focus is blocked by the shared popup until its entry animation completes.
func _process(_delta):
	if fraction >= 1.0 and not closing:
		year.grab_focus()
		set_process(false)


## Keep keyboard navigation inside the picker until the form is visible again.
func _ready():
	host.modal.surface.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED


## Return focus to the trigger without reopening the mobile keyboard.
func dismiss():
	if is_instance_valid(host.modal) and is_instance_valid(form.date_field):
		host.modal.surface.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
		form.date_field.grab_focus()
	super()


## Native centered labels follow the same reading order as the three controls.
func heading(parent: Control, key: String, pixels: int):
	var label := Label.new()
	label.text = host.l10n.t(key)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", PawmateColors.INK)
	label.add_theme_font_override("font", PawmateTheme.font(700))
	label.add_theme_font_size_override("font_size", pixels)
	parent.add_child(label)


## Each wheel owns its drag and keyboard input independently.
func add_wheel(parent: Control, key: String, number: int, limit: int) -> Wheel:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(column)
	heading(column, key, 16)
	var wheel := Wheel.new(host.l10n.t(key), number, limit, still)
	column.add_child(wheel)
	return wheel


## Gregorian century rules also cover dates outside the typical phone calendar.
func update_limit():
	var y := year.value
	var leap := y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)
	var lengths := [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	day.maximum = lengths[month.value - 1]
	day.select(day.value)
	day.refresh()


## Preserve the ISO storage and synchronization format.
func confirm():
	form.choose_day("%04d-%02d-%02d" % [year.value, month.value, day.value])
	host.close_dialog()


## Match the other lightweight dialogs on outside clicks.
func on_backdrop(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		host.close_dialog()
