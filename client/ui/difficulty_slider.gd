## Three discrete levels, with a broad matte gradient and a clay thumb.
## Accessible text announces the selected level without taking screen space.
extends HSlider
var strings: AppLocalizations


func _init(locale: AppLocalizations, level: int):
	strings = locale
	min_value = 0
	max_value = 2
	step = 1
	tick_count = 3
	ticks_on_borders = true
	custom_minimum_size.y = 55
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value = level
	var ramp := Image.create(256, 26, false, Image.FORMAT_RGBA8)
	for y in 26:
		for x in 256:
			var t := x / 255.
			var color := (
				PawmateColors.MINT.lerp(PawmateColors.SUN, t * 2.)
				if t < .5
				else PawmateColors.SUN.lerp(PawmateColors.ROSE, (t - .5) * 2.)
			)
			var edge := Vector2(x - clampf(x, 13, 242), y - 12.5)
			color.a = 1. - smoothstep(11.7, 13., edge.length())
			ramp.set_pixel(x, y, color.darkened(.12 * smoothstep(19., 25., y)))
	var track := StyleBoxTexture.new()
	track.texture = ImageTexture.create_from_image(ramp)
	track.set_texture_margin(SIDE_LEFT, 13)
	track.set_texture_margin(SIDE_RIGHT, 13)
	track.content_margin_top = 13
	track.content_margin_bottom = 13
	add_theme_stylebox_override("slider", track)
	add_theme_stylebox_override("grabber_area", StyleBoxEmpty.new())
	add_theme_stylebox_override("grabber_area_highlight", StyleBoxEmpty.new())
	var knob := Image.create(42, 42, false, Image.FORMAT_RGBA8)
	for y in 42:
		for x in 42:
			var radius := Vector2(x - 20.5, y - 20.5).length()
			var pigment := PawmateColors.CARD.lerp(
				PawmateColors.SOFT_BROWN, .23 * smoothstep(14., 19.5, radius)
			)
			pigment.a = 1. - smoothstep(19., 20.5, radius)
			knob.set_pixel(x, y, pigment)
	var texture := ImageTexture.create_from_image(knob)
	add_theme_icon_override("grabber", texture)
	add_theme_icon_override("grabber_highlight", texture)
	add_theme_icon_override("grabber_disabled", texture)
	add_theme_icon_override(
		"tick", ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	)
	add_theme_stylebox_override("focus", PawmateColors.focus_ring(22))
	value_changed.connect(describe)
	describe(value)


func describe(level: float):
	var label := strings.t(["difficultyEasy", "difficultyHard", "difficultyExtreme"][int(level)])
	accessibility_name = label
	tooltip_text = label
