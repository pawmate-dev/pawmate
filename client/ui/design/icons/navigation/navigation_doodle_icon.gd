## Port of Flutter `NavigationDoodleIcon` / `NavigationDoodlePainter`.
class_name NavigationDoodleIcon
extends Control

const SYMBOLS = ["chat", "games", "life"]
var symbol := "chat"
var selected := false
var focused := false


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(key := "chat", is_selected := false, is_focused := false, pixels := 48.0):
	symbol = key
	selected = is_selected
	focused = is_focused
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(pixels, pixels)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Paints the deterministic seeded crayon artwork; geometry never depends on frame time.
func _draw():
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * (size.x / 64.0))
	var crayon := CrayonStrokes.new(self, 1709 + SYMBOLS.find(symbol) * 127)
	var accent := PawmateColors.ROSE
	if symbol == "games":
		accent = PawmateColors.LAVENDER
	elif symbol == "life":
		accent = PawmateColors.MINT
	if selected:
		crayon.wash_paths([CrayonStrokes.ellipse(Vector2(32.5, 30), 23.5, 20, 32)], accent)
		crayon.stroke("M21 57 Q33 59 44 56", PawmateColors.INK, 2.8)
	var ink := PawmateColors.INK if selected else PawmateColors.SOFT_BROWN
	match symbol:
		"chat":
			(
				crayon
				. stroke(
					"M15 15 C26 12 46 13 50 21 C55 29 53 41 44 44 Q34 47 26 43 L15 50 L18 40 C7 35 7 20 15 15 Z",
					ink,
					2.8
				)
			)
			for x in [23.0, 32.0, 41.0]:
				crayon.stroke_paths([CrayonStrokes.ellipse(Vector2(x, 29), 1.4, 1.4, 12)], ink, 2.0)
		"games":
			(
				crayon
				. stroke(
					"M21 20 Q15 18 12 29 C6 44 10 51 18 44 L25 38 Q32 40 39 38 C48 49 56 49 53 36 Q51 19 43 20 Q32 23 21 20 Z",
					ink,
					2.8
				)
			)
			crayon.stroke("M18 30 L28 31 M23 26 L23 36", ink, 2.5)
			for point in [Vector2(42, 28), Vector2(46, 34)]:
				crayon.stroke_paths([CrayonStrokes.ellipse(point, 1.7, 1.7, 12)], ink, 2.0)
			(
				crayon
				. stroke_paths(
					[
						CrayonStrokes.ellipse(Vector2(29.5, 12), 4.5, 3.0, 16),
						CrayonStrokes.ellipse(Vector2(35.5, 12), 4.5, 3.0, 16),
					],
					ink,
					2.0
				)
			)
		"life":
			(
				crayon
				. stroke(
					"M16 14 L45 13 Q49 14 48 19 L49 46 Q48 50 43 49 L16 50 Q13 48 14 44 L14 19 Q13 15 16 14 Z M21 15 L22 49",
					ink,
					2.7
				)
			)
			crayon.stroke("M31 39 Q33 30 41 24 Q44 37 33 36 Q26 33 27 28 Q35 27 35 33", ink, 2.2)
	if focused:
		crayon.stroke_paths(
			[CrayonStrokes.rrect(Rect2(3, 3, 58, 58), 12, 6)], PawmateColors.INK, 1.8
		)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
