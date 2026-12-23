## Shop services live in native controls. Shared groceries and moves use
## the same offline plan revision as furniture. Timers are device-local.
extends ClayScaffold
const Town = preload("res://world/town.gd")
const Plan = preload("res://world/plan.gd")
const GROCERIES = ["rice", "egg", "scallion", "fish", "tofu", "miso"]
const MEALS = [[0, 1, 2], [0, 3, 2], [4, 5, 2]]
var app
var venue: int
var column := VBoxContainer.new()
var locale: AppLocalizations
var base: Dictionary
var revision: int
var countdown: Label


func _init(owner_app, id: int):
	app = owner_app
	locale = app.l10n
	venue = id
	base = app.room.plan.duplicate()
	revision = int(app.state.data.get("revision", 0))
	super(
		locale.t(Town.IDS[id]),
		ClayScaffold.scroll_body(column, [16, 4, 16, 24]),
		[],
		app.close_modal
	)
	column.add_theme_constant_override("separation", 12)
	show_service()


func line(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(label)
	return label


func option(title_text: String, handler: Callable, primary := false):
	column.add_child(ClayButton.new(title_text, handler, primary))


func clear():
	countdown = null
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()


## A restaurant selection fills the couple's market list. Checked-off items
## can be added again. No money or external shopping transactions are used.
func show_service():
	clear()
	match venue:
		0:
			line(locale.t("menuNote"))
			for i in MEALS.size():
				option(locale.t("meal" + str(i)), order.bind(i))
		1:
			line(locale.t("shoppingNote"))
			for i in GROCERIES.size():
				var needed: bool = base.get("groceries", "000000")[i] == "1"
				var prefix := locale.t("needItem" if needed else "addItem")
				option(prefix + "  " + locale.t(GROCERIES[i]), toggle.bind(i), needed)
		_:
			line(locale.t("exerciseNote" if venue == 2 else "workNote"))
			countdown = line("")
			countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			countdown.add_theme_font_size_override("font_size", 32)
			option(locale.t("startTimer"), start_timer, true)
			option(locale.t("stopTimer"), stop_timer)
			_process(0.)
	column.add_child(HSeparator.new())
	line(locale.t("shopRules"))
	option(locale.t("shopEdit"), decorate)
	option(locale.t("shopMove"), destinations)


func order(index: int):
	var flags: String = base.get("groceries", "000000")
	for i in MEALS[index]:
		flags[i] = "1"
	if save({"groceries": flags}):
		app.notify(locale.t("addedMeal"))


func toggle(index: int):
	var flags: String = base.get("groceries", "000000")
	flags[index] = "1" if flags[index] == "0" else "0"
	if save({"groceries": flags}):
		show_service()


## Reject stale edits even if a new plan arrived while the modal was open.
func current() -> bool:
	if (
		app.room.plan != base
		or (
			not app.demo
			and (
				app.state.data.has("conflict") or int(app.state.data.get("revision", 0)) != revision
			)
		)
	):
		app.close_modal()
		app.notify(locale.t("shopStale"))
		return false
	return true


func save(changes: Dictionary) -> bool:
	if not current():
		return false
	var next := base.duplicate()
	next.merge(changes, true)
	if not Plan.valid(next):
		app.notify(locale.t("build_invalid"))
		return false
	if next == base:
		return true
	if not app.demo:
		app.state.stage_plan(next, revision)
	if changes.has("town"):
		app.room.rebuild(next)
		app.room.relocate()
	else:
		app.room.plan = next
	base = next.duplicate()
	return true


## A fresh parcel choice leaves the existing building in place until confirmed.
func destinations():
	clear()
	line(locale.t("chooseLot"))
	var sites := Town.lots(base)
	var found := false
	for lot in Town.CENTRES.size():
		if sites.size() == 4 and lot not in sites and Town.available(base, lot):
			found = true
			option(address(lot), confirm_move.bind(lot))
	if not found:
		line(locale.t("noLots"))
	option(locale.t("back"), show_service)


func address(lot: int) -> String:
	var x: int = Town.CENTRES[lot]
	return locale.format("lotWest" if x < 0 else "lotEast", {"metres": absi(x)})


func confirm_move(lot: int):
	clear()
	line(locale.t(Town.IDS[venue]) + " → " + address(lot))
	option(locale.t("moveHere"), relocate.bind(lot), true)
	option(locale.t("back"), destinations)


func relocate(lot: int):
	var next := Town.move(base, venue, lot)
	if next != base and save({"town": next.town}):
		app.close_modal()
		app.notify(locale.t("shopMoved"))


func decorate():
	if current():
		app.close_modal()
		app.builder_panel.open("table")


## Timers continue across closing the modal without a process per building.
func start_timer():
	var key: String = Town.IDS[venue]
	if app.get_meta(key, 0) <= Time.get_ticks_msec():
		app.set_meta(key, Time.get_ticks_msec() + (60000 if venue == 2 else 1500000))


func stop_timer():
	app.remove_meta(Town.IDS[venue])


func _process(_delta):
	if countdown:
		var end: int = app.get_meta(Town.IDS[venue], 0)
		var seconds := ceili((end - Time.get_ticks_msec()) / 1000.)
		if not end:
			seconds = 60 if venue == 2 else 1500
		countdown.text = (
			"%02d:%02d" % [seconds / 60, seconds % 60] if seconds > 0 else locale.t("timerDone")
		)
