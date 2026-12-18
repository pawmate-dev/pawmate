## Port of Flutter `ProfileDoodlePainter` and `ProfilePlaceholderPainter`.
class_name ProfileDoodleIcon
extends Control

var has_avatar := false
var show_plus := true
var placeholder := false


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(with_avatar := false, plus := true, is_placeholder := false, pixels := 112.0):
	has_avatar = with_avatar
	show_plus = plus
	placeholder = is_placeholder
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(pixels, pixels)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Paints the deterministic seeded crayon artwork; geometry never depends on frame time.
func _draw():
	if placeholder:
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * (size.x / 40.0))
		var placeholder_strokes := CrayonStrokes.new(self, 941)
		placeholder_strokes.stroke_paths(
			[CrayonStrokes.ellipse(Vector2(20, 13.5), 6, 6.5, 20)], PawmateColors.SOFT_BROWN, 2.0
		)
		placeholder_strokes.stroke("M8 35 C9 19 31 19 32 35", PawmateColors.SOFT_BROWN, 2.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * (size.x / 112.0))
	var crayon := CrayonStrokes.new(self, 937)
	crayon.stroke(
		"M56 7 C83 5 106 30 104 57 C107 84 80 107 54 104 C27 106 5 81 8 53 C6 27 29 6 56 7 Z",
		PawmateColors.SOFT_BROWN,
		3.2
	)
	if show_plus:
		var center := Vector2(92, 91) if has_avatar else Vector2(56, 56)
		if has_avatar:
			draw_circle(center, 15, PawmateColors.PAPER)
		var extent := 8.0 if has_avatar else 15.0
		(
			crayon
			. stroke(
				(
					"M%.1f %.1f L%.1f %.1f M%.1f %.1f L%.1f %.1f"
					% [
						center.x - extent,
						center.y,
						center.x + extent,
						center.y,
						center.x,
						center.y - extent,
						center.x,
						center.y + extent,
					]
				),
				PawmateColors.ROSE,
				3.4
			)
		)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
