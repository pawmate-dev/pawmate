## A soft-focus backdrop and a camera-independent native control surface.
## Only island entry warps the foreground. Games freeze the background
## once so the island can stop rendering while a puzzle is open.
class_name ClayPopup
extends Control

var surface := ColorRect.new()
var backdrop := ColorRect.new()
var frozen: TextureRect
var composite := CanvasGroup.new()
var warp := ShaderMaterial.new()
var blur := ShaderMaterial.new()
var motion: Tween
var fraction := 1.0
var origin: Vector2
var still: bool
var pages := preload("res://ui/design/layouts/page_slide.gd").new()
var nested_dialog: bool
var margin: MarginContainer
var kind: String
var inset := 0
var closing := false
var opaque := false
var suspended_world := false
var suspended_viewport: Viewport
var captured_frame: Texture2D


## Remember a normalized trigger position through resizes and keyboard changes.
func _init(point: Vector2, reduced: bool, game_page := false, overlay := false):
	nested_dialog = overlay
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
	else:
		build_glass()
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(composite)
	warp.shader = preload("res://ui/design/effects/unfold.gdshader")
	warp.set_shader_parameter("origin", origin)
	composite.add_child(surface)
	surface.add_child(pages)
	pages.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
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


## Live backdrops need a separate screen copy below the foreground group.
func build_glass():
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	blur.shader = preload("res://ui/design/effects/backdrop.gdshader")
	blur.set_shader_parameter("shade", Color(PawmateColors.INK, .17))
	backdrop.material = blur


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
	# CanvasGroup breaks Control theme inheritance, so push the popup theme
	# onto the surface that hosts every page and nested dialog.
	if what == NOTIFICATION_THEME_CHANGED and is_instance_valid(surface):
		surface.theme = theme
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
	if nested_dialog:
		surface.position.x = size.x * (1. - fraction)


## Reserve space around the panel on phones and limit line length on tablets.
func fit_card(card: Control, page: String, keyboard: int, backwards := false):
	kind = page
	margin = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pages.show_page(margin, backwards, still)
	margin.add_child(card)
	if not resized.is_connected(layout):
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


## Bypass the offscreen pass when settled. Switching the render mode keeps
## controls mounted, preserving keyboard focus, layout and scroll positions.
func set_compositing(active: bool):
	if active and composite.material == warp:
		return
	composite.material = warp if active else null
	if not active:
		# Remove the automatic white sampling quad along with its shader.
		RenderingServer.canvas_item_clear(composite.get_canvas_item())
	var mode := (
		RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT
		if active
		else RenderingServer.CANVAS_GROUP_MODE_DISABLED
	)
	# The group has no geometry of its own. Fit its shader quad to the
	# children, just as CanvasGroup does on initial creation.
	RenderingServer.canvas_item_set_canvas_group_mode(
		composite.get_canvas_item(),
		mode,
		composite.clear_margin,
		true,
		composite.fit_margin,
		composite.use_mipmaps
	)


## Opening and closing share the same shader and input gate. Restoring
## the origin at rest lets an interrupted transition reverse in place.
func set_fraction(value: float):
	fraction = value
	if nested_dialog:
		surface.position.x = size.x * (1. - value)
	else:
		set_compositing(value < 1.)
	if value >= 1.:
		warp.set_shader_parameter("origin", origin)
	warp.set_shader_parameter("progress", value)
	if not opaque:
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
	var duration := .29 if goal > 0 else .23
	if nested_dialog:
		duration = .26
		motion.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(set_fraction, fraction, goal, duration * absf(goal - fraction))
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
