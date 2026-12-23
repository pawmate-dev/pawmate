## Miniature playable motifs on a softly squared paper tile. Paths use an
## 80-unit drawing grid, while numbers stay native, scalable Godot labels.
extends Control
const C = preload("res://ui/design/theme/colors.gd")
const GAMES = ["shikaku", "kings", "pipes", "atoms"]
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
	shape.append(shape[0])
	stroke(shape, 2.)
