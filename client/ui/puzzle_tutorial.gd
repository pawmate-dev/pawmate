## Swipe through three real miniature boards. The rail always settles at
## a whole slide, and preview boards never send multiplayer actions.
extends VBoxContainer

const Board = preload("res://ui/puzzle_board.gd")
const SLIDE_GAP := 16.
const CAPTION_GAP := 16.
var rail := Control.new()
var slides := HBoxContainer.new()
var indicators := HBoxContainer.new()
var cards: Array[Control] = []
var build_slide: Callable
var preview_height: float
var reduced: bool
var page := 0
var offset := 0.
var transition: Tween
var pointer_down := false
var dragging := false
var press_at := Vector2.ZERO
var drag_from := 0.


func _init(plugin, id: String, locale: AppLocalizations, still: bool, face: Font):
	reduced = still
	preview_height = Board.PREVIEW_HEIGHT + (64. if id == "mosaic" else 0.)
	add_theme_constant_override("separation", 4)
	rail.clip_contents = true
	rail.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(rail)
	rail.add_child(slides)
	slides.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slides.add_theme_constant_override("separation", SLIDE_GAP)
	var record := preload("res://games/catalog.gd").level(id, 0, 1)
	build_slide = func(step: int):
		var model = plugin.new(71, 0, record)
		apply_example(model, id, step)
		var board := Board.new(model, id, reduced, true, locale)
		cards[step].add_child(board)
		cards[step].move_child(board, 0)
	for step in 3:
		var card := VBoxContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_constant_override("separation", CAPTION_GAP)
		slides.add_child(card)
		cards.append(card)

		var caption := Label.new()
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_theme_font_override("font", face)
		caption.text = locale.t(id + "Tutorial" + str(step))
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.add_theme_color_override("font_color", PawmateColors.INK)
		caption.add_theme_font_size_override("font_size", 14)
		card.add_child(caption)
		caption.minimum_size_changed.connect(fit_height)
	add_child(indicators)
	indicators.alignment = BoxContainer.ALIGNMENT_CENTER
	indicators.add_theme_constant_override("separation", 0)
	for step in 3:
		var marker := Label.new()
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marker.add_theme_font_size_override("font_size", 15)
		var dot := ClayIconButton.new(
			locale.t(id + "Tutorial" + str(step)), marker, jump.bind(step)
		)
		dot.toggle_mode = true
		indicators.add_child(dot)
	rail.resized.connect(fit)
	rail.gui_input.connect(handle_drag)
	fit()


## Reserve space for the longest localized caption, including slides whose
## board has yet to be mounted. All slides keep the same vertical position.
func fit_height():
	var caption_height := 0.
	for card in cards:
		caption_height = maxf(caption_height, card.get_child(-1).get_combined_minimum_size().y)
	rail.custom_minimum_size.y = preview_height + CAPTION_GAP + caption_height


## Use page units for motion so resizing preserves the active slide.
func fit():
	var width := maxf(1., rail.size.x)
	for card in cards:
		card.custom_minimum_size.x = width
	slides.size.x = cards.size() * width + (cards.size() - 1) * SLIDE_GAP
	fit_height()
	set_slide_offset(offset)


## Use one transition for a dot click and the end of a swipe. Interrupt
## a previous tween at its current offset so rapid input cannot cause a jump.
func jump(index: int, animate := true):
	pointer_down = false
	dragging = false
	if transition:
		transition.kill()
	page = clampi(index, 0, cards.size() - 1)
	show_slide(page)
	if reduced or not animate or not is_inside_tree() or is_equal_approx(offset, float(page)):
		set_slide_offset(float(page))
		return
	transition = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	transition.tween_method(set_slide_offset, offset, float(page), .26)


## Follow the pointer horizontally and leave vertical scrolling to the
## surrounding modal. Releasing even a short drag snaps to a whole slide.
func handle_drag(event: InputEvent):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pointer_down = event.pressed
		if event.pressed:
			press_at = event.position
		elif dragging:
			var delta: float = event.position.x - press_at.x
			var target := roundi(offset)
			var threshold := minf(54., rail.size.x * .16)
			if absf(delta) > threshold and target == roundi(drag_from):
				target += -1 if delta > 0. else 1
			jump(target)
			rail.accept_event()
	elif event is InputEventMouseMotion and pointer_down:
		var delta: Vector2 = event.position - press_at
		if not dragging:
			if absf(delta.y) > maxf(8., absf(delta.x)):
				pointer_down = false
			if absf(delta.x) <= maxf(8., absf(delta.y)):
				return
			if transition:
				transition.kill()
			dragging = true
			drag_from = offset
		set_slide_offset(drag_from - delta.x / (rail.size.x + SLIDE_GAP))
		rail.accept_event()


## Mount boards only as they enter the visible rail. A tween can reveal
## part of two slides, and a reduced-motion jump can skip the middle one.
func show_slide(index: int):
	if cards[index].get_child_count() == 1:
		build_slide.call(index)


func set_slide_offset(value: float):
	offset = clampf(value, 0., cards.size() - 1)
	slides.position.x = -offset * (maxf(1., rail.size.x) + SLIDE_GAP)
	for step in range(floori(offset), ceili(offset) + 1):
		show_slide(step)
	var active := roundi(offset)
	for index in indicators.get_child_count():
		var dot := indicators.get_child(index) as ClayIconButton
		var current := index == active
		dot.set_pressed_no_signal(current)
		var marker := dot.icon_control as Label
		var symbol := "●" if current else "○"
		if marker.text == symbol:
			continue
		marker.text = symbol
		marker.add_theme_color_override(
			"font_color", PawmateColors.FOCUS if current else PawmateColors.SOFT_BROWN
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
