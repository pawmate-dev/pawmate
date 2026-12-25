## The slider owns the three real values. Only the captions scroll between
## positions, so an immediate tap on Play always uses the visible stop.
extends HSlider

const LEVELS := ["difficultyEasy", "difficultyMedium", "difficultyHard"]
## Measurements from the 720 px recording, centred at x=360. The thumb
## travels 366 px and overhangs the white rail at both ends.
const WIDTH := 494.
const HEIGHT := 526.
const DIAMETER := 128.
const C = preload("res://ui/design/theme/colors.gd")
var labels: Array[Label] = []
var reduced: bool
var scroll: Tween
var offset := 0.
var unit := 1.
var font: FontVariation


func _init(locale: AppLocalizations, level: int, still := false):
	reduced = still
	min_value = 0
	max_value = 2
	step = 1
	scrollable = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value = level
	offset = value
	var empty := StyleBoxEmpty.new()
	for part in ["slider", "grabber_area", "grabber_area_highlight"]:
		add_theme_stylebox_override(part, empty)
	add_theme_stylebox_override("focus", C.focus_ring(16))
	font = FontVariation.new()
	font.base_font = preload("res://assets/fonts/Roboto-Bold.ttf")
	font.variation_embolden = .79
	font.fallbacks = [PawmateTheme.font(700)]
	for index in LEVELS.size():
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.text = locale.t(LEVELS[index]).to_upper()
		label.add_theme_font_override("font", font)
		label.add_theme_color_override("font_color", C.DIFFICULTY[index])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(label)
		labels.append(label)
	value_changed.connect(describe)
	resized.connect(fit)
	describe(value)


## A parent may have assigned its size before the control entered the tree.
func _ready():
	fit()


## The native grabber is transparent but sized to the drawn white ring.
## This keeps Godot pointer hit testing and the end stops aligned on resize.
func fit():
	if size.x < 1.:
		return
	unit = size.x / WIDTH
	font.spacing_glyph = roundi(5. * unit)
	custom_minimum_size.y = ceilf(HEIGHT * unit)
	var diameter := maxi(1, roundi(DIAMETER * unit))
	if get_theme_icon("grabber").get_width() != diameter or not has_theme_icon_override("grabber"):
		var hit := ImageTexture.create_from_image(
			Image.create(diameter, 1, false, Image.FORMAT_RGBA8)
		)
		for part in ["grabber", "grabber_highlight", "grabber_disabled"]:
			add_theme_icon_override(part, hit)
	for label in labels:
		label.add_theme_font_size_override("font_size", maxi(16, roundi(80 * unit)))
		label.size = Vector2(size.x, 108 * unit)
		label.pivot_offset = label.size * .5
	position_labels(offset)
	queue_redraw()


## Let vertical gestures on the expression and text scroll the outer page.
func _has_point(point: Vector2) -> bool:
	return (
		Rect2(Vector2.ZERO, size).has_point(point)
		and point.y >= size.y - maxf(44., DIAMETER * unit)
	)


## Capture the displayed offset on reversal. The thumb and expression
## change atomically, without generating in-between value_changed events.
func describe(level: float):
	accessibility_name = labels[int(level)].text
	tooltip_text = accessibility_name
	queue_redraw()
	if scroll:
		scroll.kill()
	if reduced or not is_visible_in_tree():
		position_labels(level)
		return
	scroll = create_tween()
	scroll.tween_method(position_labels, offset, level, .16).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_OUT
	)


## The recording rolls each word vertically and compresses its far edge.
func position_labels(current: float):
	offset = current
	for index in labels.size():
		var label := labels[index]
		var distance := index - current
		label.visible = absf(distance) < 1.
		if label.visible:
			label.position = (
				Vector2(size.x * .5, (320. + 135. * distance) * unit) - label.pivot_offset
			)
			label.scale = Vector2(1., 1. - .65 * absf(distance))
			label.modulate.a = 1. - absf(distance)


## White rim, charcoal well, flat coloured fill and concentric thumb.
func _draw():
	var index := int(value)
	var pigment: Color = C.DIFFICULTY[index]
	draw_set_transform(Vector2(size.x * .5, 460. * unit), 0., Vector2.ONE * unit)
	var x := (index - 1) * 183.
	capsule(-158., 158., 51., C.DIAL_WHITE)
	capsule(-155., 155., 34., C.DIAL_TRACK)
	if index > 0:
		capsule(-155., minf(x, 155.), 34., pigment)
	draw_circle(Vector2(x, 0), 64., C.DIAL_WHITE, true, -1., true)
	draw_circle(Vector2(x, 0), 33.5, C.DIFFICULTY_CORE[index], true, -1., true)
	draw_set_transform(Vector2(size.x * .5, 117. * unit), 0., Vector2.ONE * unit)
	draw_face(index, pigment)


func capsule(left: float, right: float, radius: float, tint: Color):
	draw_line(Vector2(left, 0), Vector2(right, 0), tint, radius * 2., true)
	for x in [left, right]:
		draw_circle(Vector2(x, 0), radius, tint, true, -1., true)


## Concentric rings and the hard face's two rounded ears share an outline.
func draw_face(index: int, pigment: Color):
	for layer in 2:
		var ink := C.DIAL_WHITE if layer == 0 else C.DIAL_INK
		draw_circle(Vector2.ZERO, 112. if layer == 0 else 89.5, ink, true, -1., true)
		if index == 2:
			for side in [-1., 1.]:
				var ear := Vector2(95. * side, -70.)
				var radius := 47. if layer == 0 else 24.
				draw_line(ear, Vector2(65. * side, -32.), ink, radius * 2., true)
				draw_circle(ear, radius, ink, true, -1., true)
	draw_circle(Vector2.ZERO, 67., pigment, true, -1., true)
	for side in [-1., 1.]:
		draw_eye(side, index, pigment)
	var mouth := PackedVector2Array()
	for i in 21:
		var angle := deg_to_rad([-39., -24., -6.][index] + i * 2.55)
		mouth.append(Vector2(sin(angle), cos(angle)) * 49.)
	draw_polyline(mouth, C.DIAL_INK, 16., true)


## Clip the two circular eyes with a cheek or an angled lid. The glint
## sits under the lid, so the hardest stop has only a sliver of white.
func draw_eye(side: float, index: int, pigment: Color):
	var eye := Vector2(32.5 * side, 0.)
	draw_circle(eye, 24.5, C.DIAL_INK, true, -1., true)
	draw_circle(
		eye + Vector2(7. if index == 0 else 0., -10. if index == 0 else -8.),
		6.7,
		C.DIAL_WHITE,
		true,
		-1.,
		true
	)
	if index == 0:
		var cheek := PackedVector2Array()
		for x in range(-18, 19):
			cheek.append(eye + Vector2(x, 14. + .024 * x * x))
		cheek.append(eye + Vector2(18., 27.))
		cheek.append(eye + Vector2(-18., 27.))
		draw_colored_polygon(cheek, pigment)
	else:
		var outer := -16. if index == 1 else -19.
		var inner := -6. if index == 1 else 4.
		draw_colored_polygon(
			PackedVector2Array(
				[
					Vector2(6. * side, inner),
					Vector2(57. * side, outer),
					Vector2(49. * side, -28.),
					Vector2(6. * side, -28.)
				]
			),
			pigment
		)
