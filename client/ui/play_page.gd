## Native puzzle controls. The page owns selection only. State and ordered
## moves live in core/play.gd and each puzzle supplies its own rules.
extends ClayScaffold
const Catalog = preload("res://games/catalog.gd")
const GameStatus = preload("res://ui/design/components/game_status.gd")
var play
var library: GridContainer
var calendar_action: Button
var setup: VBoxContainer
var tutorial: Control
var reading_font: Font
var locale: AppLocalizations
var pages := preload("res://ui/design/layouts/page_slide.gd").new()
var saved_pages := {}
var column: VBoxContainer
var board_view: Control
var budget: Label
var reduced: bool
var difficulty := 0
var selected_game := ""
var close_page: Callable
var stage := ""
var summary: Label
var selected_day := Time.get_date_string_from_system()


func _init(app):
	play = app.play
	reduced = app.reduced_motion
	locale = app.l10n
	close_page = app.close_modal
	calendar_action = ClayIconButton.new(
		locale.t("calendar"), MaterialIcon.create("calendar_month_outlined", 24.0), calendar
	)
	super(locale.t("games"), pages, [calendar_action], go_back)
	reading_font = PawmateTheme.font(400)
	if locale.language_code == "zh":
		reading_font = Catalog.face("NotoSansSC-Medium", reading_font)
		heading.add_theme_font_override("font", reading_font)
	play.changed.connect(refresh)
	play.session.scores_changed.connect(update_scores)
	refresh()


func add_text(value: String) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", reading_font)
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(label)
	return label


func option(key: String, action: Callable, main := false):
	column.add_child(ClayButton.new(locale.t(key), action, main))


