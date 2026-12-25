## Eight native renderers for the live board, accessibility previews and
## tutorial slides. Rendering never applies a move to the puzzle.
extends "res://ui/puzzle_surface.gd"


func _draw():
	if not puzzle or tile() < 1.:
		return
	match game:
		"shikaku":
			draw_shikaku()
		"kings":
			draw_kings()
		"pipes":
			draw_pipes()
		"atoms":
			draw_atoms()
		"arrows":
			draw_arrows()
		"snap":
			draw_snap()
		"mambo":
			draw_mambo()
		"mosaic":
			draw_mosaic()


func draw_shikaku():
	var step := tile()
	draw_board_bg()
	draw_grid(Palette.PUZZLE_GRID)
	var patches := {}
	for i in puzzle.cell_count:
		var key: int = puzzle.values[i]
		if key < 0:
			draw_rect(cell_rect(i).grow(.6), Palette.PUZZLE_TILE)
		elif key > 0:
			var rect := cell_rect(i)
			patches[key] = patches[key].merge(rect) if patches.has(key) else rect
	# Inset every patch so neighbouring rectangles keep a clear paper gap.
	var inset := step * .055
	for key in patches:
		var rect: Rect2 = patches[key]
		var pulse := sin(PI * fraction(changed_at.get(key - 1, -1.), .667))
		var fill: Color = Palette.PATCHES[puzzle.regions[key - 1] - 1]
		if puzzle.invalid.has(key):
			fill = Color(fill, .32)
		draw_style_box(
			style(fill.lightened(.102 * pulse), step * .14),
			rect.grow(-inset + minf(rect.size.x, rect.size.y) * .025 * pulse)
		)
	for i in puzzle.clues:
		number(center(i), str(puzzle.clues[i]), Palette.PUZZLE_INK, roundi(step * .46))
	if preview_visible:
		draw_style_box(
			style(Palette.BOARD_PREVIEW, 8, 2, Palette.PUZZLE_INK), preview_rect.grow(-1.)
		)


func draw_kings():
	var step := tile()
	draw_board_bg()
	var crowns := []
	for i in puzzle.cell_count:
		var fill: Color = Palette.KING_REGIONS[
			(puzzle.regions[i] - 1) % Palette.KING_REGIONS.size()
		]
		draw_rect(cell_rect(i), fill)
		if puzzle.values[i]:
			crowns.append(i)
	draw_grid(Color(Palette.PUZZLE_INK, .30), 1.)
	draw_boundaries(func(i): return puzzle.regions[i], Palette.PUZZLE_INK, 1.6)
	for i in marks:
		if puzzle.values[i]:
			continue
		if not Art.mark(self, "queens_dot", center(i), step * .27, Palette.PUZZLE_INK):
			draw_circle(center(i), step * .135, Palette.PUZZLE_INK, true, -1, true)
	for i in crowns:
		var scale := fraction(changed_at.get(i, -1.), .21)
		for j in crowns:
			if i == j:
				continue
			var dx := absi(i % puzzle.width - j % puzzle.width)
			var dy := absi(i / puzzle.width - j / puzzle.width)
			if not dx or not dy or (dx == 1 and dy == 1) or puzzle.regions[i] == puzzle.regions[j]:
				if not Art.mark(self, "queens_error", center(i), step, Palette.PUZZLE_RED):
					draw_rect(cell_rect(i), Palette.PUZZLE_RED)
				break
		if not Art.mark(self, "queens_crown", center(i), step * .63 * scale, Palette.PUZZLE_INK):
			crown(center(i), step * .62, scale)


func crown(at: Vector2, width: float, scale := 1.):
	var s := width * scale * .5
	var points := PackedVector2Array(
		[
			at + Vector2(-1.0, .68) * s,
			at + Vector2(-1.02, -.38) * s,
			at + Vector2(-.48, .06) * s,
			at + Vector2(0, -.86) * s,
			at + Vector2(.48, .06) * s,
			at + Vector2(1.02, -.38) * s,
			at + Vector2(1.0, .68) * s,
			at + Vector2(.55, .92) * s,
			at + Vector2(0, .74) * s,
			at + Vector2(-.55, .92) * s
		]
	)
	draw_colored_polygon(points, Palette.PUZZLE_INK)


## Flood fill from the spring through mutually open connections.
func wet_cells() -> Dictionary:
	var seen := {}
	var queue := [Vector2i(puzzle.source, 0)]
	while queue:
		var item: Vector2i = queue.pop_front()
		var i := item.x
		if seen.has(i):
			continue
		seen[i] = item.y
		for d in 4:
			var j: int = puzzle.neighbor(i, d)
			if j >= 0 and puzzle.values[i] & (1 << d) and puzzle.values[j] & (1 << ((d + 2) % 4)):
				queue.append(Vector2i(j, item.y + 1))
	return seen


