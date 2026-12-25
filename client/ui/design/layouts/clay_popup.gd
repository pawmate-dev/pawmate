## A soft-focus backdrop and a camera-independent native control surface.
## The GPU bends composited controls together during entry and exit. Game
## pages instead freeze one pre-blurred island frame and stop 3D rendering.
class_name ClayPopup
extends Control

var surface := ColorRect.new()
var backdrop := ColorRect.new()
var frozen: TextureRect
var warp := ShaderMaterial.new()
var blur := ShaderMaterial.new()
var motion: Tween
var fraction := 1.0
var origin: Vector2
var still: bool
var margin: MarginContainer
var kind: String
var inset := 0
var closing := false
var opaque := false
var suspended_world := false
var suspended_viewport: Viewport
var captured_frame: Texture2D


## Remember a normalized trigger position through resizes and keyboard changes.
func _init(point: Vector2, reduced: bool, game_page := false):
	origin = point
	still = reduced or DisplayServer.get_name() == "headless"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	opaque = game_page
	if opaque:
		# One static blurred photo of the island replaces every live copy.
		frozen = TextureRect.new()
		frozen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frozen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frozen.stretch_mode = TextureRect.STRETCH_SCALE
		frozen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(frozen)
		frozen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backdrop.color = PawmateColors.GAME_SCRIM
		add_child(backdrop)
		add_child(surface)
	else:
		build_glass()
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.color = Color.TRANSPARENT
	# CanvasGroup has no Control anchors. Supply its root rectangle explicitly.
	resized.connect(_resize_surface)
	_resize_surface()
	if not still:
		set_fraction(0.0)
		animate.call_deferred(1.0)
	else:
		set_fraction(1.0)


## Other modals retain their translucent island backdrop and opening warp.
func build_glass():
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	blur.shader = preload("res://ui/design/effects/backdrop.gdshader")
	blur.set_shader_parameter("shade", Color(PawmateColors.INK, .17))
	backdrop.material = blur
	add_child(backdrop)
	var composite := CanvasGroup.new()
	add_child(composite)
	warp.shader = preload("res://ui/design/effects/unfold.gdshader")
	warp.set_shader_parameter("origin", origin)
	composite.material = warp
	composite.add_child(surface)


## Freeze the last island frame before the viewport stops drawing 3D.
func _ready():
	if not opaque:
		return
	if not captured_frame:
		_build_frozen_backdrop()
	if is_visible_in_tree():
		_suspend_world()


## Blur once on a tiny CPU copy. Textures stretch back to full screen with
## linear filtering, so play frames have no BackBufferCopy or blur shader.
func _build_frozen_backdrop():
	var image: Image
	if DisplayServer.get_name() != "headless":
		image = get_viewport().get_texture().get_image()
	else:
		image = null
	if image == null or image.is_empty():
		image = Image.create(4, 4, false, Image.FORMAT_RGB8)
		image.fill(PawmateColors.PAPER)
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGB8)
	var longest := maxf(1., maxf(image.get_width(), image.get_height()))
	var scale := minf(1., 128. / longest)
	var width := maxi(2, roundi(image.get_width() * scale))
	var height := maxi(2, roundi(image.get_height() * scale))
	image.resize(width, height, Image.INTERPOLATE_BILINEAR)
	var data := image.get_data()
	for _pass in 2:
		data = _box_pass(data, width, height, true)
		data = _box_pass(data, width, height, false)
	captured_frame = ImageTexture.create_from_image(
		Image.create_from_data(width, height, false, Image.FORMAT_RGB8, data)
	)
	frozen.texture = captured_frame


## Cheap three-pixel box pass over the low-resolution capture.
func _box_pass(data: PackedByteArray, width: int, height: int, horizontal: bool) -> PackedByteArray:
	var result := data.duplicate()
	var outer := height if horizontal else width
	var inner := width if horizontal else height
	for line in outer:
		for index in inner:
			var red := 0
			var green := 0
			var blue := 0
			for offset in range(-1, 2):
				var sample := clampi(index + offset, 0, inner - 1)
				var pixel := (
					((line * width + sample) if horizontal else (sample * width + line)) * 3
				)
				red += data[pixel]
				green += data[pixel + 1]
				blue += data[pixel + 2]
			var target := ((line * width + index) if horizontal else (index * width + line)) * 3
			result[target] = red / 3
			result[target + 1] = green / 3
			result[target + 2] = blue / 3
	return result


