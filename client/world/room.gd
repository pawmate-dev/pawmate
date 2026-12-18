# 3D toy-house room controller: camera, actors, collision and touch input.
#
# The room loads a GLB node convention: Foundation defines bounds,
# COL_* meshes become static box colliders, and Inviter/Invitee are the
# two character models reparented under CharacterBody3D actors. The
# orthographic camera, deterministic pan limit and floating joystick
# give the 2.5D dollhouse feel requested by the product.
extends Node3D

# Emitted when the two actors cross the interaction distance in either
# direction; main.gd shows/hides the play button in response.
signal proximity(near: bool)
signal moved(position: Vector2, facing: float)
# Camera state. `center`/`extent` come from the room floor bounds; `focus`
# is the current pan target and `zoom` is a multiplier over extent.
var camera := Camera3D.new()
var focus := Vector3.ZERO
var center := Vector3.ZERO
var extent := 10.0
var zoom := 1.0
# Actors and mounted layout. `partner_target` is the latest server-reported
# position, interpolated in _physics_process.
var player: CharacterBody3D
var partner: CharacterBody3D
var partner_target: Vector3
var partner_facing_target := PI / 4.0
var layout: Node3D
# Interaction state: `active` is false while a modal is open, and `near`
# latches proximity to avoid duplicate signals.
var near := false
var active := true
# Touch/joystick tracking: touch index -> last screen position. `stick`
# owns the active single finger; two fingers switch to pinch/pan.
var touches := {}
var stick := -1
# Joystick maths: anchor screen point, normalized drag axis and walk cycle
# phase. `rest_height` is the model's initial bob offset.
var anchor := Vector2.ZERO
var axis := Vector2.ZERO
var stride := 0.0
var rest_height := 0.0


## Creates the orthographic camera, a soft directional light and the
## paper-colored environment. Warm ambient light keeps the toy-house
## look without flattening material detail.
func _ready():
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.rotation_degrees = Vector3(-36, 45, 0)
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-56, -32, 0)
	light.light_energy = .24
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 60
	add_child(light)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("#fff8e7")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("#fff4ec")
	sky.environment.ambient_light_energy = .59
	add_child(sky)


## Installs a GLB scene as the room, extracts bounds and actors, builds
## collision bodies for every COL_* MeshInstance3D and creates both
## CharacterBody3D actors with saved or default positions. Returns false
## (freeing the scene) if required nodes are missing.
func install(scene: Node3D, role: String, snapshot: Dictionary) -> bool:
	var a := scene.find_child("Inviter", true, false) as Node3D
	var b := scene.find_child("Invitee", true, false) as Node3D
	var base := scene.find_child("Foundation", true, false) as MeshInstance3D
	if not a or not b or not base or not base.mesh:
		scene.free()
		return false
	if layout:
		remove_child(layout)
		layout.queue_free()
	layout = scene
	add_child(scene)
	var bounds: AABB = base.global_transform * base.get_aabb()
	center = bounds.get_center()
	center.y = .65
	extent = maxf(3, (bounds.size.x + bounds.size.z) * .76)
	for obj in scene.find_children("COL_*", "MeshInstance3D", true, false):
		var blocker := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var local: AABB = obj.get_aabb()
		box.size = local.size
		shape.shape = box
		shape.position = local.get_center()
		obj.add_child(blocker)
		blocker.add_child(shape)
	player = actor(
		a if role == "inviter" else b,
		snapshot.get("me", []),
		float(snapshot.get("me_facing", PI / 4.0))
	)
	partner = actor(
		b if role == "inviter" else a,
		snapshot.get("partner", []),
		float(snapshot.get("partner_facing", PI / 4.0))
	)
	partner_target = partner.position
	partner_facing_target = partner.rotation.y
	rest_height = player.get_child(0).position.y
	focus = center
	adjust_camera()
	return true