func draw_pipes():
	var step := tile()
	draw_board_bg()
	var wet := wet_cells()
	for i in puzzle.cell_count:
		var at := center(i)
		var angle := -PI * .5 * (1. - fraction(rotations.get(i, -1.)))
		var exits: Array[Vector2] = []
		for d in 4:
			if puzzle.values[i] & (1 << d):
				exits.append(DIRECTIONS[d].rotated(angle))
		var fill := 0.
		if wet.has(i):
			fill = fraction(water_arrival.get(i, -1.), .30)
		if Art.pipe(self, at, step, puzzle.values[i], i == puzzle.source, angle, fill):
			continue
		if exits.size() == 2:
			var points := PackedVector2Array()
			var from := at + exits[0] * step * .5
			var to := at + exits[1] * step * .5
			# Bezier elbows have tangent-aligned mouths and no square junction.
			for sample in 17:
				var t := sample / 16.
				points.append(from.lerp(at, t).lerp(at.lerp(to, t), t))
			draw_channel(points, step, fill)
		else:
			for direction in exits:
				draw_channel(PackedVector2Array([at, at + direction * step * .5]), step, fill)
			draw_circle(at, step * .155, Palette.PUZZLE_INK, true, -1., true)
			draw_circle(
				at,
				step * .11,
				Palette.PUZZLE_BLUE if fill > .5 else Palette.PUZZLE_PAPER,
				true,
				-1.,
				true
			)
		if i == puzzle.source:
			draw_circle(at, step * .20, Palette.PUZZLE_INK, true, -1., true)
			draw_circle(at, step * .135, Palette.PUZZLE_PAPER, true, -1., true)
			if fill > .5:
				draw_circle(at, step * .055, Palette.PUZZLE_BLUE, true, -1., true)


## Draw a rounded ink-and-paper channel and a blue water front along its curve.
func draw_channel(points: PackedVector2Array, step: float, fill: float):
	draw_polyline(points, Palette.PUZZLE_INK, step * .30, true)
	draw_polyline(points, Palette.PUZZLE_PAPER, step * .235, true)
	if fill <= 0.:
		return
	var wet := PackedVector2Array([points[0]])
	var end := fill * (points.size() - 1)
	for index in range(1, points.size()):
		if index <= end:
			wet.append(points[index])
		else:
			wet.append(points[index - 1].lerp(points[index], end - floorf(end)))
			break
	draw_polyline(wet, Palette.PUZZLE_BLUE, step * .17, true)
	if not reduced:
		var position := fposmod(timer * .8, 1.) * (wet.size() - 1)
		var index := mini(floori(position), wet.size() - 2)
		draw_circle(
			wet[index].lerp(wet[index + 1], position - index),
			step * .041,
			Palette.WATER_GLINT,
			true,
			-1.,
			true
		)


## Candidate bond during an atom drag: points from the pressed atom toward the
## nearest atom in the pointer's dominant direction and reports finger reach.
func atom_preview() -> Dictionary:
	if not pressed or start < 0 or not puzzle.clues.has(start):
		return {}
	var origin := center(start)
	var delta := drag_point - origin
	if delta.length() < tile() * .10:
		return {}
	var d := 0
	if absf(delta.x) >= absf(delta.y):
		d = 1 if delta.x > 0. else 3
	else:
		d = 2 if delta.y > 0. else 0
	var target: int = puzzle.next_atom(start, d)
	if target < 0:
		return {}
	var span := center(target) - origin
	var grow := clampf(delta.dot(span) / maxf(1., span.length_squared()), 0., 1.)
	if grow <= .02:
		return {}
	var key: Vector2i = puzzle.edge(start, target)
	return {
		"key": key,
		"start": start,
		"target": target,
		"grow": grow,
		"amount": puzzle.bonds.get(key, 0),
	}


