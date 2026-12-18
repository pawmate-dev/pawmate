## Port of Flutter `MessageStatusIcon` / `MessageStatusPainter`.
class_name MessageStatusIcon
extends Control

const DELIVERIES = ["sending", "failed", "sent", "read"]
var delivery := "sent"


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(status := "sent"):
	delivery = status
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(22.0 if delivery == "read" else 16.0, 16.0)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Paints the deterministic seeded crayon artwork; geometry never depends on frame time.
func _draw():
	var marks := CrayonStrokes.new(self, 2909 + DELIVERIES.find(delivery) * 31)
	var tint := PawmateColors.ERROR if delivery == "failed" else PawmateColors.SOFT_BROWN
	match delivery:
		"failed":
			marks.stroke("M8 2 L8 9", tint, 2.2)
			marks.stroke_paths([CrayonStrokes.ellipse(Vector2(8, 13), 1, 1, 12)], tint, 1.6)
		"sent", "read":
			var offsets := [0.0, 6.0] if delivery == "read" else [0.0]
			for dx in offsets:
				marks.stroke("M%d 8 L%d 12 L%d 3" % [2 + dx, 6 + dx, 14 + dx], tint, 1.8)
		"sending":
			marks.stroke_paths([CrayonStrokes.ellipse(Vector2(8, 8), 6, 6, 24)], tint, 1.4)
			marks.stroke("M8 5 L8 8 L10 9", tint, 1.4)
