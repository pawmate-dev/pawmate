## Miniature playable motifs on a softly squared paper tile. Paths use an
## 80-unit drawing grid, while numbers stay native, scalable Godot labels.
extends Control
const C = preload("res://ui/design/theme/colors.gd")
const GAMES = ["shikaku", "arrows", "kings", "pipes", "snap", "atoms", "mambo", "mosaic"]
var game: String


func _init(key: String):
	game = key
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(layout_numbers)
	if game == "shikaku":
		digit(2, Vector2(13, 29))
		digit(4, Vector2(51, 29))
		digit(3, Vector2(40, 68))
	elif game == "atoms":
		digit(2, Vector2(22, 22))
		digit(3, Vector2(58, 22), true)
		digit(1, Vector2(58, 58), true)


## Values illustrate cell counts and bond degrees. The enclosing button
## already exposes the translated game name to assistive technology.
func digit(value: int, at: Vector2, reverse := false):
	var label := Label.new()
	label.text = str(value)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", PawmateTheme.font(700))
	label.add_theme_color_override("font_color", C.CARD if reverse else C.PUZZLE_INK)
	label.set_meta("anchor", at)
	add_child(label)


func layout_numbers():
	var unit := minf(size.x, size.y) / 80.
	for label in get_children():
		label.add_theme_font_size_override(
			"font_size", maxi(6, roundi(unit * (15 if game == "shikaku" else 13)))
		)
		label.reset_size()
		label.position = (
			(size - Vector2.ONE * unit * 80.) * .5
			+ label.get_meta("anchor") * unit
			- label.size * .5
		)
	queue_redraw()


## Use a sampled squircle so the silhouettes are recognisable at 36 px.
static func outline() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 96:
		var a := TAU * i / 96.
		points.append(
			(
				Vector2(40, 40)
				+ (
					37.
					* Vector2(
						signf(cos(a)) * pow(absf(cos(a)), .5), signf(sin(a)) * pow(absf(sin(a)), .5)
					)
				)
			)
		)
	return points


