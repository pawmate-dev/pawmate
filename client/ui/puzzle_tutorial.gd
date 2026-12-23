## Swipe through three real miniature boards, from start through a legal
## move to the solved state. Preview boards never send multiplayer actions.
extends VBoxContainer
var rail := ScrollContainer.new()
var slides := HBoxContainer.new()
var indicators := HBoxContainer.new()
var cards: Array[Control] = []
var build_slide: Callable


func _init(plugin, id: String, locale: AppLocalizations, reduced: bool, face: Font):
	add_child(rail)
	rail.custom_minimum_size.y = 300
	rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.follow_focus = true
	rail.add_child(slides)
	slides.add_theme_constant_override("separation", 8)
	var record := preload("res://games/catalog.gd").level(id, 0, 1)
	build_slide = func(step: int):
		var model = plugin.new(71, 0, record)
		apply_example(model, id, step)
		var board := preload("res://ui/puzzle_board.gd").new(model, id, reduced, true, locale)
		cards[step].add_child(board)
		cards[step].move_child(board, 0)
	for step in 3:
		var card := VBoxContainer.new()
		card.custom_minimum_size.x = 270
		slides.add_child(card)
		cards.append(card)

		var caption := Label.new()
		caption.add_theme_font_override("font", face)
		caption.text = locale.t(id + "Tutorial" + str(step))
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.add_theme_color_override("font_color", PawmateColors.INK)
		caption.add_theme_font_size_override("font_size", 13)
		card.add_child(caption)
	rail.resized.connect(fit)
	add_child(indicators)
	indicators.alignment = BoxContainer.ALIGNMENT_CENTER
	for step in 3:
		var dot := Button.new()
		dot.text = "●"
		dot.flat = true
		dot.custom_minimum_size = Vector2(44, 44)
		dot.accessibility_name = locale.t(id + "Tutorial" + str(step))
		dot.pressed.connect(jump.bind(step))
		indicators.add_child(dot)
	rail.get_h_scroll_bar().value_changed.connect(update_dots)
	fit()


func fit():
	for card in cards:
		card.custom_minimum_size.x = maxf(220., rail.size.x)
	update_dots(rail.scroll_horizontal)


func jump(index: int):
	rail.scroll_horizontal = roundi(index * (cards[0].custom_minimum_size.x + 8))


## Build a preview when it first enters the visible portion of the rail.
## A swipe can expose two boards, a jump may skip the middle one entirely.
func update_dots(offset: float):
	var position_x := offset / (cards[0].custom_minimum_size.x + 8)
	for step in range(maxi(0, floori(position_x)), mini(2, ceili(position_x)) + 1):
		if cards[step].get_child_count() == 1:
			build_slide.call(step)
	var active := roundi(offset / (cards[0].custom_minimum_size.x + 8))
	for index in indicators.get_child_count():
		indicators.get_child(index).add_theme_color_override(
			"font_color",
			PawmateColors.FOCUS if index == active else PawmateColors.SOFT_BROWN.lightened(.4)
		)


## Each example is generated from the same seed and uses real rule logic.
func apply_example(model, id: String, step: int):
	if not step:
		return
	match id:
		"shikaku":
			for pair in model.solution.slice(0, 1 if step == 1 else model.solution.size()):
				model.play(pair[0], pair[1])
		"kings":
			for row in 2 if step == 1 else model.width:
				var cell: int = row * model.width + model.solution[row]
				model.play(cell, cell)
		"pipes":
			for cell in 3 if step == 1 else model.cell_count:
				for turn in 4:
					if model.values[cell] == model.solution[cell]:
						break
					model.play(cell, cell)
		"atoms":
			for edge in model.solution.keys().slice(0, 2 if step == 1 else model.solution.size()):
				for amount in model.solution[edge]:
					model.play(edge.x, edge.y)
		"arrows":
			var cleared: int = mini(
				model.solution.size(), 2 if step == 1 else model.solution.size()
			)
			for index in cleared:
				var cell: int = model.solution[index]
				model.play(cell, cell)
		"snap":
			var traced: int = (
				mini(model.solution.size() - 1, maxi(2, model.solution.size() / 2))
				if step == 1
				else model.solution.size()
			)
			for index in traced:
				var cell: int = model.solution[index]
				model.play(model.solution[index - 1] if index > 0 else cell, cell)
		"mambo":
			var placed := 0
			var target: int = model.cell_count / 2 if step == 1 else model.cell_count
			for cell in model.cell_count:
				if placed >= target:
					break
				if model.fixed.has(cell):
					continue
				while model.values[cell] != model.solution[cell]:
					model.play(cell, cell)
				placed += 1
		"mosaic":
			var painted: int = (
				maxi(1, model.solution.size() / 2) if step == 1 else model.solution.size()
			)
			for index in mini(painted, model.solution.size()):
				var move: Array = model.solution[index]
				model.play(move[0], move[1])
