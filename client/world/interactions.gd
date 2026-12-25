## Object-local actions. A single action runs immediately. Multiple choices
## share one camera-facing spatial anchor and a vertical stack of native
## buttons, so focus, localization and touch remain available in 3D.
extends Node3D

signal triggered(point: Vector2)

const STANDING := ["games", "kiss", "hug", "holdHands"]
const Outdoor = preload("res://world/outdoor.gd")
const RADIUS := 2.15
const HEIGHT := 2.06
var world
var target: Node3D
var actions: Array = []
var pointer := MeshInstance3D.new()
var choices := VBoxContainer.new()
var prompts := {}
var targets: Array = []
var layer: Control
var locale: AppLocalizations
var callbacks: Dictionary


## UI objects are projected from this world node. Scale follows the projected
## length of a metre, bounded to keep the shortest tap target at 44 px.
func mount(room, overlay: Control, strings: AppLocalizations, handlers: Dictionary):
	world = room
	layer = overlay
	locale = strings
	callbacks = handlers
	process_priority = 10
	# A small clay pointer occupies the scene. Native controls above its tip
	# preserve keyboard navigation and accessible labels at every zoom.
	var cone := CylinderMesh.new()
	cone.top_radius = .17
	cone.bottom_radius = .025
	cone.height = .2
	var glaze := StandardMaterial3D.new()
	glaze.albedo_color = PawmateColors.CARD
	glaze.roughness = 1
	cone.material = glaze
	pointer.mesh = cone
	pointer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pointer.scale.z = .45
	add_child(pointer)
	layer.add_child(choices)
	choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choices.add_theme_constant_override("separation", 6)
	choices.hide()
	world.object_tapped.connect(select)
	world.installed.connect(register)
	world.building_changed.connect(register)
	register()


## Rebind after a remote replacement or edit. A deleted table cannot keep
## an active action in the scene, even if the user was standing beside it.
func register():
	dismiss()
	for prompt in prompts.values():
		prompt.queue_free()
	prompts.clear()
	targets.clear()
	if is_instance_valid(world.mailbox):
		add_target(world.mailbox, ["mailbox"], 1.64, "mail")
	if is_instance_valid(world.partner):
		add_target(world.partner, STANDING, HEIGHT, "together")
	if world.building:
		for i in world.shops.size():
			var shop = world.shops[i]
			add_target(shop.entry, [world.Plan.Town.IDS[i]], 2.4, "town")
		for item in world.building.get_children():
			if item.has_node("BedCalendar"):
				add_target(item.get_node("BedCalendar"), ["periodCalendar"], 1.96, "countdowns")
			if item.has_meta("furnishing"):
				add_target(item, ["build_open"], 1.12)


func add_target(node: Node3D, options: Array, height: float, icon := ""):
	targets.append({"node": node, "options": options, "height": height})
	if icon:
		var action: String = options[0] if options.size() == 1 else "interactPartner"
		var button := ClayIconButton.new(
			locale.t(action), ClayIcon.new(icon, true, 32), activate.bind(node)
		)
		button.flat = false
		button.name = "Prompt_" + action
		for state in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(
				state, PawmateColors.surface(PawmateColors.PAPER, 22, 3)
			)
		layer.add_child(button)
		button.hide()
		prompts[node] = button


## All choices recheck range on activation. Only exposed objects can be
## selected through the orthographic view.
func reachable(node: Node3D) -> bool:
	if not is_instance_valid(node) or not world.active or world.editing:
		return false
	if node == world.partner and world.presence < 1.:
		return false
	if node.has_meta("furnishing") and world.roof.visible:
		return false
	if node.name == "BedCalendar":
		if world.roof.visible or node.get_parent().scale.y < .99:
			return false
		if node.global_basis.z.dot(world.player.global_position - node.global_position) <= 0:
			return false
	var feet: Vector3 = world.player.global_position
	return (
		node.global_position.distance_to(feet) <= RADIUS
		and world.camera.is_position_in_frustum(node.global_position + Vector3.UP * .8)
	)