## Wraps one character model in a floating CharacterBody3D with a
## capsule-like cylinder collider. Snapshot coords are [x, z].
func actor(model: Node3D, coords: Array, facing := PI / 4.0) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	layout.add_child(body)
	body.global_position = model.global_position
	model.reparent(body)
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var collider := CollisionShape3D.new()
	collider.shape = CylinderShape3D.new()
	collider.shape.radius = .34
	collider.shape.height = 1.4
	collider.position.y = .7
	body.add_child(collider)
	if coords.size() == 2:
		body.position = Vector3(coords[0], 0, coords[1])
	body.rotation.y = facing
	return body


## Applies zoom and pan. The camera sits back along its forward axis so
## the orthographic near plane never clips the room.
func adjust_camera():
	camera.size = extent / zoom
	camera.position = focus + camera.basis.z * (extent + 10)


## Clears touch/joystick state when the room is paused by a modal or
## backgrounding, preventing stuck movement.
func release():
	touches.clear()
	axis = Vector2.ZERO
	stick = -1


## Handles finger down/up. First finger starts the floating joystick;
## a second finger cancels the stick so the gesture becomes pinch/pan.
func touch(index: int, point: Vector2, down: bool):
	if not down:
		touches.erase(index)
		if stick == index:
			stick = -1
			axis = Vector2.ZERO
		return
	touches[index] = point
	if touches.size() == 1:
		anchor = point
		stick = index
	else:
		stick = -1
		axis = Vector2.ZERO


## Handles drag updates: pinch distance changes zoom and two-finger
## midpoint shifts pan (clamped around the room center); single-finger
## drag moves the joystick knob up to unit radius at a 47px throw.
func drag(index: int, point: Vector2):
	if not touches.has(index):
		return
	if touches.size() == 2:
		var other: Vector2 = touches.values()[1 if touches.keys()[0] == index else 0]
		var old: Vector2 = touches[index]
		zoom = clampf(zoom * point.distance_to(other) / maxf(1, old.distance_to(other)), .65, 3.5)
		var shift := (old - point) * camera.size / get_viewport().get_visible_rect().size.x * .5
		focus += Vector3(shift.x, 0, shift.y * 1.7).rotated(Vector3.UP, PI / 4)
		focus = center + (focus - center).limit_length(extent * .45)
		adjust_camera()
	elif stick == index:
		axis = ((point - anchor) / 47).limit_length()
	touches[index] = point


## Translates touch events into joystick/pan interactions and maps mouse
## input to touch for desktop debugging. Emulated mouse events from
## touchscreens are ignored to avoid double handling.
func _unhandled_input(event):
	if not active:
		return
	if event is InputEventScreenTouch:
		touch(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		drag(event.index, event.position)
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				touch(0, event.position, event.pressed)
			elif (
				event.pressed
				and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
			):
				zoom = clampf(
					zoom * (1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else .89), .65, 3.5
				)
				adjust_camera()
		elif event is InputEventMouseMotion:
			drag(0, event.position)


## Moves the player with physics collision, orients the model toward
## velocity, drives the walk bob/roll cycle, interpolates the partner
## toward the server target and toggles proximity interaction state.
func _physics_process(delta):
	if not player:
		return
	partner.position = partner.position.move_toward(partner_target, delta * 5)
	partner.rotation.y = lerp_angle(
		partner.rotation.y, partner_facing_target, clampf(delta * 8.0, 0.0, 1.0)
	)
	var input := axis
	if input.is_zero_approx():
		input = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var walking := active and input.length() > .09
	var visual := player.get_child(0) as Node3D
	if walking:
		player.velocity = Vector3(input.x, 0, input.y).rotated(Vector3.UP, PI / 4) * 3.4
		player.rotation.y = lerp_angle(
			player.rotation.y, atan2(player.velocity.x, player.velocity.z), .24
		)
		player.move_and_slide()
		stride += delta * 11
		moved.emit(Vector2(player.position.x, player.position.z), wrapf(player.rotation.y, -PI, PI))
		if zoom > 1.3:
			focus = focus.lerp(player.position + Vector3.UP * .65, delta * 4)
			adjust_camera()
	visual.position.y = rest_height + (absf(sin(stride)) * .085 if walking else 0.0)
	visual.rotation.z = sin(stride) * .07 if walking else 0.0
	var close := player.position.distance_to(partner.position) < 1.85
	if close != near:
		near = close
		proximity.emit(near)
