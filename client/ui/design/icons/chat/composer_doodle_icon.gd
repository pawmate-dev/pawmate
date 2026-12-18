## Port of Flutter `ComposerDoodleIcon` / `ComposerDoodlePainter`.
class_name ComposerDoodleIcon
extends Control

const SYMBOLS = {
	"close": "M7 7 L25 25 M25 7 L7 25",
	"save": "M16 3 L16 22 M9 15 L16 22 L23 15 M5 22 L5 28 L27 28 L27 22",
	"add": "M5 16 L27 16 M16 5 L16 27",
	"stickers":
	"M8 4 Q3 4 3 10 L4 24 Q4 28 10 28 L22 28 L29 20 L28 9 Q28 3 22 4 Z M22 28 L22 21 L29 20 M9 12 L10 12 M21 12 L22 12 M10 18 Q16 24 21 18",
	"send": "M4 5 L29 16 L4 27 L9 16 Z M9 16 L29 16",
	"file": "M8 3 L21 3 L27 10 L27 29 L7 28 Z M21 3 L20 11 L27 10 M12 17 L22 17 M12 22 L21 23",
	"photo": "M4 6 L28 5 L29 27 L3 26 Z M4 23 L12 15 L18 21 L23 16 L29 24",
}
var symbol := "add"
var enabled := true


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(key := "add", active := true, pixels := 28.0):
	symbol = key
	enabled = active
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(pixels, pixels)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Paints the deterministic seeded crayon artwork; geometry never depends on frame time.
func _draw():
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * (size.x / 32.0))
	var strokes := CrayonStrokes.new(self, 4001 + SYMBOLS.keys().find(symbol) * 97)
	var tint := PawmateColors.INK if enabled else Color(PawmateColors.SOFT_BROWN, 120.0 / 255.0)
	strokes.stroke(SYMBOLS[symbol], tint, 2.0)
	if symbol == "photo":
		# Flutter adds a 5x5 oval around (20.5, 11.5).
		strokes.stroke_paths([CrayonStrokes.ellipse(Vector2(20.5, 11.5), 2.5, 2.5)], tint, 2.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
