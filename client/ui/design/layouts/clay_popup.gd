## A soft-focus backdrop and a camera-independent native control surface.
## The GPU bends the composited controls together during entry and exit.
class_name ClayPopup
extends Control

var surface := ColorRect.new()
var backdrop := ColorRect.new()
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


## Remember a normalized trigger position through resizes and keyboard changes.
func _init(point: Vector2, reduced: bool, game_page := false):
	origin = point
	still = reduced or DisplayServer.get_name() == "headless"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	opaque = game_page
	if opaque:
		# Game pages fill the viewport and accept input immediately. The
		# regular popup would copy the entire screen twice on every frame.
		still = true
		backdrop.color = PawmateColors.GAME_DESK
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


## Suspend only the viewport this opaque popup covers. Hidden retiring
## popups must release it immediately, including rapid close and reopen.
func _notification(what: int):
	if not opaque:
		return
	if (
		what in [NOTIFICATION_ENTER_TREE, NOTIFICATION_VISIBILITY_CHANGED, NOTIFICATION_EXIT_TREE]
		and is_inside_tree()
	):
		if what != NOTIFICATION_EXIT_TREE and is_visible_in_tree():
			if not get_viewport().disable_3d:
				get_viewport().disable_3d = true
				suspended_world = true
		elif suspended_world:
			get_viewport().disable_3d = false
			suspended_world = false


func _resize_surface():
	surface.size = size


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


## Input hits native, unwarped controls only once the opening is complete.
func set_fraction(value: float):
	fraction = value
	if not opaque:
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