func draw_atoms():
	var step := tile()
	draw_board_bg()
	draw_grid(Palette.PUZZLE_GRID, step * .035)
	var ink := Palette.PUZZLE_INK
	var width := step * .074
	var preview := atom_preview()
	var preview_key: Vector2i = preview.get("key", Vector2i(-1, -1))
	for key in puzzle.bonds:
		if key == preview_key:
			continue
		var amount: int = puzzle.bonds[key]
		var previous: int = bond_previous.get(key, amount)
		var changed := previous != amount
		var t := fraction(bond_growth.get(key, -1.))
		if t <= 0.:
			continue
		var started: float = bond_growth_from.get(key, 0.)
		var progress := lerpf(started, 1., t) if changed else 1.
		var alpha := lerpf(.62, 1., t) if changed else 1.
		var a := center(key.x)
		var b := center(key.y)
		var side := (b - a).normalized().orthogonal() * step * .146
		if amount == 1:
			draw_line(a, a.lerp(b, progress), Color(ink, alpha), width, true)
		else:
			var shift := progress if changed else 1.
			# The first bond slides to one side while the second extends out on
			# the opposite side, keeping the pair symmetric around the centre.
			draw_line(a - side * shift, b - side * shift, ink, width, true)
			draw_line(
				a + side * shift, a.lerp(b, progress) + side * shift, Color(ink, alpha), width, true
			)
	if not preview.is_empty():
		var a := center(preview.start)
		var b := center(preview.target)
		var side := (b - a).normalized().orthogonal() * step * .146
		var grow := smoothstep(0., 1., float(preview.grow))
		var reach := maxf(.04, float(preview.grow))
		var old: int = preview.amount
		if old == 0:
			draw_line(a, a.lerp(b, reach), Color(ink, .62), width, true)
		elif old == 1:
			draw_line(a - side * grow, b - side * grow, ink, width, true)
			draw_line(a + side * grow, a.lerp(b, reach) + side * grow, Color(ink, .62), width, true)
		else:
			var color := Color(ink, lerpf(1., .35, grow))
			draw_line(a - side, b - side, color, width, true)
			draw_line(a + side, b + side, color, width, true)
	for i in puzzle.clues:
		var at := center(i)
		var full: bool = puzzle.values[i] == puzzle.clues[i]
		var over: bool = puzzle.values[i] > puzzle.clues[i]
		if i == selected:
			draw_arc(at, step * .36, 0, TAU, 36, Palette.PUZZLE_BLUE, 3., true)
		if full or over:
			draw_circle(
				at, step * .37, Palette.PUZZLE_RED if over else Palette.PUZZLE_INK, true, -1., true
			)
			number(at, str(puzzle.clues[i]), Palette.PUZZLE_PAPER, roundi(step * .44))
		else:
			draw_circle(at, step * .36, Palette.PUZZLE_PAPER, true, -1., true)
			draw_arc(at, step * .345, 0, TAU, 36, Palette.PUZZLE_INK, step * .044, true)
			number(at, str(puzzle.clues[i]), Palette.PUZZLE_INK, roundi(step * .44))


func draw_arrow_at(at: Vector2, direction: int, step: float, fill: Color, alpha := 1.):
	var axis: Vector2 = DIRECTIONS[direction]
	var side := axis.orthogonal()
	var ink := Color(Palette.PUZZLE_INK, alpha)
	var pigment := Color(fill, alpha)
	var tail := at - axis * step * .22
	var neck := at + axis * step * .12
	draw_line(tail, neck, ink, step * .23, true)
	draw_circle(tail, step * .115, ink, true, -1., true)
	draw_line(tail, neck, pigment, step * .135, true)
	draw_circle(tail, step * .068, pigment, true, -1., true)
	var tip := at + axis * step * .38
	var base := at + axis * step * .06
	draw_colored_polygon(
		PackedVector2Array([tip, base + side * step * .24, base - side * step * .24]), ink
	)
	var inner_tip := at + axis * step * .30
	var inner_base := at + axis * step * .095
	draw_colored_polygon(
		PackedVector2Array(
			[inner_tip, inner_base + side * step * .155, inner_base - side * step * .155]
		),
		pigment
	)


func draw_arrows():
	var step := tile()
	draw_board_bg()
	if puzzle.paths:
		preload("res://ui/arrow_paths.gd").paint(self, step)
		return
	draw_grid(Color(Palette.PUZZLE_INK, .10), 1.)
	for i in puzzle.cell_count:
		if puzzle.values[i]:
			var direction: int = puzzle.values[i] - 1
			var at := center(i)
			if blocked_at.has(i) and timer < blocked_at[i] + BLOCKED_DURATION:
				var stamp: float = blocked_at[i]
				# The straight glyph's point extends .38 cells; stop it at the near
				# edge of the blocking cell or wall, hold, then return to the cell.
				var reach: float = maxf(0., float(puzzle.blocked_distance(i)) - .88)
				var travel := reach * blocked_travel(stamp)
				at += DIRECTIONS[direction] * step * travel
				var impact: float = clampf(
					1. - absf((timer - stamp) / BLOCKED_DURATION - .40) * 6., 0., 1.
				)
				if impact > 0.:
					var hit: Vector2 = center(i) + DIRECTIONS[direction] * step * (reach + .38)
					draw_circle(
						hit, step * .32, Color(Palette.PUZZLE_RED, .30 * impact), true, -1., true
					)
				var fade: float = clampf((timer - stamp) / BLOCKED_DURATION, 0., 1.)
				draw_arrow_at(
					at, direction, step, Palette.PUZZLE_RED.lerp(Palette.PUZZLE_BLUE, fade * fade)
				)
			else:
				draw_arrow_at(at, direction, step, Palette.PUZZLE_BLUE)
		elif cleared_dirs.has(i) and not reduced and timer < arrow_cleared_at.get(i, -1.) + .30:
			var t := clampf((timer - arrow_cleared_at[i]) / .30, 0., 1.)
			var direction: int = cleared_dirs[i] - 1
			var at: Vector2 = (
				center(i) + DIRECTIONS[direction] * step * t * (float(puzzle.width) + .4)
			)
			draw_arrow_at(at, direction, step, Palette.PUZZLE_BLUE, 1. - t)


