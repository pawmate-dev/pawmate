## Atlas coordinates are measured in Unity's untrimmed 150 px pipe cell.
## Rotation happens about the cell centre, not the cropped sprite centre.
extends RefCounted
const Art = preload("res://games/catalog.gd")
const C = preload("res://ui/design/theme/colors.gd")
const PARTS = {8: "end", 10: "straight", 12: "elbow", 7: "t", 15: "cross"}


## The smaller outlet masks share the same left or bottom edge with
## their outline. Preserve this anchor when the inlet is on a corner.
static func pipe(
	view: Control, at: Vector2, step: float, mask: int, source: bool, angle: float, fill: float
) -> bool:
	if not Art.available():
		return false
	for turn in 4:
		if mask in PARTS:
			break
		mask = (mask >> 1) | ((mask & 1) << 3)
		angle += PI * .5
	if mask not in PARTS:
		return false
	var prefix := "pipes_source_" if source else "pipes_"
	var key: String = prefix + PARTS[mask]
	var body := Art.sprite(key + "_center")
	var outline := Art.sprite(key if key == "pipes_source_elbow" else key + "_stroke")
	if not body or not outline:
		return false
	view.draw_set_transform(at, angle, Vector2.ONE * (step / 150.))
	for tex in [body, outline]:
		var pos: Vector2 = -tex.get_size() * .5
		if mask in [8, 12]:
			pos.x = -75.
		if mask == 12:
			pos.y = 75. - tex.get_height()
		if mask == 7:
			pos.x = 75. - tex.get_width()
		var tint := C.PUZZLE_INK if tex == outline else C.PUZZLE_PAPER.lerp(C.PUZZLE_BLUE, fill)
		view.draw_texture(tex, pos, tint)
	view.draw_set_transform(Vector2.ZERO)
	return true


## Only symbols use image assets. Numbers and status labels remain live.
static func mark(view: Control, key: String, at: Vector2, side: float, tint: Color) -> bool:
	var tex := Art.sprite(key)
	if not tex:
		return false
	var span := tex.get_size() * (side / maxf(tex.get_width(), tex.get_height()))
	view.draw_texture_rect(tex, Rect2(at - span * .5, span), false, tint)
	return true
