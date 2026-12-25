## Victory celebration: blur the paused game, float an English "Win" title and
## burst paper confetti with streamers. Reduced motion keeps the title and a
## frozen confetti arrangement, then dismisses without any tween.
extends Control
signal finished

const Catalog = preload("res://games/catalog.gd")
const Palette = preload("res://ui/design/theme/colors.gd")
const CONFETTI_COLORS := [
	Palette.PATCHES[0],
	Palette.PATCHES[1],
	Palette.PATCHES[2],
	Palette.PATCHES[3],
	Palette.PATCHES[4],
	Palette.PATCHES[6],
	Palette.PATCHES[8],
	Palette.PUZZLE_GOLD,
	Palette.PUZZLE_PURPLE,
]
var still := false
var seed_value := 0
var blur := ColorRect.new()
var particles: Confetti
var title := Label.new()
var motion: Tween
var done := false


## Lightweight deterministic paper simulation drawn behind the title.
class Confetti:
	extends Control
	var pieces: Array[Dictionary] = []
	var still := false
	var clock := 0.
	var colors: Array = []
	var bounds := Vector2.ZERO

	func _init(still_mode := false):
		still = still_mode
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func reset(area: Vector2, rng_seed: int, palette: Array):
		bounds = area
		colors = palette
		pieces.clear()
		clock = 0.
		if area.x < 1. or area.y < 1.:
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = rng_seed
		# Two corner cannons shoot paper into the card; a light rain fills gaps.
		for i in 92:
			var left := i % 2 == 0
			var streamer := i % 8 == 0
			var origin := Vector2((.04 if left else .96) * area.x, .94 * area.y)
			var direction := Vector2(.58 if left else -.58, -.84).normalized().rotated(
				rng.randf_range(-.34, .34)
			)
			var speed := rng.randf_range(.62, 1.22) * area.y
			var shape := 2 if streamer else (1 if i % 5 == 0 else 0)
			(
				pieces
				. append(
					{
						"pos":
						origin + Vector2(rng.randf_range(-10., 10.), rng.randf_range(-8., 8.)),
						"vel": direction * speed,
						"rot": rng.randf_range(-PI, PI),
						"spin": rng.randf_range(-7., 7.),
						"color": colors[rng.randi_range(0, colors.size() - 1)],
						"size":
						(
							Vector2(rng.randf_range(2.8, 4.2), rng.randf_range(24., 46.))
							if streamer
							else Vector2(rng.randf_range(4.5, 9.), rng.randf_range(7., 13.))
						),
						"shape": shape,
						"phase": rng.randf_range(0., TAU),
						"age": 0.,
						"delay": rng.randf_range(0., .08),
						"life": rng.randf_range(1.35, 1.9),
						"gravity": 520. if streamer else 980.,
						"drag": 2.3 if streamer else 1.15,
					}
				)
			)
		for i in 28:
			(
				pieces
				. append(
					{
						"pos":
						Vector2(
							rng.randf_range(0., area.x),
							rng.randf_range(-area.y * .08, area.y * .28)
						),
						"vel": Vector2(rng.randf_range(-45., 45.), rng.randf_range(35., 115.)),
						"rot": rng.randf_range(-PI, PI),
						"spin": rng.randf_range(-5., 5.),
						"color": colors[rng.randi_range(0, colors.size() - 1)],
						"size":
						(
							Vector2(rng.randf_range(2.8, 3.8), rng.randf_range(22., 38.))
							if i % 7 == 0
							else Vector2(rng.randf_range(4., 8.), rng.randf_range(6., 11.))
						),
						"shape": 2 if i % 7 == 0 else (1 if i % 4 == 0 else 0),
						"phase": rng.randf_range(0., TAU),
						"age": 0.,
						"delay": rng.randf_range(0., .22),
						"life": rng.randf_range(1.3, 1.75),
						"gravity": 150.,
						"drag": .7,
					}
				)
			)
		if still:
			for piece in pieces:
				_advance(piece, .62)
		queue_redraw()

	func _process(delta: float):
		if still or pieces.is_empty():
			return
		clock += delta
		for piece in pieces:
			_advance(piece, delta)
		queue_redraw()

	func _advance(piece: Dictionary, delta: float):
		var delay: float = piece.delay
		if delay > 0.:
			piece.delay = maxf(0., delay - delta)
			return
		var age: float = piece.age + delta
		piece.age = age
		if age >= piece.life:
			return
		var velocity: Vector2 = piece.vel
		velocity.y += float(piece.gravity) * delta
		velocity.x += sin(clock * 3.2 + float(piece.phase)) * 26. * delta
		velocity *= exp(-float(piece.drag) * delta)
		piece.vel = velocity
		piece.pos += velocity * delta
		piece.rot += float(piece.spin) * delta

	func _draw():
		for piece in pieces:
			if piece.delay > 0. or piece.age >= piece.life:
				continue
			var alpha := 1. if still else clampf((piece.life - piece.age) / .32, 0., 1.)
			if alpha <= 0.:
				continue
			var color: Color = piece.color
			color.a = alpha
			var at: Vector2 = piece.pos
			var size: Vector2 = piece.size
			match int(piece.shape):
				2:
					var points := PackedVector2Array()
					for step in 6:
						var u := step / 5.
						var along := (u - .5) * size.y
						var wave := sin(piece.phase + u * TAU + piece.age * 5.) * size.y * .16
						points.append(at + Vector2(wave, along).rotated(piece.rot * .45))
					draw_polyline(points, color, size.x, true)
				1:
					draw_set_transform(at, piece.rot, Vector2.ONE)
					draw_circle(Vector2.ZERO, size.x * .62, color, true, -1., true)
					draw_set_transform(Vector2.ZERO, 0., Vector2.ONE)
				_:
					draw_set_transform(at, piece.rot, Vector2.ONE)
					var flutter := absf(cos(piece.phase + piece.age * 6.)) * .72 + .28
					draw_rect(
						Rect2(-size * Vector2(flutter, 1.) * .5, size * Vector2(flutter, 1.)),
						color,
						true
					)
					draw_set_transform(Vector2.ZERO, 0., Vector2.ONE)


