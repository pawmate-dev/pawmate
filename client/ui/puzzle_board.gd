## Native keyboard targets and a shared square drawing surface in the warm
## paper, flat-pigment style of the puzzle set. All gestures emit cell pairs
## through the existing ordered multiplayer move interface.
extends "res://ui/puzzle_painter.gd"
var water_end := 0.


func _init(model, id: String, reduce_motion: bool, preview := false, strings = null):
	example = preview
	puzzle = model
	game = id
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = game == "arrows"
	reduced = reduce_motion
	locale = strings if strings != null else AppLocalizations.load_locale("en")
	previous = puzzle.values.duplicate()
	if game == "atoms":
		# Preview boards arrive with bonds already placed; they are settled
		# starting state, not fresh construction animations.
		old_bonds = puzzle.bonds.duplicate()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE if example else Control.MOUSE_FILTER_STOP
	if game == "mosaic" and not example:
		selected_color = clampi(selected_color, 0, maxi(0, puzzle.palette_size - 1))
	if game == "mosaic":
		_build_palette()
	resized.connect(reflow)
	reflow()
	refresh()


## Pointer input goes directly to the board. Mount keyboard and screen
## reader targets in short batches so big boards can paint immediately.
## Stop if the user navigates away during construction.
func _ready():
	if example:
		return
	var empty := StyleBoxEmpty.new()
	var focus := PawmateColors.focus_ring(8)
	var started := Time.get_ticks_usec()
	for i in puzzle.cell_count:
		if game == "shikaku" and puzzle.values[i] < 0:
			continue
		if game == "arrows" and (not puzzle.values[i] or puzzle.heads.get(i, i) != i):
			continue
		var button := Button.new()
		button.flat = true
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for state in ["normal", "pressed", "hover"]:
			button.add_theme_stylebox_override(state, empty)
		button.add_theme_stylebox_override("focus", focus)
		button.pressed.connect(keyboard_pick.bind(i))
		button.set_meta("cell", i)
		button.accessibility_name = cell_description(i)
		button.tooltip_text = button.accessibility_name
		button.position = center(i) - Vector2.ONE * tile() * .5
		button.size = Vector2.ONE * tile()
		add_child(button)
		buttons.append(button)
		if Time.get_ticks_usec() - started > 2000:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			started = Time.get_ticks_usec()


## Mouse emulation handles Android touch as well. Consuming drags here keeps
## the surrounding modal scroll view from stealing a rectangle or path gesture.
func _gui_input(event):
	if game == "arrows" and arrow_input(event):
		accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_point = event.position
			start = cell_at(event.position)
			end = start
			pressed = start >= 0
			if pressed and game == "snap":
				drag_cell = start
				snap_touch(start)
		elif pressed:
			drag_point = event.position
			var release_preview: Dictionary = atom_preview() if game == "atoms" else {}
			pressed = false
			if game == "snap":
				drag_cell = -1
			else:
				end = cell_at(event.position)
				if start >= 0:
					if game == "arrows":
						if end == start:
							keyboard_pick(start)
					elif game == "atoms":
						# Releasing past the target atom along the drag ray still
						# connects it; only stopping before it does nothing.
						var target := -1
						var key := Vector2i(-1, -1)
						if (
							not release_preview.is_empty()
							and (
								end == release_preview.target or float(release_preview.grow) >= .999
							)
						):
							target = release_preview.target
							key = release_preview.key
						elif (
							end >= 0
							and end != start
							and puzzle.clues.has(start)
							and puzzle.clues.has(end)
						):
							target = end
							key = puzzle.edge(start, end)
						if target >= 0:
							if (
								not release_preview.is_empty()
								and release_preview.get("key", Vector2i(-1, -1)) == key
							):
								pending_bond_key = key
								pending_bond_from = clampf(float(release_preview.grow), 0., 1.)
							moved.emit(start, target)
						elif end == start:
							keyboard_pick(start)
					elif end >= 0 and start != end and puzzle.paired_tap:
						selected = -1
						moved.emit(start, end)
					elif end == start:
						keyboard_pick(start)
			start = -1
			end = -1
		accept_event()
		queue_redraw()
	elif event is InputEventMouseMotion and pressed:
		drag_point = event.position
		if game == "snap":
			snap_drag_to(event.position)
		else:
			var target := cell_at(event.position)
			if target >= 0:
				end = target
		accept_event()
		queue_redraw()


