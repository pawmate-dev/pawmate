## Port of Flutter `HanddrawnCard`: paper surface, ink outline, offset shadow.
class_name HanddrawnCard
extends PanelContainer

var color := PawmateColors.CARD


## Builds the paper StyleBoxFlat with Flutter's asymmetric radii, 2px ink border and (3,4) shadow.
static func stylebox(
	fill := PawmateColors.CARD,
	border_color := PawmateColors.INK,
	border_width := 2,
	padding := 20.0,
	edges: Variant = null
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.corner_radius_top_left = 18
	box.corner_radius_top_right = 14
	box.corner_radius_bottom_right = 20
	box.corner_radius_bottom_left = 13
	box.shadow_color = Color(PawmateColors.INK, 38.0 / 255.0)
	box.shadow_offset = Vector2(3, 4)
	box.shadow_size = 0
	if edges is Array:
		var inset := Vector4(edges[0], edges[1], edges[2], edges[3])
		box.content_margin_left = inset.x
		box.content_margin_top = inset.y
		box.content_margin_right = inset.z
		box.content_margin_bottom = inset.w
	else:
		box.set_content_margin_all(padding)
	return box


## Builds the ported Flutter widget with the same child hierarchy, spacing and paint order.
func _init(fill := PawmateColors.CARD, padding := 20.0, edges: Variant = null):
	color = fill
	add_theme_stylebox_override("panel", stylebox(fill, PawmateColors.INK, 2, padding, edges))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
