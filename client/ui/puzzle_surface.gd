## Board geometry, animation clocks and drawing primitives. Hit testing and
## rendering share the same centred, zoomable coordinate system.
extends Control
signal moved(a: int, b: int)

const Art = preload("res://ui/puzzle_sprites.gd")
const Palette = preload("res://ui/design/theme/colors.gd")
const DIRECTIONS = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const ARROW_GLYPHS = ["↑", "→", "↓", "←"]
const SNAP_PATH := Color("#c4aad3")
const SNAP_PATH_END := Color("#b7a8e8")
const PREVIEW_HEIGHT := 224.
const PREVIEW_INSET := 10.
## Blocked arrow timeline: advance to impact, hold, then return to the cell.
const BLOCKED_DURATION := .44
const BLOCKED_HIT := .36
const BLOCKED_HOLD := .44
var puzzle
var game: String
var reduced: bool
var example: bool
var locale: AppLocalizations
var start := -1
var end := -1
var pressed := false
var selected := -1
var selected_color := 0
var drag_cell := -1
var drag_point := Vector2.ZERO
var previous := PackedInt32Array()
var rotations := {}
var bond_growth := {}
var bond_previous := {}
var bond_growth_from := {}
var pending_bond_key := Vector2i(-1, -1)
var pending_bond_from := 0.
var water_arrival := {}
var old_bonds := {}
var changed_at := {}
var cleared_dirs := {}
var arrow_cleared_at := {}
var blocked_at := {}
var buttons: Array[Button] = []
var palette_buttons: Array[Button] = []
var timer := 0.
var preview_rect := Rect2()
var preview_visible := false
var styles := {}
var marks := {}
var last_mark := -1
var marked_at := -1.
var arrow_zoom := 1.
var pan := Vector2.ZERO
var fingers := {}
var pointer_origin := Vector2.ZERO
var dragging := false


func palette_height() -> float:
	return 64. if game == "mosaic" else 0.


func board_height() -> float:
	return maxf(0., size.y - palette_height())


func tile() -> float:
	var columns := maxi(1, int(puzzle.width))
	var rows := maxi(1, int(puzzle.height))
	# The painted frame extends eight pixels beyond the board cells.
	var inset := PREVIEW_INSET * 2. if example else 0.
	return maxf(0., minf((size.x - inset) / columns, (board_height() - inset) / rows)) * arrow_zoom


func center(i: int) -> Vector2:
	var step := tile()
	var span := Vector2(puzzle.width, puzzle.height) * step
	var area := Vector2(size.x, board_height())
	return (
		pan
		+ (area - span) * .5
		+ Vector2(i % puzzle.width + .5, floori(float(i) / puzzle.width) + .5) * step
	)


func cell_rect(i: int) -> Rect2:
	return Rect2(center(i) - Vector2.ONE * tile() * .5, Vector2.ONE * tile())


func board_rect() -> Rect2:
	var span := Vector2(puzzle.width, puzzle.height) * tile()
	return Rect2(pan + (Vector2(size.x, board_height()) - span) * .5, span)


func cell_at(point: Vector2) -> int:
	var cell := (point - center(0) + Vector2.ONE * tile() * .5) / maxf(1., tile())
	var x := floori(cell.x)
	var y := floori(cell.y)
	if x < 0 or y < 0 or x >= puzzle.width or y >= puzzle.height:
		return -1
	return y * int(puzzle.width) + x


func swatch_rect(index: int) -> Rect2:
	var count: int = maxi(1, int(puzzle.palette_size))
	var gap := clampf((size.x - 44. * count) / maxi(1, count - 1), 2., 10.)
	var available := maxf(size.x, 240.)
	var side := minf(44., (available - (count - 1) * gap) / count)
	side = maxf(30., side)
	var total := count * side + (count - 1) * gap
	var left := (size.x - total) * .5
	var top := size.y - palette_height() + (palette_height() - side) * .5
	return Rect2(left + index * (side + gap), top, side, side)