## Drag an enlarged arrow board with one pointer. Zoom about the gesture
## midpoint. A pan or a pinch must never clear a path on release.
func arrow_input(event) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position
		else:
			fingers.erase(event.index)
		if fingers.size() > 1:
			pressed = false
			dragging = true
		return false
	if event is InputEventScreenDrag and fingers.has(event.index):
		var old: Vector2 = fingers[event.index]
		fingers[event.index] = event.position
		if fingers.size() == 2:
			var other: Vector2 = fingers.values()[1 if fingers.keys()[0] == event.index else 0]
			zoom_at(
				(other + event.position) * .5,
				event.position.distance_to(other) / maxf(1., old.distance_to(other))
			)
			return true
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			zoom_at(
				event.position, 1.24 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1. / 1.24
			)
			return true
		if event.pressed:
			pointer_origin = event.position
			dragging = false
		elif dragging:
			pressed = false
			return true
	if (
		event is InputEventMouseMotion
		and pressed
		and arrow_zoom > 1.
		and (dragging or event.position.distance_to(pointer_origin) > 6.)
	):
		dragging = true
		pan += event.relative
		zoom_at(event.position, 1.)
		return true
	return false


func zoom_at(point: Vector2, factor: float):
	var before := arrow_zoom
	arrow_zoom = clampf(before * factor, 1., maxf(8., maxi(puzzle.width, puzzle.height) * .16))
	var delta := point - size * .5
	pan = delta - (delta - pan) * arrow_zoom / before
	var reach: Vector2 = ((board_rect().size - size) * .5).max(Vector2.ZERO)
	pan = pan.clamp(-reach, reach)
	reflow()


func show_hint():
	puzzle.suggest()
	if puzzle.hint >= 0 and arrow_zoom > 1.:
		pan += size * .5 - center(puzzle.hint)
		zoom_at(size * .5, 1.)
	queue_redraw()


## A dot is a private pencil mark. Only a confirmed crown is a shared move.
func keyboard_pick(i: int):
	if game == "kings":
		if puzzle.values[i] or (last_mark == i and timer - marked_at < .38):
			marks.erase(i)
			last_mark = -1
			moved.emit(i, i)
		else:
			if not marks.erase(i):
				marks[i] = true
			last_mark = i
			marked_at = timer
			refresh()
		return
	if game == "shikaku" and puzzle.values[i]:
		selected = -1
		moved.emit(i, i)
		return
	if game == "snap":
		snap_touch(i)
		return
	if game == "arrows":
		if puzzle.can_clear(i):
			moved.emit(i, i)
		else:
			block_arrow(puzzle.heads.get(i, i))
		return
	if game == "mosaic":
		if not example:
			moved.emit(i, selected_color)
		return
	if not puzzle.paired_tap:
		moved.emit(i, i)
		return
	if selected < 0:
		selected = i
		queue_redraw()
	else:
		var a := selected
		selected = -1
		moved.emit(a, i)


## Follow the puzzle's pen: start at 1, append legal neighbours, trim backwards.
func snap_touch(target: int):
	if example or target < 0:
		return
	var path: Array = puzzle.path
	if path.is_empty():
		if puzzle.clues.get(target, 0) == 1:
			moved.emit(target, target)
		return
	if target == path.back():
		return
	if target in path:
		if path.size() >= 2 and target == path[path.size() - 2]:
			moved.emit(path.back(), target)
		return
	if puzzle.can_extend(target):
		moved.emit(path.back(), target)


func snap_drag_to(point: Vector2):
	var target := cell_at(point)
	if target < 0 or target == drag_cell:
		return
	var from: int = drag_cell if drag_cell >= 0 else start
	if from < 0:
		return
	var size_x: int = puzzle.width
	var x0: int = from % size_x
	var y0: int = floori(float(from) / size_x)
	var x1: int = target % size_x
	var y1: int = floori(float(target) / size_x)
	var steps: int = maxi(1, maxi(absi(x1 - x0), absi(y1 - y0)))
	for step in range(1, steps + 1):
		var cell: int = (
			roundi(lerpf(y0, y1, float(step) / steps)) * size_x
			+ roundi(lerpf(x0, x1, float(step) / steps))
		)
		snap_touch(cell)
	drag_cell = target


func block_arrow(i: int):
	blocked_at[i] = timer
	queue_redraw()


func _build_palette():
	for index in range(int(puzzle.palette_size)):
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE if example else Control.FOCUS_ALL
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE if example else Control.MOUSE_FILTER_STOP
		button.add_theme_stylebox_override("focus", PawmateColors.focus_ring(22))
		button.pressed.connect(select_color.bind(index))
		var name_text := color_name(index)
		button.accessibility_name = name_text
		button.tooltip_text = name_text
		add_child(button)
		palette_buttons.append(button)
	_update_palette_styles()


