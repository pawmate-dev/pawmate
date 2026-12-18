## Port of Flutter `CrayonStrokes`: seeded dry-wax pressure, grain and gaps.
class_name CrayonStrokes
extends RefCounted

var canvas: CanvasItem
var rng := RandomNumberGenerator.new()


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(target: CanvasItem, seed_value: int):
	canvas = target
	rng.seed = seed_value


## Flattens the compact SVG-like path DSL into closed/open subpath polylines.
## M/L/Q/C/Z are move, line, quadratic, cubic and close; coordinates live in
## the source widget space and are scaled by the caller.
static func parse_path(commands: String, offset := Vector2.ZERO, factor := 1.0) -> Array:
	var paths: Array = []
	var points := PackedVector2Array()
	var tokens := commands.split(" ", false)
	var i := 0
	var current := Vector2.ZERO
	while i < tokens.size():
		var op := tokens[i][0]
		tokens[i] = tokens[i].substr(1)
		if op == "Z":
			if points.size() > 0:
				points.append(points[0])
				paths.append(points)
			points = PackedVector2Array()
			i += 1
			continue
		var arity: int = {"M": 1, "L": 1, "Q": 2, "C": 3}[op]
		var args: Array[Vector2] = []
		for _arg in arity:
			args.append(offset + Vector2(float(tokens[i]), float(tokens[i + 1])) * factor)
			i += 2
		if op == "M":
			if points.size() > 1:
				paths.append(points)
			points = PackedVector2Array()
			points.append(args[0])
			current = args[0]
		elif op == "L":
			points.append(args[0])
			current = args[0]
		elif op == "Q":
			var p0 := current
			var c := args[0]
			var p1 := args[1]
			for step in range(1, 17):
				var t := step / 16.0
				points.append(p0.lerp(c, t).lerp(c.lerp(p1, t), t))
			current = p1
		elif op == "C":
			var p0 := current
			var c1 := args[0]
			var c2 := args[1]
			var p1 := args[2]
			for step in range(1, 17):
				var t := step / 16.0
				var u := 1.0 - t
				points.append(
					(
						p0 * (u * u * u)
						+ c1 * (3.0 * u * u * t)
						+ c2 * (3.0 * u * t * t)
						+ p1 * (t * t * t)
					)
				)
			current = p1
	if points.size() > 1:
		paths.append(points)
	return paths


## Builds a closed ellipse polyline used by the ported oval paths.
static func ellipse(center: Vector2, rx: float, ry: float, segments := 24) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in segments + 1:
		var angle := TAU * index / segments
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	return points


## Builds a closed rounded-rectangle polyline matching Flutter RRect outlines.
static func rrect(rect: Rect2, radius: float, segments := 6) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners := [
		[Vector2(rect.end.x - radius, rect.position.y + radius), -PI / 2],
		[Vector2(rect.end.x - radius, rect.end.y - radius), 0.0],
		[Vector2(rect.position.x + radius, rect.end.y - radius), PI / 2],
		[Vector2(rect.position.x + radius, rect.position.y + radius), PI],
	]
	for corner in corners:
		for step in segments + 1:
			points.append(
				corner[0] + Vector2.from_angle(corner[1] + PI / 2 * step / segments) * radius
			)
	points.append(points[0])
	return points


## Returns the point and unit tangent at a given arc length along a flattened polyline.
func _sample(path: PackedVector2Array, distance: float) -> Array:
	var remaining := maxf(distance, 0.0)
	for index in range(1, path.size()):
		var a := path[index - 1]
		var b := path[index]
		var delta := b - a
		var length := delta.length()
		if length <= 0.0001:
			continue
		if remaining <= length:
			return [a + delta * (remaining / length), delta / length]
		remaining -= length
	var last := path[path.size() - 1]
	var previous := path[path.size() - 2]
	return [last, (last - previous).normalized()]


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _path_length(path: PackedVector2Array) -> float:
	var total := 0.0
	for index in range(1, path.size()):
		total += path[index - 1].distance_to(path[index])
	return total


## Samples each path every 1.8px: seeded pressure, normal drift, ~4.5% dry gaps and a second translucent edge line for wax grain.
func stroke_paths(paths: Array, color: Color, width := 2.8) -> void:
	for path in paths:
		var total := _path_length(path)
		var distance := 0.0
		while distance < total:
			var start := _sample(path, distance)
			var finish := _sample(path, minf(distance + 1.9, total))
			var normal := Vector2(-start[1].y, start[1].x)
			var pressure := 0.72 + rng.randf() * 0.45
			var drift: Vector2 = normal * ((rng.randf() - 0.5) * 0.75)
			if rng.randf() > 0.045:
				var alpha := (155 + rng.randi_range(0, 84)) / 255.0
				canvas.draw_line(
					start[0] + drift,
					finish[0] + drift,
					Color(color.r, color.g, color.b, alpha),
					width * pressure,
					true
				)
			var edge_alpha := (45 + rng.randi_range(0, 79)) / 255.0
			var edge_width := 0.45 + rng.randf() * 0.7
			var edge: Vector2 = normal * (width * (rng.randf() - 0.5))
			canvas.draw_line(
				start[0] + edge,
				finish[0] + edge,
				Color(color.r, color.g, color.b, edge_alpha),
				edge_width,
				true
			)
			distance += 1.8


## Strokes a path DSL string with the seeded crayon renderer.
func stroke(
	commands: String, color: Color, width := 2.8, offset := Vector2.ZERO, factor := 1.0
) -> void:
	stroke_paths(parse_path(commands, offset, factor), color, width)


## Draws a 38/255 fill, diagonal clipped hatching every 4.5px and 100 pigment dots clipped by point-in-polygon tests.
func wash(path: PackedVector2Array, color: Color) -> void:
	var bounds := Rect2(path[0], Vector2.ZERO)
	for point in path:
		bounds = bounds.expand(point)
	canvas.draw_colored_polygon(path, Color(color.r, color.g, color.b, 38.0 / 255.0))
	var y := bounds.position.y
	while y < bounds.end.y + 12.0:
		var alpha := (45 + rng.randi_range(0, 44)) / 255.0
		var line := PackedVector2Array(
			[
				Vector2(bounds.position.x, y),
				Vector2(bounds.end.x, y - 9.0 + rng.randf()),
			]
		)
		for section in Geometry2D.intersect_polyline_with_polygon(line, path):
			canvas.draw_polyline(section, Color(color.r, color.g, color.b, alpha), 3.2, true)
		y += 4.5
	for _index in 100:
		var point := (
			bounds.position + Vector2(rng.randf() * bounds.size.x, rng.randf() * bounds.size.y)
		)
		if Geometry2D.is_point_in_polygon(point, path):
			var alpha := (70 + rng.randi_range(0, 69)) / 255.0
			canvas.draw_circle(
				point, 0.3 + rng.randf() * 0.6, Color(color.r, color.g, color.b, alpha)
			)


## Applies wash() to every subpath in a parsed path.
func wash_paths(paths: Array, color: Color) -> void:
	for path in paths:
		wash(path, color)