## Resolve overlapping tap rectangles by screen distance. Dragging or
## twisting never produces an object tap.
func select(point: Vector2):
	var pick: Node3D
	var best := INF
	var ppm := pixels_per_metre()
	for entry in targets:
		var node: Node3D = entry.node
		if not reachable(node):
			continue
		var center: Vector3 = node.global_position + Vector3.UP * entry.height * .5
		if node.name == "BedCalendar":
			center = node.global_position + Vector3.UP * 1.43
		var distance: float = world.camera.unproject_position(center).distance_to(point)
		if distance < minf(best, maxf(24, ppm * .72)):
			best = distance
			pick = node
	if pick:
		activate(pick)
		return
	if target:
		dismiss()
		return
	# The outdoor pieces are batched meshes. Pick their ground footprints
	# instead of creating a physics body for every strip of dirt.
	if world.building and world.active and not world.editing:
		var ground: Vector3 = world.ground(point)
		var id = world.Plan.target_key(world.Plan.selection(world.plan, ground, "floor"))
		var kind = world.plan.get(id, "")
		if kind in Outdoor.TOOLS and ground.distance_to(world.player.position) <= RADIUS:
			callbacks.build_open.call("fence" if kind.begins_with("fence") else kind)


func activate(node: Node3D):
	if not reachable(node):
		return
	dismiss()
	for entry in targets:
		if entry.node != node:
			continue
		if entry.options.size() == 1:
			triggered.emit(
				world.camera.unproject_position(
					node.global_position + Vector3.UP * entry.height * .55
				)
			)
			callbacks[entry.options[0]].call()
			return
		target = node
		actions = entry.options
		for key in actions:
			var button := ClayIconButton.new(
				locale.t(key),
				ClayIcon.new("game" if key == "games" else key, true, 39),
				perform.bind(key)
			)
			button.flat = false
			for state in ["normal", "pressed", "hover"]:
				button.add_theme_stylebox_override(
					state, PawmateColors.surface(PawmateColors.PAPER, 24, 3)
				)
			choices.add_child(button)
			if not world.reduced_motion:
				button.icon_control.pivot_offset = Vector2.ONE * 19.5
				button.icon_control.scale = Vector2.ONE * .08
				button.modulate.a = 0
				var tween := button.create_tween()
				tween.tween_interval((actions.size() - choices.get_child_count()) * .04)
				tween.tween_property(button, "modulate:a", 1., .12)
				(
					tween
					. parallel()
					. tween_property(button.icon_control, "scale", Vector2.ONE, .21)
					. set_trans(Tween.TRANS_BACK)
					. set_ease(Tween.EASE_OUT)
				)
		pointer.show()
		choices.show()
		choices.reset_size()
		position_menu()
		return


func perform(key: String):
	var valid := reachable(target) and key in actions
	if valid:
		triggered.emit(world.camera.unproject_position(target.global_position + Vector3.UP * .9))
	dismiss()
	if valid:
		callbacks[key].call()


func dismiss():
	pointer.hide()
	target = null
	actions = []
	choices.hide()
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()


func pixels_per_metre() -> float:
	return get_viewport().get_visible_rect().size.x / world.camera.size


## Keep the billboard on the camera's right/up axes. The projected controls
## clamp at the safe edge rather than being clipped by the portrait viewport.
func position_menu():
	global_basis = world.camera.global_basis
	global_position = (
		target.global_position + Vector3.UP * (HEIGHT if target == world.partner else 1.1)
	)
	var screen: Vector2 = world.camera.unproject_position(global_position + global_basis.y * .09)
	var viewport_size := get_viewport().get_visible_rect().size
	var scale_factor := clampf(
		world.zoom / 1.26, 1.0, minf(1.46, (viewport_size.x - 24) / choices.size.x)
	)
	choices.scale = Vector2.ONE * scale_factor
	var extent := choices.size * scale_factor
	choices.position = (screen - Vector2(extent.x * .5, extent.y)).clamp(
		Vector2(10, 10), viewport_size - extent - Vector2(10, 10)
	)


## Keep prompts anchored during smooth follow, zoom and partner movement.
func _process(_delta):
	if target:
		if reachable(target):
			position_menu()
		else:
			dismiss()
	var occupied := Rect2()
	for entry in targets:
		var node: Node3D = entry.node
		if not prompts.has(node):
			continue
		var button: Button = prompts[node]
		button.visible = not target and reachable(node)
		if not button.visible:
			continue
		var pos: Vector2 = world.camera.unproject_position(
			node.global_position + Vector3.UP * entry.height
		)
		button.scale = Vector2.ONE * clampf(world.zoom / 1.4, 1., 1.45)
		var span := button.size * button.scale
		button.position = pos - Vector2(span.x * .5, span.y + 5)
		if occupied.intersects(button.get_global_rect()):
			button.position.x = occupied.end.x + 4
		occupied = button.get_global_rect()