func reflow():
	var minimum: float = (
		PREVIEW_HEIGHT
		if example
		else clampf(size.x * puzzle.height / float(puzzle.width), 280., 418.)
	)
	if game == "mosaic":
		custom_minimum_size.y = minimum + palette_height()
	else:
		custom_minimum_size.y = minimum
	for button in buttons:
		var i: int = button.get_meta("cell")
		button.position = center(i) - Vector2.ONE * tile() * .5
		button.size = Vector2.ONE * tile()
	for index in palette_buttons.size():
		var rect := swatch_rect(index)
		palette_buttons[index].position = rect.position
		palette_buttons[index].size = rect.size
	queue_redraw()


func latest_change() -> float:
	var latest := -1.
	for stamp in changed_at.values():
		latest = maxf(latest, stamp)
	return latest


## Normalized travel for a blocked arrow: ease into the blocker, hold at
## impact, then ease back to zero so the arrow returns to its original cell.
## Reduced motion keeps the arrow in place and only shows the red feedback.
func blocked_travel(stamp: float) -> float:
	if reduced:
		return 0.
	var t := clampf((timer - stamp) / BLOCKED_DURATION, 0., 1.)
	if t < BLOCKED_HIT:
		var u := t / BLOCKED_HIT
		return 1. - (1. - u) * (1. - u)
	if t < BLOCKED_HOLD:
		return 1.
	return 1. - smoothstep(0., 1., (t - BLOCKED_HOLD) / (1. - BLOCKED_HOLD))


func bond_animating() -> bool:
	for stamp in bond_growth.values():
		if timer < stamp + .24:
			return true
	return false


func arrow_animating() -> bool:
	for stamp in arrow_cleared_at.values():
		if timer < stamp + .34:
			return true
	for stamp in blocked_at.values():
		if timer < stamp + BLOCKED_DURATION:
			return true
	return false


func fraction(stamp: float, duration := .24) -> float:
	return 1. if reduced else smoothstep(0., duration, timer - stamp)


func style(
	fill: Color, radius: float, border := 0, border_color := Palette.PUZZLE_INK
) -> StyleBoxFlat:
	var key := "%s|%d|%d|%s" % [fill.to_html(), roundi(radius), border, border_color.to_html()]
	if styles.has(key):
		return styles[key]
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(roundi(radius))
	box.corner_detail = 8
	box.anti_aliasing = true
	if border > 0:
		box.set_border_width_all(border)
		box.border_color = border_color
	box.set_content_margin_all(0)
	styles[key] = box
	return box


func number(at: Vector2, text: String, color: Color, pixels: int):
	var font := preload("res://games/catalog.gd").face(
		"Roboto-Bold" if game == "atoms" else "Roboto-Regular", get_theme_default_font()
	)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	draw_string(
		font,
		at + Vector2(-width * .5, pixels * .34),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		pixels,
		color
	)


func draw_board_bg():
	var rect := board_rect().grow(8)
	var radius := minf(22., rect.size.x * .14)
	draw_style_box(style(Palette.PUZZLE_PAPER, radius, 1, Color(Palette.PUZZLE_INK, .22)), rect)


func draw_grid(color: Color, width := 1.):
	var rect := board_rect()
	var step := tile()
	for index in range(1, int(puzzle.width)):
		var x: float = rect.position.x + index * step
		draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), color, width, true)
	for index in range(1, int(puzzle.height)):
		var y: float = rect.position.y + index * step
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), color, width, true)


func draw_boundaries(value_of: Callable, color: Color, width := 2.):
	var step := tile()
	for i in puzzle.cell_count:
		var rect := cell_rect(i)
		var value: int = value_of.call(i)
		var x: int = i % int(puzzle.width)
		var y: int = floori(float(i) / float(puzzle.width))
		if x == puzzle.width - 1 or value_of.call(i + 1) != value:
			draw_line(
				Vector2(rect.end.x, rect.position.y),
				Vector2(rect.end.x, rect.end.y),
				color,
				width,
				true
			)
		if y == puzzle.height - 1 or value_of.call(i + puzzle.width) != value:
			draw_line(
				Vector2(rect.position.x, rect.end.y),
				Vector2(rect.end.x, rect.end.y),
				color,
				width,
				true
			)
		if y == 0:
			draw_line(
				Vector2(rect.position.x, rect.position.y),
				Vector2(rect.end.x, rect.position.y),
				color,
				width,
				true
			)
		if x == 0:
			draw_line(
				Vector2(rect.position.x, rect.position.y),
				Vector2(rect.position.x, rect.end.y),
				color,
				width,
				true
			)