func draw_snap():
	var step := tile()
	draw_board_bg()
	draw_grid(Color(Palette.PUZZLE_INK, .16), 1.)
	var path: Array = puzzle.path
	if path.size() >= 2:
		var points := PackedVector2Array()
		for index in path.size():
			var cell: int = path[index]
			var at: Vector2 = center(cell)
			if index == path.size() - 1 and not reduced:
				var progress := fraction(changed_at.get(cell, -1.), .18)
				var previous_cell: int = path[index - 1]
				at = center(previous_cell).lerp(at, progress)
			points.append(at)
		for index in range(1, points.size()):
			var shade := float(index) / maxf(1., points.size() - 1)
			var color := SNAP_PATH.lerp(SNAP_PATH_END, shade)
			draw_line(points[index - 1], points[index], color, step * .72, true)
			draw_circle(points[index], step * .36, color, true, -1., true)
		draw_circle(points[0], step * .36, SNAP_PATH, true, -1., true)
	for cell in puzzle.clues:
		var at := center(cell)
		draw_circle(at, step * .24, Palette.PUZZLE_INK, true, -1., true)
		draw_arc(at, step * .24, 0, TAU, 36, Palette.PUZZLE_INK, 2., true)
		number(at, str(puzzle.clues[cell]), Palette.PUZZLE_PAPER, roundi(step * .35))


func draw_mambo():
	draw_board_bg()
	var step := tile()
	var errors: Dictionary = puzzle.error_cells()
	for i in puzzle.cell_count:
		var at := center(i)
		var value: int = puzzle.values[i]
		var scale := lerpf(.6, 1., fraction(changed_at.get(i, -1.), .333))
		var fixed: bool = puzzle.fixed.has(i)
		var fill: Color = [Palette.PUZZLE_PAPER, Palette.PUZZLE_GREEN, Palette.PUZZLE_BLUE][value]
		if not fixed:
			fill = fill.lightened(.29)
		var rect := cell_rect(i).grow(-step * .046)
		var tile := rect.grow(-step * .06)
		if not Art.mark(self, "tango_tile", at, step * .78, fill):
			draw_style_box(style(fill, step * .12), tile)
		if value == 0:
			var outline := Color(Palette.PUZZLE_INK, .30)
			if not Art.mark(self, "tango_tile_frame", at, step * .78, outline):
				draw_style_box(style(Color.TRANSPARENT, step * .12, 2, outline), tile)
		if value == 1:
			if not Art.mark(self, "tango_square", at, step * .42 * scale, Palette.PUZZLE_INK):
				draw_style_box(style(fill, step * .10, 2), rect.grow(-step * .25))
		elif value == 2:
			draw_circle(at, step * .20 * scale, Palette.PUZZLE_INK, true, -1., true)
		if i in errors:
			draw_line(rect.position, rect.end, Palette.PUZZLE_RED, 2.4, true)
	for pair in puzzle.relations:
		var mid: Vector2 = (center(pair.x) + center(pair.y)) * .5
		draw_circle(mid, step * .174, Palette.PUZZLE_PAPER, true, -1., true)
		var same: bool = puzzle.relations[pair] == 1
		if not Art.mark(
			self, "tango_same" if same else "tango_other", mid, step * .27, Palette.PUZZLE_INK
		):
			number(mid, "=" if same else "×", Palette.PUZZLE_INK, roundi(step * .32))


func draw_mosaic():
	draw_board_bg()
	for i in puzzle.cell_count:
		var color_index := clampi(puzzle.values[i] - 1, 0, Palette.MOSAIC_COLORS.size() - 1)
		draw_rect(cell_rect(i), Palette.MOSAIC_COLORS[color_index])
	draw_grid(Color(Palette.PUZZLE_INK, .32), 1.)
	draw_boundaries(func(i: int): return puzzle.values[i], Palette.PUZZLE_INK, 1.5)