func _init(still_mode := false, rng_seed := 0):
	name = "WinOverlay"
	still = still_mode
	seed_value = rng_seed
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	accessibility_name = "Win"
	z_index = 10
	clip_contents = true
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	blur.name = "WinBlur"
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://ui/design/effects/backdrop.gdshader")
	material.set_shader_parameter("amount", 1.0)
	material.set_shader_parameter("shade", Color(Palette.INK, .16))
	blur.material = material
	add_child(blur)
	particles = Confetti.new(still)
	particles.name = "WinConfetti"
	add_child(particles)
	title.name = "WinTitle"
	title.text = "Win"
	title.accessibility_name = "Win"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override(
		"font", Catalog.face("Newsreader_24pt-Medium", PawmateTheme.font(700))
	)
	title.add_theme_color_override("font_color", Palette.INK)
	title.add_theme_color_override("font_outline_color", Palette.PAPER)
	title.add_theme_constant_override("outline_size", 14)
	add_child(title)
	resized.connect(_layout)


func _layout():
	if not is_instance_valid(particles):
		return
	blur.position = Vector2.ZERO
	blur.size = size
	particles.position = Vector2.ZERO
	particles.size = size
	var pixels := clampi(roundi(size.x * .30), 58, 108)
	title.add_theme_font_size_override("font_size", pixels)
	title.size = Vector2(size.x, pixels * 1.45)
	title.position = Vector2(0., (size.y - title.size.y) * .5)
	title.pivot_offset = title.size * .5
	# Containers settle the overlay size after _ready; seed pieces then.
	if size.x >= 1. and size.y >= 1. and particles.bounds != size:
		particles.reset(size, seed_value, CONFETTI_COLORS)


func _ready():
	_layout()
	if still:
		modulate.a = 1.
		title.modulate.a = 1.
		title.scale = Vector2.ONE
		var timer := Timer.new()
		timer.wait_time = 1.15
		timer.one_shot = true
		timer.timeout.connect(dismiss)
		add_child(timer)
		timer.start()
		return
	modulate.a = 0.
	title.modulate.a = 0.
	title.scale = Vector2(.56, .56)
	motion = create_tween()
	motion.tween_property(self, "modulate:a", 1., .16)
	motion.parallel().tween_property(title, "modulate:a", 1., .30)
	(
		motion
		. parallel()
		. tween_property(title, "scale", Vector2.ONE, .58)
		. from(Vector2(.56, .56))
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	motion.tween_interval(1.08)
	motion.tween_property(self, "modulate:a", 0., .26)
	motion.tween_callback(dismiss)
	grab_focus.call_deferred()


## End the celebration early, for example when the page is closed or replaced.
func dismiss():
	if done:
		return
	done = true
	if motion:
		motion.kill()
		motion = null
	finished.emit()
	queue_free()
