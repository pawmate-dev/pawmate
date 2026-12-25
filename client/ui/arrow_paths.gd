## Animate the original curved arrows by advancing a fixed length window
## over the tail-to-head polyline. Never translate bends through neighbours.
extends RefCounted
const C = preload("res://ui/design/theme/colors.gd")


static func paint(view, step: float):
	var puzzle = view.puzzle
	for tip in puzzle.paths:
		var path: PackedInt32Array = puzzle.paths[tip]
		var travel := 0.
		var tint := C.PUZZLE_GOLD if puzzle.hint == tip else C.PUZZLE_INK
		if not puzzle.values[tip]:
			if view.reduced or not view.arrow_cleared_at.has(tip):
				continue
			var t: float = view.fraction(view.arrow_cleared_at[tip], .34)
			if t >= 1.:
				continue
			travel = t * (path.size() + maxi(puzzle.width, puzzle.height))
		elif view.blocked_at.has(tip):
			var stamp: float = view.blocked_at[tip]
			if view.timer < stamp + view.BLOCKED_DURATION:
				# The arrowhead extends .32 cells past the sampled head; stop it at
				# the near edge of the blocking cell or wall before returning.
				var reach: float = maxf(0., float(puzzle.blocked_distance(tip)) - .82)
				travel = reach * view.blocked_travel(stamp)
				tint = C.PUZZLE_RED
		var axis: Vector2 = (view.center(tip) - view.center(path[-2])).normalized()
		var tail: Vector2 = sample(view, path, axis, step, travel)
		var points := PackedVector2Array([tail])
		for i in range(floori(travel) + 1, path.size() - 1):
			var mid: Vector2 = view.center(path[i])
			var a := mid.move_toward(points[-1], minf(step * .27, mid.distance_to(points[-1]) * .5))
			var b := mid.move_toward(view.center(path[i + 1]), step * .27)
			points.append(a)
			for j in range(1, 5):
				var u := j * .25
				points.append(a.lerp(mid, u).lerp(mid.lerp(b, u), u))
		var head: Vector2 = view.center(tip) + axis * step * travel
		points.append(head)
		view.draw_polyline(points, tint, step * .22, true)
		view.draw_circle(tail, step * .11, tint, true, -1, true)
		var side := axis.orthogonal() * step * .30
		var base := head - axis * step * .21
		view.draw_colored_polygon(
			PackedVector2Array([head + axis * step * .32, base + side, base - side]), tint
		)


## Beyond the final cell the exit ray continues in the last direction.
static func sample(view, path: PackedInt32Array, axis: Vector2, step: float, t: float) -> Vector2:
	var i := floori(t)
	if i >= path.size() - 1:
		return view.center(path[-1]) + axis * step * (t - path.size() + 1)
	return view.center(path[i]).lerp(view.center(path[i + 1]), t - i)
