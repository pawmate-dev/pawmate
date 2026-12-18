## Port of Flutter `AccessDoodleIcon` / `_AccessPainter`.
class_name AccessDoodleIcon
extends Control

const SYMBOLS = ["createInvitation", "acceptInvitation", "restoreHome", "addDevice"]
var symbol := "createInvitation"
var color := PawmateColors.ROSE
var semantic_label := ""


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(key := "createInvitation", pixels := 80.0, tint := PawmateColors.ROSE):
	symbol = key
	color = tint
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(pixels, pixels)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accessibility_name = semantic_label


## Builds the scaled journal-heart path used by invite icons.
func _heart_path(x: float, y: float, scale: float) -> String:
	return (
		"M%.2f %.2f C%.2f %.2f %.2f %.2f %.2f %.2f L%.2f %.2f L%.2f %.2f C%.2f %.2f %.2f %.2f %.2f %.2f Z"
		% [
			x,
			y + 5 * scale,
			x - 12 * scale,
			y - 7 * scale,
			x - 21 * scale,
			y + 8 * scale,
			x - 10 * scale,
			y + 17 * scale,
			x,
			y + 25 * scale,
			x + 12 * scale,
			y + 15 * scale,
			x + 21 * scale,
			y + 5 * scale,
			x + 10 * scale,
			y - 7 * scale,
			x,
			y + 5 * scale,
		]
	)


## Paints the deterministic seeded crayon artwork; geometry never depends on frame time.
func _draw():
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * (size.x / 96.0))
	var crayon := CrayonStrokes.new(self, 410 + SYMBOLS.find(symbol) * 97)
	match symbol:
		"createInvitation":
			var envelope := "M12 37 L68 35 L70 74 Q39 77 14 73 Z"
			crayon.wash_paths(CrayonStrokes.parse_path(envelope), color)
			crayon.stroke(envelope, PawmateColors.INK)
			crayon.stroke("M13 38 L41 59 L68 36", PawmateColors.INK)
			crayon.stroke("M15 72 L31 55 M51 54 L69 72", PawmateColors.INK, 1.8)
			var heart := _heart_path(73, 10, 0.64)
			crayon.wash_paths(CrayonStrokes.parse_path(heart), color)
			crayon.stroke(heart, PawmateColors.INK, 2.3)
			crayon.stroke("M67 53 Q86 51 85 36 M79 41 L85 34 L90 41", PawmateColors.INK)
		"acceptInvitation":
			var open := "M15 44 L47 17 L80 42 L77 77 Q47 80 18 76 Z"
			crayon.wash_paths(CrayonStrokes.parse_path(open), color)
			crayon.stroke(open, PawmateColors.INK)
			var note := "M28 29 L65 27 L67 58 L28 59 Z"
			for path in CrayonStrokes.parse_path(note):
				draw_colored_polygon(path, PawmateColors.CARD)
			crayon.stroke(note, PawmateColors.INK, 2.3)
			var heart := _heart_path(47, 32, 0.55)
			crayon.wash_paths(CrayonStrokes.parse_path(heart), color)
			crayon.stroke(heart, PawmateColors.INK, 2.0)
			crayon.stroke("M16 45 L47 66 L79 43 M19 75 L37 60 M58 59 L77 76", PawmateColors.INK)
		"restoreHome":
			var box := "M19 46 L75 44 L73 78 Q46 82 21 77 Z"
			crayon.wash_paths(CrayonStrokes.parse_path(box), color)
			crayon.stroke(box, PawmateColors.INK)
			crayon.stroke("M15 44 L19 34 L77 32 L81 44 Z", PawmateColors.INK)
			crayon.stroke_paths(
				[CrayonStrokes.ellipse(Vector2(39.5, 61.5), 7.5, 7.5)], PawmateColors.INK
			)
			crayon.stroke("M47 61 L64 61 L64 68 M57 61 L57 67", PawmateColors.INK)
			crayon.stroke("M26 24 C29 6 60 6 68 23 M69 13 L69 25 L58 22", PawmateColors.INK)
		"addDevice":
			var laptop := "M13 24 L64 22 L66 61 L14 63 Z"
			crayon.wash_paths(CrayonStrokes.parse_path(laptop), color)
			crayon.stroke(laptop, PawmateColors.INK)
			crayon.stroke("M13 62 L7 72 Q37 77 72 71 L66 61", PawmateColors.INK)
			var phone := "M59 38 Q57 36 57 41 L58 79 Q70 82 82 79 L82 38 Z"
			for path in CrayonStrokes.parse_path(phone):
				draw_colored_polygon(path, PawmateColors.CARD)
			crayon.wash_paths(CrayonStrokes.parse_path(phone), color)
			crayon.stroke(phone, PawmateColors.INK)
			crayon.stroke("M65 43 L74 43 M65 74 L74 74", PawmateColors.INK, 1.8)
			crayon.stroke("M72 11 L72 27 M64 19 L80 19", PawmateColors.INK)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