func _suspend_world():
	if not opaque or suspended_world or not is_inside_tree():
		return
	var viewport := get_viewport()
	if viewport and not viewport.disable_3d:
		viewport.disable_3d = true
		suspended_viewport = viewport
		suspended_world = true


func _release_world():
	if not suspended_world:
		return
	if is_instance_valid(suspended_viewport):
		suspended_viewport.disable_3d = false
	suspended_viewport = null
	suspended_world = false


## Suspend only the viewport this opaque popup covers. Hidden retiring
## popups must release it immediately, including rapid close and reopen.
func _notification(what: int):
	if not opaque or not is_node_ready():
		return
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_visible_in_tree():
			_suspend_world()
		else:
			_release_world()
	elif what == NOTIFICATION_EXIT_TREE:
		_release_world()


func _resize_surface():
	surface.size = size
	if opaque:
		surface.pivot_offset = size * origin


## Reserve space around the panel on phones and limit line length on tablets.
func fit_card(card: Control, page: String, keyboard: int):
	kind = page
	if opaque:
		card.set_meta("game_popup", self)
	margin = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	margin.add_child(card)
	resized.connect(layout)
	update_keyboard(keyboard)


func update_keyboard(keyboard: int):
	inset = keyboard
	layout()


## A game fits its grid. Reading pages and chat get more vertical space.
func layout():
	var available := maxf(0, size.y - inset)
	var width := minf(size.x * .88, 520)
	var desired: float = (
		{"guest_details": 362, "mailbox": 636, "chat": 660, "settings": 630, "games": 710}
		. get(kind, 608)
	)
	var side := maxi(12, roundi((size.x - width) * .5))
	var vertical := (
		8
		if inset > 0
		else maxi(
			16,
			roundi((available - minf(desired, available * (.93 if kind == "games" else .78))) * .5)
		)
	)
	margin.add_theme_constant_override("margin_left", side)
	margin.add_theme_constant_override("margin_right", side)
	margin.add_theme_constant_override("margin_top", vertical)
	margin.add_theme_constant_override("margin_bottom", vertical + inset)


## Transform only the foreground. Keeping the pivot at the actual press
## leaves that point stationary during both entry and interrupted dismissal.
## The small nonzero scale keeps Godot input transforms invertible.
static func reveal_panel(panel: Control, progress: float):
	var travel := 1. - pow(1. - progress, 3.)
	panel.scale = Vector2.ONE * lerpf(.015, 1., travel)
	panel.modulate.a = smoothstep(0., .38, progress)


## Input hits native, unwarped controls only once the opening is complete.
func set_fraction(value: float):
	fraction = value
	if opaque:
		reveal_panel(surface, value)
		backdrop.modulate.a = smoothstep(0., .8, value)
	else:
		warp.set_shader_parameter("progress", value)
		blur.set_shader_parameter("amount", value)
	# CanvasGroup breaks Control inheritance. Disable the surface separately
	# and keep the backdrop blocking world input only while opening.
	var enabled := value >= 1.0 and not closing
	surface.mouse_behavior_recursive = (
		MOUSE_BEHAVIOR_ENABLED if enabled else MOUSE_BEHAVIOR_DISABLED
	)
	surface.focus_behavior_recursive = (
		FOCUS_BEHAVIOR_ENABLED if enabled else FOCUS_BEHAVIOR_DISABLED
	)


## Back during entry reverses the current shape without restarting the tween.
func animate(goal: float):
	if not is_inside_tree() or (goal > 0 and (closing or fraction >= 1.0)):
		return
	if motion:
		motion.kill()
	motion = create_tween()
	motion.tween_method(
		set_fraction, fraction, goal, (.29 if goal > 0 else .23) * absf(goal - fraction)
	)
	if goal == 0:
		motion.tween_callback(queue_free)


## Returning from a child should not replay the parent opening.
func settle():
	if motion:
		motion.kill()
	set_fraction(1.0)


## Keep the shape alive until the final frame, including an interrupted opening.
func dismiss():
	closing = true
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	set_fraction(fraction)
	if still or fraction <= 0:
		queue_free()
		hide()
	else:
		animate(0.0)