## Keep the two reusable screens mounted, including their scroll positions.
## A round owns a fresh board and is released when its slide completes.
func change_page(next: String, backwards := false):
	stage = next
	var keep := next in ["idle", "select"]
	if saved_pages.has(next):
		body = saved_pages[next]
		column = body.get_child(0).get_child(0)
	else:
		column = VBoxContainer.new()
		body = ClayScaffold.scroll_body(column, [8, 0, 8, 12])
		column.add_theme_constant_override("separation", 10)
		# Reserve the scrollbar gutter even when hidden. Otherwise the extra width
		# makes the four rows taller and toggles overflow indefinitely at some heights.
		(body as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
		body.get_child(0).size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if keep:
			saved_pages[next] = body
	pages.show_page(body, backwards, reduced, keep)
	board_view = null
	budget = null


## Back returns to the previous game screen; the library returns to the island.
func go_back():
	if stage == "idle":
		close_page.call()
	elif stage in ["playing", "done", "waiting", "unavailable"]:
		play.leave()
		select_game(play.game, true)
	else:
		menu()


func menu():
	play.leave()
	refresh()


func refresh():
	if stage == "playing" and play.phase == stage:
		board_view.refresh()
		refresh_budget()
		return
	change_page(play.phase, play.phase == "idle")
	set_title(locale.t("games" if stage == "idle" else play.game))
	calendar_action.visible = stage in ["idle", "done"]
	if stage in ["offer", "waiting", "done", "unavailable"]:
		column.add_child(
			GameStatus.new(play, locale, reading_font if locale.language_code == "zh" else null)
		)
	match stage:
		"idle":
			if not library:
				library = GridContainer.new()
				library.columns = 2
				library.add_theme_constant_override("h_separation", 12)
				library.add_theme_constant_override("v_separation", 8)
				for id in play.GAMES:
					library.add_child(game_card(id))
				column.add_child(library)
		"offer", "waiting":
			if stage == "offer":
				option("joinRound", play.accept, true)
			option("build_cancel", menu)
		"playing":
			column.alignment = BoxContainer.ALIGNMENT_CENTER
			board_view = preload("res://ui/puzzle_board.gd").new(
				play.board, play.game, reduced, false, locale
			)
			column.add_child(board_view)
			board_view.moved.connect(func(a, b): play.move(a, b))
			if play.game == "pipes" and play.board.wrap_edges:
				add_text(locale.t("pipeWrap")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if play.game == "arrows":
				option("arrowHint", board_view.show_hint)
			if play.game == "mosaic" and play.board.remaining >= 0:
				budget = add_text("")
				budget.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				refresh_budget()
		"done":
			option("again", play.start.bind(play.game, play.mode, play.difficulty), true)
		_:
			option("build_cancel", menu)


## A failed puzzle stays visible. Restarting consumes the same ordered
## input as an ordinary move, so a shared board resets on both devices.
func refresh_budget():
	if budget:
		budget.text = (
			locale.format("movesLeft", {"count": play.board.remaining})
			if play.board.remaining
			else locale.t("mosaicRetry")
		)


## Reuse the setup controls while swapping the game-specific examples.
func select_game(id: String, backwards := false):
	selected_game = id
	change_page("select", backwards)
	set_title(locale.t(id))
	calendar_action.visible = false
	if not setup:
		setup = VBoxContainer.new()
		setup.add_theme_constant_override("separation", 10)
		column.add_child(setup)
		build_options()
	if tutorial and str(tutorial.name) == id:
		tutorial.jump(0, false)
		return
	if tutorial:
		setup.remove_child(tutorial)
		tutorial.queue_free()
	tutorial = preload("res://ui/puzzle_tutorial.gd").new(
		play.GAMES[id], id, locale, reduced, reading_font
	)
	tutorial.name = id
	setup.add_child(tutorial)
	setup.move_child(tutorial, 0)


## The difficulty used for play is always the nearest tier, even during a drag.
func build_options():
	var slider := preload("res://ui/difficulty_slider.gd").new(locale, difficulty, reduced)
	slider.value_changed.connect(func(level): difficulty = roundi(level))
	var rail := CenterContainer.new()
	setup.add_child(rail)
	rail.add_child(slider)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	setup.add_child(modes)
	var symbols := {"solo": "person_outlined", "coop": "people_outlined", "race": "flag_outlined"}
	for mode in play.MODES:
		modes.add_child(mode_button(mode, symbols[mode]))

	# Use only the space between the tutorial and mode buttons. On desktop
	# a width-only scale would push Play below the bottom of the viewport.
	var fit := func():
		if not is_instance_valid(tutorial) or not setup.visible:
			return
		var room := (
			body.size.y
			- tutorial.get_combined_minimum_size().y
			- modes.get_combined_minimum_size().y
			- 34.
		)
		slider.custom_minimum_size.x = floorf(
			clampf(room * slider.WIDTH / slider.HEIGHT, 170., maxf(170., rail.size.x * .7))
		)
	rail.resized.connect(fit)
	body.resized.connect(fit)
	setup.minimum_size_changed.connect(fit)


func begin_mode(mode: String):
	play.start(selected_game, mode, difficulty)


## A puzzle badge and a native name share the same focusable card.
func game_card(id: String) -> Button:
	var title := locale.t(id)
	var button := ClayButton.new(title, select_game.bind(id), false, "", true)
	button.tooltip_text = title
	button.custom_minimum_size = Vector2(0, 134)
	var symbol := ClayIcon.new(id, true, 1, true)
	button.add_child(symbol)
	var label := Label.new()
	label.add_theme_font_override("font", reading_font)
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(label)
	for state in ["normal", "hover", "pressed"]:
		var fill: Color = PawmateColors.CARD
		if state == "hover":
			fill = PawmateColors.PORCELAIN
		elif state == "pressed":
			fill = PawmateColors.WELL
		var skin := PawmateColors.surface(fill, 12, 2 if state == "pressed" else 6)
		skin.border_color = PawmateColors.BORDER
		skin.set_border_width_all(2)
		skin.border_width_bottom = 2 if state == "pressed" else 6
		button.add_theme_stylebox_override(state, skin)
	label.add_theme_color_override("font_color", PawmateColors.INK)
	var face := "NotoSansSC-Medium" if locale.language_code == "zh" else "Newsreader_24pt-Medium"
	label.add_theme_font_override("font", Catalog.face(face, PawmateTheme.font(700)))
	button.resized.connect(layout_tile.bind(button, symbol, label))
	return button


## Scale the demo's 346 by 334 tile from the actual grid column width.
## Both centres are measured from the top edge of the original prefab.
func layout_tile(button: Button, symbol: ClayIcon, label: Label):
	var unit := button.size.x / 346.
	button.custom_minimum_size.y = roundf(334 * unit)
	symbol.size = Vector2.ONE * roundf(160 * unit)
	symbol.position = Vector2(93, 31) * unit
	label.add_theme_font_size_override("font_size", maxi(16, roundi(49 * unit)))
	label.size = Vector2(button.size.x, 60 * unit)
	label.position = Vector2(0, 249.1 * unit - label.size.y / 2)


## Stack plain Material glyphs and visible labels in the shared flat button.
func mode_button(mode: String, symbol: String) -> Button:
	var title_text := locale.t(mode)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	stack.add_child(MaterialIcon.create(symbol, 28.))
	var label := Label.new()
	label.add_theme_font_override("font", reading_font)
	label.add_theme_color_override("font_color", PawmateColors.INK)
	label.text = title_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(label)
	var button := ClayIconButton.new(title_text, stack, begin_mode.bind(mode))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fit := func():
		button.custom_minimum_size = (stack.get_combined_minimum_size() + Vector2(0, 8)).max(
			Vector2(44, 64)
		)
	stack.minimum_size_changed.connect(fit)
	fit.call()
	return button


func update_scores():
	if stage == "calendar":
		report(selected_day)


func calendar():
	change_page("calendar")
	set_title(locale.t("calendar"))
	calendar_action.visible = false
	var picker = preload("res://ui/month_grid.gd").new(locale, play.history())
	column.add_child(picker)
	picker.selected.connect(report)
	var streak := 0
	var today := Time.get_unix_time_from_datetime_dict(Time.get_date_dict_from_system())
	if not play.history().has(Time.get_date_string_from_unix_time(today)):
		today -= 86400
	while play.history().has(Time.get_date_string_from_unix_time(today - streak * 86400)):
		streak += 1
	var streak_label := add_text(locale.t("playStreak") % streak)
	streak_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary = add_text("")
	report(Time.get_date_string_from_system())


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