func color_name(index: int) -> String:
	return locale.t("puzzleColor" + str(clampi(index, 0, Palette.MOSAIC_COLORS.size() - 1)))


func select_color(index: int):
	if example:
		return
	selected_color = clampi(index, 0, maxi(0, puzzle.palette_size - 1))
	_update_palette_styles()
	queue_redraw()


func _update_palette_styles():
	for index in palette_buttons.size():
		var color: Color = Palette.MOSAIC_COLORS[clampi(index, 0, Palette.MOSAIC_COLORS.size() - 1)]
		var border := 4 if index == selected_color else 2
		var box := style(color, 22, border, Palette.PUZZLE_INK)
		for state in ["normal", "hover", "pressed"]:
			palette_buttons[index].add_theme_stylebox_override(state, box)


## Compare authoritative board snapshots, including changes made by the peer.
func refresh():
	for i in puzzle.cell_count:
		if previous[i] != puzzle.values[i]:
			changed_at[i] = timer
			if game == "pipes":
				rotations[i] = timer
			if game == "arrows" and previous[i] and not puzzle.values[i]:
				cleared_dirs[i] = previous[i]
				arrow_cleared_at[i] = timer
	previous = puzzle.values.duplicate()
	if game == "pipes":
		var wet := wet_cells()
		var arrival := {}
		for i in wet:
			arrival[i] = water_arrival.get(i, timer + float(wet[i]) * .065)
		water_arrival = arrival
		water_end = 0. if arrival.is_empty() else float(arrival.values().max()) + .30
	if game == "atoms":
		for key in puzzle.bonds:
			var before: int = old_bonds.get(key, 0)
			if before != puzzle.bonds[key]:
				bond_growth[key] = timer
				bond_previous[key] = before
				bond_growth_from[key] = (
					clampf(pending_bond_from, 0., 1.) if key == pending_bond_key else 0.
				)
			elif not bond_previous.has(key):
				bond_previous[key] = puzzle.bonds[key]
		pending_bond_key = Vector2i(-1, -1)
		pending_bond_from = 0.
		old_bonds = puzzle.bonds.duplicate()
	for button in buttons:
		var i: int = button.get_meta("cell")
		button.accessibility_name = cell_description(i)
		button.tooltip_text = button.accessibility_name
	_update_palette_styles()
	queue_redraw()


func cell_description(i: int) -> String:
	var text := "%d, %d" % [i % puzzle.width + 1, floori(float(i) / puzzle.width) + 1]
	match game:
		"shikaku":
			if puzzle.clues.has(i):
				text += " · " + str(puzzle.clues[i])
		"kings":
			text += (
				" · "
				+ (
					"♛"
					if puzzle.values[i]
					else (locale.t("kingDot") if marks.has(i) else str(puzzle.regions[i]))
				)
			)
		"atoms":
			if puzzle.clues.has(i):
				text += " · " + str(puzzle.clues[i])
		"snap":
			if puzzle.clues.has(i):
				text += " · " + str(puzzle.clues[i])
			elif puzzle.values[i]:
				text += " · " + locale.t("snapPath")
		"arrows":
			if puzzle.values[i]:
				text += " · " + ARROW_GLYPHS[puzzle.values[i] - 1]
			else:
				text += " · " + locale.t("arrowsCleared")
		"mambo":
			if puzzle.values[i] == 1:
				text += " · " + locale.t("mamboSquare")
			elif puzzle.values[i] == 2:
				text += " · " + locale.t("mamboCircle")
		"mosaic":
			text += " · " + color_name(puzzle.values[i] - 1)
	return text


func _process(delta):
	timer += delta
	if game == "shikaku":
		var a := start if pressed else selected
		var b := end if pressed else selected
		if a >= 0 and b >= 0:
			var first := center(a)
			var last := center(b)
			var target := Rect2(
				first.min(last) - Vector2.ONE * tile() * .5,
				(first - last).abs() + Vector2.ONE * tile()
			)
			if not preview_visible or reduced:
				preview_rect = target
			else:
				var weight := 1. - exp(-22. * delta)
				preview_rect.position = preview_rect.position.lerp(target.position, weight)
				preview_rect.size = preview_rect.size.lerp(target.size, weight)
			preview_visible = true
			queue_redraw()
		elif preview_visible:
			preview_visible = false
			queue_redraw()
	if reduced or not is_visible_in_tree():
		return
	if timer < water_end or timer < latest_change() + .68 or arrow_animating() or bond_animating():
		queue_redraw()