func patch(shape: PackedVector2Array, r: Rect2, c: Color):
	var box := PackedVector2Array(
		[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	)
	for region in Geometry2D.intersect_polygons(shape, box):
		draw_colored_polygon(region, c)


func stroke(path: PackedVector2Array, width := 1.65, ink := C.PUZZLE_INK):
	draw_polyline(path, ink, width, true)


## Round joins and caps keep bent arrows and the Snap path legible at 36 px.
func thick(path: PackedVector2Array, width: float, color: Color):
	stroke(path, width, color)
	for point in path:
		draw_circle(point, width * .5, color, true, -1, true)


func head(tip: Vector2, direction: Vector2, size: float, color: Color):
	var side := direction.orthogonal() * size
	draw_colored_polygon(
		PackedVector2Array(
			[tip, tip - direction * size * 1.35 + side, tip - direction * size * 1.35 - side]
		),
		color
	)


func grid_marks(spacing: float, alpha := .12):
	for index in range(1, 4):
		var at := index * spacing
		draw_line(Vector2(at, 4), Vector2(at, 76), Color(C.PUZZLE_INK, alpha), 1.)
		draw_line(Vector2(4, at), Vector2(76, at), Color(C.PUZZLE_INK, alpha), 1.)


func _draw():
	var unit := minf(size.x, size.y) / 80.
	draw_set_transform((size - Vector2.ONE * 80. * unit) * .5, 0, Vector2.ONE * unit)
	var shape := outline()
	draw_colored_polygon(shape, C.PUZZLE_PAPER)
	match game:
		"shikaku":
			draw_colored_polygon(shape, C.PUZZLE_BLUE)
			patch(shape, Rect2(0, 0, 24, 57), C.PUZZLE_RED)
			patch(shape, Rect2(24, 0, 56, 57), C.PUZZLE_GOLD)
			stroke([Vector2(3, 57), Vector2(77, 57)])
			stroke([Vector2(24, 4), Vector2(24, 57)])
		"arrows":
			var blue: Array[Vector2] = [Vector2(15, 64), Vector2(15, 22), Vector2(54, 22)]
			thick(PackedVector2Array(blue), 7.5, C.PUZZLE_BLUE)
			head(Vector2(69, 22), Vector2.RIGHT, 8., C.PUZZLE_BLUE)
			var dark: Array[Vector2] = [Vector2(65, 38), Vector2(65, 59), Vector2(39, 59)]
			thick(PackedVector2Array(dark), 6.5, C.PUZZLE_INK)
			head(Vector2(25, 59), Vector2.LEFT, 7., C.PUZZLE_INK)
			thick(PackedVector2Array([Vector2(46, 40), Vector2(46, 50)]), 6., C.PUZZLE_INK)
			head(Vector2(46, 64), Vector2.DOWN, 7., C.PUZZLE_INK)
		"kings":
			draw_colored_polygon(shape, C.PUZZLE_GOLD)
			patch(shape, Rect2(40, 0, 40, 40), C.PUZZLE_LILAC)
			stroke([Vector2(40, 3), Vector2(40, 77)])
			stroke([Vector2(3, 40), Vector2(77, 40)])
			for p in [Vector2(21, 22), Vector2(58, 58)]:
				draw_circle(p, 3.4, C.PUZZLE_INK, true, -1, true)
			draw_colored_polygon(
				PackedVector2Array(
					[
						Vector2(49, 17),
						Vector2(55, 21),
						Vector2(59, 13),
						Vector2(63, 21),
						Vector2(69, 17),
						Vector2(67, 29),
						Vector2(51, 29)
					]
				),
				C.PUZZLE_INK
			)
		"pipes":
			for w in [15., 11.5]:
				var color := C.PUZZLE_INK if w > 12 else C.PUZZLE_BLUE
				stroke(
					[
						Vector2(40, 21),
						Vector2(21, 21),
						Vector2(21, 55),
						Vector2(23, 58),
						Vector2(56, 58),
						Vector2(59, 55),
						Vector2(59, 40)
					],
					w,
					color
				)
				draw_circle(Vector2(21, 21), w * .5 + 5, color, true, -1, true)
			draw_circle(Vector2(21, 21), 6, C.PUZZLE_INK, true, -1, true)
			draw_circle(Vector2(21, 21), 4.5, C.PUZZLE_PAPER, true, -1, true)
			stroke(
				[Vector2(40, 3), Vector2(40, 29), Vector2(43, 35), Vector2(50, 40), Vector2(77, 40)]
			)
			stroke([Vector2(54, 4), Vector2(54, 26), Vector2(76, 26)])
			stroke([Vector2(40, 40), Vector2(40, 77)], 1.)
			stroke([Vector2(3, 40), Vector2(40, 40)], 1.)
		"snap":
			grid_marks(19.)
			var snap := PackedVector2Array(
				[
					Vector2(55, 20),
					Vector2(30, 20),
					Vector2(24, 26),
					Vector2(24, 34),
					Vector2(30, 40),
					Vector2(50, 40),
					Vector2(56, 46),
					Vector2(56, 54),
					Vector2(50, 60),
					Vector2(25, 60)
				]
			)
			thick(snap, 15., C.PUZZLE_INK)
			thick(snap, 9.5, C.PUZZLE_PURPLE)
		"atoms":
			for i in [22, 58]:
				draw_line(Vector2(i, 4), Vector2(i, 76), C.BORDER, 1., true)
				draw_line(Vector2(4, i), Vector2(76, i), C.BORDER, 1., true)
			for y in [19, 25]:
				draw_line(Vector2(22, y), Vector2(58, y), C.PUZZLE_INK, 2., true)
			draw_line(Vector2(58, 22), Vector2(58, 58), C.PUZZLE_INK, 2., true)
			for p in [Vector2(22, 22), Vector2(58, 22), Vector2(58, 58)]:
				draw_circle(p, 10., C.PUZZLE_RED if p.y > 30 else C.PUZZLE_INK, true, -1, true)
				draw_circle(p, 8., C.PUZZLE_PAPER if p.x < 30 else C.PUZZLE_INK, true, -1, true)
		"mambo":
			patch(shape, Rect2(0, 0, 40, 40), C.PUZZLE_BLUE)
			patch(shape, Rect2(40, 40, 40, 40), C.PUZZLE_GREEN)
			draw_line(Vector2(40, 4), Vector2(40, 76), C.PUZZLE_INK, 1.6, true)
			draw_line(Vector2(4, 40), Vector2(76, 40), C.PUZZLE_INK, 1.6, true)
			draw_circle(Vector2(20, 20), 7.2, C.PUZZLE_INK, true, -1, true)
			thick(
				PackedVector2Array(
					[
						Vector2(53, 54),
						Vector2(67, 54),
						Vector2(67, 68),
						Vector2(53, 68),
						Vector2(53, 54)
					]
				),
				3.,
				C.PUZZLE_INK
			)
		"mosaic":
			patch(shape, Rect2(12, 12, 56, 56), C.PUZZLE_PAPER)
			var cells := [
				[0, 0, "red"],
				[1, 0, "red"],
				[2, 0, "red"],
				[3, 0, "red"],
				[0, 1, "red"],
				[1, 1, "blue"],
				[2, 1, "blue"],
				[3, 1, "blue"],
				[0, 2, "red"],
				[1, 2, "blue"],
				[2, 2, "blue"],
				[3, 2, "blue"],
				[0, 3, "purple"],
				[1, 3, "purple"],
				[2, 3, "purple"],
				[3, 3, "blue"]
			]
			var colors := {"red": C.PUZZLE_RED, "blue": C.PUZZLE_BLUE, "purple": C.LAVENDER}
			patch(shape, Rect2(14, 14, 52, 52), C.PUZZLE_INK)
			for cell in cells:
				var px: float = 16. + cell[0] * 12.5
				var py: float = 16. + cell[1] * 12.5
				patch(shape, Rect2(px, py, 11.5, 11.5), colors[cell[2]])
			for index in range(1, 4):
				var at := 16. + index * 12.4
				draw_line(Vector2(at, 14), Vector2(at, 66), C.PUZZLE_INK, 1.2)
				draw_line(Vector2(14, at), Vector2(66, at), C.PUZZLE_INK, 1.2)
	shape.append(shape[0])
	stroke(shape, 2.)
