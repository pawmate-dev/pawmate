## A flat paper panel with optional per-edge padding.
class_name ClayCard
extends PanelContainer

var color := PawmateColors.CARD


## The same fine keyline surrounds full modals and inset cards.
static func stylebox(
	fill := PawmateColors.CARD, padding := 20.0, edges: Variant = null
) -> StyleBoxFlat:
	var box := PawmateColors.surface(fill, 20 if padding == 6 else 14, 2)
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
	add_theme_stylebox_override("panel", stylebox(fill, padding, edges))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
