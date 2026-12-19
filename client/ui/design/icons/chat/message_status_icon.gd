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


## Small delivery glyphs maintain their shape at chat text size.
func _draw():
	var tint := PawmateColors.ERROR if delivery == "failed" else PawmateColors.SOFT_BROWN
	match delivery:
		"failed":
			draw_line(Vector2(8, 2), Vector2(8, 9), tint, 2, true)
			draw_circle(Vector2(8, 13), 1.25, tint)
		"sent", "read":
			for dx in [0, 6] if delivery == "read" else [0]:
				draw_polyline(
					PackedVector2Array(
						[Vector2(2 + dx, 8), Vector2(6 + dx, 12), Vector2(14 + dx, 3)]
					),
					tint,
					1.8,
					true
				)
		"sending":
			draw_arc(Vector2(8, 8), 6, 0, TAU, 28, tint, 1.5, true)
			draw_polyline(
				PackedVector2Array([Vector2(8, 4), Vector2(8, 8), Vector2(11, 9)]), tint, 1.5, true
			)
