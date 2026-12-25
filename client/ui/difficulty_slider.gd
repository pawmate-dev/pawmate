## A continuous native slider with a drawn face. The game still starts
## with one of three localized difficulties, selected by the nearest level.
extends HSlider

const THUMB := 50
const KEYBOARD_INCREMENT := .25
const LEVELS := ["difficultyEasy", "difficultyHard", "difficultyExtreme"]
var strings: AppLocalizations
static var hit_texture: Texture2D


func _init(locale: AppLocalizations, level: int):
	strings = locale
	min_value = 0
	max_value = 2
	step = 0.
	custom_minimum_size.y = THUMB
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value = level
	# The transparent native grabber keeps the pointer and keyboard travel
	# aligned with the painted face, including at the two ends of the track.
	if not hit_texture:
		hit_texture = ImageTexture.create_from_image(
			Image.create(THUMB, THUMB, false, Image.FORMAT_RGBA8)
		)
	var empty := StyleBoxEmpty.new()
	for part in ["slider", "grabber_area", "grabber_area_highlight"]:
		add_theme_stylebox_override(part, empty)
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		add_theme_icon_override(icon, hit_texture)
	add_theme_stylebox_override("focus", PawmateColors.focus_ring(16))
	value_changed.connect(describe)
	resized.connect(queue_redraw)
	describe(value)


## Keep spoken and visible difficulty labels in sync with the round choice.
func describe(level: float):
	accessibility_name = strings.t(LEVELS[roundi(level)])
	tooltip_text = accessibility_name
	queue_redraw()


## A zero range step keeps the pointer continuous. Give keyboard users
## a regular increment through the same range.
func _gui_input(event: InputEvent):
	if event.is_action_pressed("ui_left", true):
		value -= KEYBOARD_INCREMENT
	elif event.is_action_pressed("ui_right", true):
		value += KEYBOARD_INCREMENT
	else:
		return
	accept_event()


## Use one value for the solid fill and the face. The track never needs
## a gradient texture, and changing directions immediately reverses the morph.
func _draw():
	var left := Vector2(THUMB * .5, size.y * .5)
	var right := Vector2(size.x - left.x, left.y)
	var at := left.lerp(right, value * .5)
	var serious := minf(value, 1.)
	var devil := maxf(0., value - 1.)
	var tint := PawmateColors.MINT.lerp(PawmateColors.DIFFICULTY_ORANGE, serious).lerp(
		PawmateColors.DIFFICULTY_RED, devil
	)

	capsule(left, right, 10., PawmateColors.BORDER)
	capsule(left, right, 8., PawmateColors.WELL)
	capsule(left, at, 8., tint.darkened(.14))
	draw_face(at, tint, serious, devil)


## Stroke a rounded track segment with an even pigment from end to end.
func capsule(left: Vector2, right: Vector2, radius: float, tint: Color):
	if left != right:
		draw_line(left, right, tint, radius * 2., true)
	draw_circle(left, radius, tint, true, -1., true)
	draw_circle(right, radius, tint, true, -1., true)


## Keep the same facial features across the range. Eyes narrow and tilt,
## the smile settles and curls back into a smirk, and the horns grow out.
func draw_face(at: Vector2, tint: Color, serious: float, devil: float):
	var ink := PawmateColors.INK
	for side in [-1., 1.]:
		if devil > 0.:
			var base := at + Vector2(side * 11., -13.)
			var tip := base + Vector2(side * 8., -9.) * devil
			capsule(base, tip, 3.2 * devil, ink)
			capsule(base, tip, 1.9 * devil, tint.darkened(.19))

	draw_circle(at, 21., ink, true, -1., true)
	draw_circle(at, 20., PawmateColors.PORCELAIN, true, -1., true)
	draw_circle(at, 17.5, tint, true, -1., true)
	for side in [-1., 1.]:
		var eye := at + Vector2(side * 6.7, -3.)
		draw_set_transform(
			eye, -side * (.16 * serious + .3 * devil), Vector2(1., 1. - .3 * serious)
		)
		draw_circle(Vector2.ZERO, 3.65, ink, true, -1., true)
		draw_circle(Vector2(-.9, -1.), 1.2, PawmateColors.PORCELAIN, true, -1., true)
		draw_set_transform(Vector2.ZERO)
		if serious < 1.:
			var blush := Color(PawmateColors.TERRACOTTA, .55 * (1. - serious))
			draw_circle(at + Vector2(side * 10., 3.4), 2., blush, true, -1., true)
		if serious > 0.:
			var brow := eye - Vector2(0., 4.9)
			draw_line(
				brow + Vector2(side * 2.7, -devil) * serious,
				brow + Vector2(-side * 2.7, 1.4 + devil) * serious,
				ink,
				1.8 * serious,
				true
			)

	var mouth := PackedVector2Array()
	var curve := lerpf(4.4 * (1. - serious), 2.8, devil)
	for i in 13:
		var t := i / 12.
		var tilt := (t - .5) * -4.4 * devil
		mouth.append(at + Vector2(lerpf(-5.8, 5.8, t), 5.5 + sin(t * PI) * curve + tilt))
	draw_polyline(mouth, ink, 2.4, true)
	for end in [mouth[0], mouth[-1]]:
		draw_circle(end, 1.2, ink, true, -1., true)
