## Native puzzle controls. The page owns selection only. State and ordered
## moves live in core/play.gd and each puzzle supplies its own rules.
extends ClayScaffold
const COLORS = [
	PawmateColors.CARD,
	PawmateColors.MINT,
	PawmateColors.SKY,
	PawmateColors.SUN,
	PawmateColors.ROSE,
	PawmateColors.INVITE_PAPER,
	PawmateColors.LAVENDER_PAPER,
	PawmateColors.ROSE_PAPER,
	PawmateColors.SUN_PAPER
]
var play
var locale: AppLocalizations
var column := VBoxContainer.new()
var picked := -1
var cells := []
var status: Label
var stage := ""
var summary: Label
var selected_day := Time.get_date_string_from_system()


func _init(app):
	play = app.play
	locale = app.l10n
	super(locale.t("games"), ClayScaffold.scroll_body(column, [8, 0, 8, 12]), [], app.close_modal)
	play.changed.connect(refresh)
	play.session.scores_changed.connect(update_scores)
	column.add_theme_constant_override("separation", 10)
	refresh()


func add_text(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(label)
	return label


func option(key: String, action: Callable, main := false):
	column.add_child(ClayButton.new(locale.t(key), action, main))


func clear():
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	cells.clear()
	picked = -1


func menu():
	play.leave()
	refresh()


func refresh():
	if stage == "playing" and play.phase == stage:
		update_cells()
		return
	stage = play.phase
	clear()
	match stage:
		"idle":
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 12)
			grid.add_theme_constant_override("v_separation", 12)
			column.add_child(grid)
			for id in play.GAMES:
				grid.add_child(game_card(id))
			option("calendar", calendar, true)
		"offer", "waiting":
			add_text(locale.t(play.game) + " · " + locale.t(play.mode))
			add_text(locale.t(stage))
			if stage == "offer":
				option("joinRound", play.accept, true)
			option("build_cancel", menu)
		"playing":
			add_text(locale.t(play.game + "Rules"))
			status = add_text("")
			var grid := GridContainer.new()
			grid.columns = play.board.N
			grid.add_theme_constant_override("h_separation", 3)
			grid.add_theme_constant_override("v_separation", 3)
			column.add_child(grid)
			for i in play.board.COUNT:
				var button := Button.new()
				button.custom_minimum_size = Vector2(44, 49)
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				button.pressed.connect(tap.bind(i))
				button.draw.connect(draw_links.bind(button, i))
				for state in ["font_color", "font_hover_color", "font_pressed_color"]:
					button.add_theme_color_override(state, PawmateColors.INK)
				grid.add_child(button)
				cells.append(button)
			update_cells()
			option("build_cancel", menu)
		"done":
			add_text(locale.t(play.result) + " · %.2f s" % (play.elapsed / 1000.))
			option("again", play.start.bind(play.game, play.mode), true)
			option("calendar", calendar)
			option("back", menu)
		_:
			add_text(locale.t("unavailable"))
			option("back", menu)


func select_game(id: String):
	clear()
	add_text(locale.t(id + "Rules"))
	for mode in play.MODES:
		option(mode, play.start.bind(id, mode), mode == "solo")
	option("back", menu)


func _process(_delta):
	if stage == "playing" and play.phase == "playing":
		status.text = (
			locale.t(play.mode) + " · %.1f s" % ((Time.get_ticks_msec() - play.started) / 1000.)
		)


func tap(i: int):
	if play.phase != "playing":
		return
	if play.board.paired_tap and picked < 0:
		picked = i
		update_cells()
		return
	var a := picked
	picked = -1
	play.move(i if a < 0 else a, i)


func update_cells():
	var puzzle = play.board
	for i in cells.size():
		var button: Button = cells[i]
		button.text = puzzle.label(i)
		button.accessibility_name = locale.t(play.game) + " %d  " % (i + 1) + button.text
		var style := PawmateColors.surface(COLORS[puzzle.regions[i]], 10, 2)
		if picked == i:
			style.set_border_width_all(3)
			style.border_color = PawmateColors.INK
		for state in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, style)
		button.queue_redraw()


## Half-edges join across cells. Keep valence numbers readable in the well.
func draw_links(button: Button, i: int):
	if play.phase != "playing" or not play.board.links:
		return
	var half := button.size * .5
	for d in 4:
		if play.board.values[i] & (1 << d):
			var axis: Vector2 = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][d]
			button.draw_line(
				half + axis * (12 if button.text else 0),
				half + axis * (half + Vector2.ONE * 2),
				PawmateColors.LAVENDER,
				6,
				true
			)
	if not button.text:
		button.draw_circle(half, 6, PawmateColors.SOFT_BROWN)


## A puzzle badge and a native name share the same focusable card.
func game_card(id: String) -> Button:
	return icon_card(locale.t(id), id, select_game.bind(id), 78, 130)


func icon_card(
	name_text: String, id: String, action: Callable, icon_size: int, height: int
) -> Button:
	var button := ClayButton.new(name_text, action, false)
	button.tooltip_text = name_text
	button.custom_minimum_size = Vector2(0, height)
	for child in button.get_children():
		child.hide()
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(ClayIcon.new(id, true, icon_size))
	var label := Label.new()
	label.text = name_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", PawmateColors.INK)
	stack.add_child(label)
	return button


func update_scores():
	if stage == "calendar":
		report(selected_day)


func calendar():
	clear()
	stage = "calendar"
	var picker = preload("res://ui/month_grid.gd").new(locale, play.history())
	column.add_child(picker)
	picker.selected.connect(report)
	summary = add_text("")
	report(Time.get_date_string_from_system())
	option("back", menu)


func report(day: String):
	selected_day = day
	var records: Dictionary = play.history().get(day, {})
	summary.text = day
	if not records:
		summary.text += "\n" + locale.t("noRounds")
	for key in records:
		var stats = records[key]
		var parts = key.split("_")
		var best := "%.2f s" % (stats.best / 1000.) if stats.best else "—"
		summary.text += (
			"\n"
			+ (locale.t("partnerScore") + " · " if parts.size() > 2 else "")
			+ locale.t(parts[0])
			+ " · "
			+ locale.t(parts[1])
			+ "\n"
			+ locale.t("roundStats") % [stats.plays, best, stats.wins, stats.losses]
		)
