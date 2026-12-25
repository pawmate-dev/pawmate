## A continuous native slider with a drawn face. The game still starts
## with one of three localized difficulties, selected by the nearest level.
extends HSlider

const THUMB := 44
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


## Color, mouth shape, brows and horns all follow the same fractional value.
func _draw():
	var half := THUMB * .5
	var left := Vector2(half, size.y * .5)
	var right := Vector2(size.x - half, left.y)
	var track := PawmateColors.SOFT_BROWN.lerp(PawmateColors.BORDER, .4)
	draw_line(left, right, track, 4., true)
	draw_circle(left, 2., track, true, -1., true)
	draw_circle(right, 2., track, true, -1., true)

	var at := left.lerp(right, value * .5)
	var serious := minf(value, 1.)
	var devil := maxf(0., value - 1.)
	var tint := PawmateColors.MINT.lerp(PawmateColors.DIFFICULTY_ORANGE, serious).lerp(
		PawmateColors.DIFFICULTY_RED, devil
	)
	var ink := PawmateColors.PUZZLE_INK
	for side in [-1., 1.]:
		if devil > 0.:
			var horn := at + Vector2(side * 10., -10.)
			draw_colored_polygon(
				PackedVector2Array(
					[
						horn + Vector2(-side * 4., 1.) * devil,
						horn + Vector2(side * 7., -11.) * devil,
						horn + Vector2(side * 5., 4.) * devil,
					]
				),
				tint
			)
	draw_circle(at, 16., tint, true, -1., true)
	draw_arc(at, 15.5, 0., TAU, 48, Color(ink, .28), 1., true)
	for side in [-1., 1.]:
		var eye := at + Vector2(side * 5.8, -2.)
		draw_circle(eye, 1.7, ink, true, -1., true)
		if serious > 0.:
			var brow := eye - Vector2(0., 4.5)
			draw_line(
				brow + Vector2(side * 2.7, -devil) * serious,
				brow + Vector2(-side * 2.7, 1.5 + devil) * serious,
				ink,
				1.6 * serious,
				true
			)
	var mouth := PackedVector2Array()
	for i in 13:
		var t := i / 12.
		var curve := lerpf(3.8 * (1. - serious), 2.6, devil)
		var tilt := (t - .5) * -3.4 * devil
		mouth.append(at + Vector2(lerpf(-5.6, 5.6, t), 5. + sin(t * PI) * curve + tilt))
	draw_polyline(mouth, ink, 1.8, true)
