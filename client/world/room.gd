# 3D toy-house room controller: camera, actors, collision and touch input.
#
# The room loads a GLB node convention: Foundation defines bounds,
# COL_* meshes become static box colliders, and Inviter/Invitee are the
# two character models reparented under CharacterBody3D actors. The
# orthographic camera, deterministic pan limit and floating joystick
# give the 2.5D dollhouse feel requested by the product.
extends Node3D

const ACTOR_RADIUS := .34
const Terrain = preload("res://world/terrain.gd")
var terrain: Terrain
const Plan = preload("res://world/plan.gd")
signal tapped(point: Vector3)
signal object_tapped(point: Vector2)
signal building_changed
var mailbox: Node3D
signal installed
## Only the building is rebuilt on edits. The optional downloaded kit is kept
## hidden outside the active scene so it cannot add lights or colliders.
var kit: Node3D
var building: Node3D
## View-only cutaway state, derived from the local avatar and floor plan.
var roof: MeshInstance3D
const Shops = preload("res://world/shops.gd")
var shops := []
var inside_shop := false
var walls: Array[Node3D] = []
var editing := false
var plan: Dictionary = {}
var yaw := PI / 6
var before_edit := []
var tap_id := -1

signal moved(position: Vector2, facing: float)
# Camera state. `center`/`extent` come from the room floor bounds; `focus`
# is the current pan target and `zoom` is a multiplier over extent.
var daylight := preload("res://world/daylight.gd").new()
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
var partner_filtered: Vector3
var fast_motion := false
var reduced_motion := false
## Hide long corrections at the midpoint of a short exit/entry transition.
var rejoining := false
var presence := 1.
var partner_facing_target := PI / 4.0
var layout: Node3D
## Modals suspend input without destroying the scene.
var active := true
signal released_hands
var preview := false
var gesture := ""
var leading := false
var gesture_time := 0.


## Hold hands until released or separated. Each device moves only its own
## physics body. In debug the second body is driven locally.
func emote(action: String, leader: bool):
	gesture = "" if action == "release" else action
	leading = leader
	gesture_time = 0.


func release_hands():
	if gesture == "holdHands":
		released_hands.emit()
	gesture = ""


func follow_hand(follower: CharacterBody3D, guide: CharacterBody3D, delta: float):
	var target := guide.position + guide.basis.x * 1.03
	follower.velocity = (target - follower.position).limit_length(2.85 * delta) / delta
	follower.move_and_slide()
	if terrain:
		follower.position = constrain_walk(follower.position)
	follower.rotation.y = lerp_angle(follower.rotation.y, guide.rotation.y, 1 - exp(-12 * delta))


# Touch/joystick tracking: touch index -> last screen position. `stick`
# owns the active single finger; two fingers switch to pinch/pan.
var touches := {}
var stick := -1
# Joystick maths: anchor screen point, normalized drag axis and walk cycle
# phase.
var anchor := Vector2.ZERO
var axis := Vector2.ZERO
const Companion = preload("res://world/companion.gd")
var local_pose: Companion
var remote_pose: Companion
## A pinch owns the view until the player starts walking again.
var following := false
var camera_distance := 0.0
var last_position := Vector3.ZERO


## Creates the orthographic camera, a soft directional light and the
## paper-colored environment. Warm ambient light keeps the toy-house
## look without flattening material detail.
func _ready():
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.rotation_degrees = Vector3(-44, 30, 0)
	camera.current = true
	add_child(daylight)


## Installs a GLB scene as the room, extracts bounds and actors, builds
## collision bodies for every COL_* MeshInstance3D and creates both
## CharacterBody3D actors with saved or default positions. Returns false
## (freeing the scene) if required nodes are missing.
func install(scene: Node3D, role: String, snapshot: Dictionary) -> bool:
	var replacement: Node3D
	if scene.name == "PawmateKit":
		if (
			not scene.has_meta("terrain")
			or not scene.has_node("Inviter")
			or not scene.has_node("Invitee")
		):
			scene.free()
			return false
		replacement = scene
		scene = FallbackHome.build(replacement)
	var island: bool = scene.get_meta("island", false) == true
	var a := scene.find_child("Inviter", true, false) as Node3D
	var b := scene.find_child("Invitee", true, false) as Node3D
	var base := scene.find_child("Foundation", true, false) as MeshInstance3D
	if not a or not b or (not island and (not base or not base.mesh)):
		if replacement:
			replacement.free()
		scene.free()
		return false
	if kit:
		kit.free()
	kit = replacement
	shops.clear()
	inside_shop = false
	building = null
	roof = null
	walls.clear()
	if layout:
		remove_child(layout)
		layout.queue_free()
	layout = scene
	terrain = scene.get_meta("terrain") if island else null
	add_child(scene)
	mailbox = preload("res://world/mailbox.gd").build(scene) if island else null
	if island:
		center = Vector3(0, .6, 0)
		extent = 12.5
		rebuild(snapshot.get("plan", Plan.initial()))
	else:
		var bounds: AABB = base.global_transform * base.get_aabb()
		center = bounds.get_center()
		center.y = .65
		extent = maxf(3, (bounds.size.x + bounds.size.z) * .76)
	for obj in [] if island else scene.find_children("COL_*", "MeshInstance3D", true, false):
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
	relocate()
	partner_target = partner.position
	rejoining = false
	presence = 1.
	partner_filtered = partner.position
	partner_facing_target = partner.rotation.y
	local_pose = Companion.new(player)
	remote_pose = Companion.new(partner)
	last_position = player.position
	following = false
	focus = center
	adjust_camera()
	installed.emit()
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
	collider.shape.radius = ACTOR_RADIUS
	collider.shape.height = 1.4
	collider.position.y = .7
	body.add_child(collider)
	if coords.size() == 2:
		body.position = Vector3(coords[0], 0, coords[1])
	body.rotation.y = facing
	return body


## The kit is an unattached template, so it must be released explicitly.
func _exit_tree():
	if kit:
		kit.free()


## Project onto the nearest part of the walkable union. Float rounding
## at a deck edge must never switch the next step to the distant beach.
func constrain_walk(point: Vector3) -> Vector3:
	var beach := terrain.ground(point, true)
	var closest := beach
	var cell := Vector2i(floori(point.x / 2), floori(point.z / 2))
	if (
		plan.has(Plan.key(cell.x, cell.y))
		and is_equal_approx(beach.x, point.x)
		and is_equal_approx(beach.z, point.z)
	):
		closest.y = terrain.footing(cell)
		return closest
	for offset in [
		Vector2i.ZERO,
		Vector2i.LEFT,
		Vector2i.RIGHT,
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.ONE,
		-Vector2i.ONE,
		Vector2i(-1, 1),
		Vector2i(1, -1)
	]:
		var tile: Vector2i = cell + offset
		if plan.get(Plan.key(tile.x, tile.y)) == "dock":
			var deck := Vector3(
				clampf(point.x, tile.x * 2, tile.x * 2 + 2),
				0,
				clampf(point.z, tile.y * 2, tile.y * 2 + 2)
			)
			if deck.distance_squared_to(point) < closest.distance_squared_to(point):
				closest = deck
	return closest


func on_land(point: Vector3) -> bool:
	return point.distance_squared_to(constrain_walk(point)) < .00001


## The peer already resolved collisions with its own physics body. Rebuild
## only terrain height and shore limits here. A slightly different plan or
## contact tolerance must never send a live position to a fallback spawn.
func receive_partner(point: Vector3, facing: float):
	partner_target = constrain_walk(point) if terrain else point
	partner_facing_target = facing


## Test the same circular footprint as the physics cylinder. A square
## expansion incorrectly rejects valid contacts near the corners of jambs.
static func overlaps_building(point: Vector3, blocks: Array) -> bool:
	for shape in blocks:
		var d: Vector3 = (point - shape.global_position).abs() - shape.shape.size * .5
		var nearest := Vector2(maxf(d.x, 0.), maxf(d.z, 0.))
		if nearest.length_squared() < ACTOR_RADIUS * ACTOR_RADIUS - .00001:
			return true
	return false


## Only spawning and plan changes require obstacle recovery. Search from
## the displaced character outward so a new wall moves them to its edge.
func safe_point(p: Vector3) -> Vector3:
	if not building:
		return p
	p = constrain_walk(p)
	var blocks := building.find_children("*", "CollisionShape3D", true, false)
	if not overlaps_building(p, blocks):
		return p
	for ring in range(1, 49):
		var radius := ring * .25
		for i in 16:
			var offset := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16.) * radius
			var sample := constrain_walk(p + offset)
			if not overlaps_building(sample, blocks):
				return sample
	return p


## Keep both avatars and the interpolated destination out of new blockers.
func relocate():
	player.position = safe_point(player.position)
	partner.position = safe_point(partner.position)
	partner_target = safe_point(partner_target)
	partner_filtered = partner.position
	update_cutaway()


## Network layouts and edit snapshots share the same validation boundary.
func rebuild(value: Dictionary):
	var migrated := Plan.Outdoor.migrate(value)
	plan = migrated if Plan.valid(migrated) else Plan.initial()
	layout.get_node("Snow").invalidate()
	if building:
		building.free()
	building = FallbackHome.house(
		plan, kit, editing, player.position if editing else Vector3.ZERO, terrain
	)
	layout.add_child(building)
	shops = Shops.build(self)
	layout.get_node("Ocean").reflect_landing(plan, terrain)
	roof = building.get_node("Roof")
	daylight.lantern.visible = false
	for id in plan:
		if plan[id] == "door" and id.ends_with(",h"):
			var parts = id.split(",")
			var x := int(parts[0])
			var z := int(parts[1])
			if (
				Plan.indoor_cell(plan, Plan.key(x, z - 1))
				and not Plan.indoor_cell(plan, Plan.key(x, z))
			):
				daylight.lantern.position = Vector3(
					x * 2 + 1, 1.92 + terrain.footing(Vector2i(x, z - 1)), z * 2 + .34
				)
				daylight.lantern.visible = not editing
				break
	walls.clear()
	for node in building.get_children():
		if node.is_in_group("cutaway"):
			walls.append(node)
	adjust_camera()
	if player and player.get_parent() == layout:
		building_changed.emit()


## Preserve the player's viewpoint while editing in a near-vertical view.
func edit_mode(enabled: bool, value: Dictionary):
	release()
	release_hands()
	editing = enabled
	if enabled:
		before_edit = [focus, zoom, yaw]
		# Frame the local work area to the left of the two rails.
		focus = player.position + Vector3.RIGHT * 3.0
		following = false
		zoom = extent / 22.0
		yaw = 0
	else:
		focus = before_edit[0]
		zoom = before_edit[1]
		yaw = before_edit[2]
	player.visible = not enabled
	partner.visible = not enabled
	rebuild(value)
	if not enabled:
		relocate()
		last_position = player.position
		moved.emit(Vector2(player.position.x, player.position.z), wrapf(player.rotation.y, -PI, PI))


## Project gesture midpoints onto the ground instead of using a fixed yaw.
func ground(point: Vector2) -> Vector3:
	var start := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	var hit: Vector3 = Plane(Vector3.UP, focus.y if editing else 0.).intersects_ray(start, ray)
	if editing:
		for i in 3:
			var cell := Vector2i(floori(hit.x / 2), floori(hit.z / 2))
			var next = Plane(Vector3.UP, terrain.footing(cell)).intersects_ray(start, ray)
			if not next is Vector3:
				break
			hit = next
	return hit


## Test the avatar's feet against the actual floor grid, including furnished
## cells. The camera may orbit or pan across the threshold independently.
func update_cutaway():
	if not building or not is_instance_valid(player):
		return
	var p := player.position
	var inside := Plan.indoor_cell(plan, Plan.key(floori(p.x / 2), floori(p.z / 2)))
	inside_shop = Shops.reveal(shops, Vector2i(floori(p.x / 2), floori(p.z / 2)), self)
	roof.visible = not editing and not inside
	for node in walls:
		var normal := node.basis.z
		var front: bool = (node.position - p).dot(normal) * camera.basis.z.dot(normal) > .01
		node.scale.y = .22 if editing or (inside and front) else 1.0


## Applies zoom and pan. The camera sits back along its forward axis so
## the orthographic near plane never clips the room.
func adjust_camera():
	camera.rotation = Vector3(deg_to_rad(-85 if editing else -44), yaw, 0)
	camera.size = extent / zoom
	update_cutaway()
	# In orthographic mode the default 4000 m depth range loses precision
	# on mobile. Fit the pitched ground and leave clearance for tree crowns.
	var half_height := camera.size * .5 / get_viewport().get_visible_rect().size.aspect()
	camera_distance = maxf(
		extent + 10,
		half_height / tan(-camera.rotation.x) + (185 if zoom < .25 else 22) + absf(focus.y) * 2
	)
	camera.near = 1.0
	camera.far = camera_distance * 2
	camera.position = focus + camera.basis.z * camera_distance


## Clears touch/joystick state when the room is paused by a modal or
## backgrounding, preventing stuck movement.
func release():
	tap_id = -1
	touches.clear()
	axis = Vector2.ZERO
	stick = -1


## Handles finger down/up. First finger starts the floating joystick;
## a second finger cancels the stick so the gesture becomes pinch/pan.
func touch(index: int, point: Vector2, down: bool):
	if not down:
		if tap_id == index and point.distance_to(anchor) < 16:
			if editing:
				tapped.emit(ground(point))
			else:
				object_tapped.emit(point)
		tap_id = -1
		touches.erase(index)
		if stick == index:
			stick = -1
			axis = Vector2.ZERO
		return
	touches[index] = point
	if touches.size() == 1:
		anchor = point
		tap_id = index
		if not editing:
			stick = index
	else:
		tap_id = -1
		stick = -1
		axis = Vector2.ZERO


## Handles drag updates: pinch distance changes zoom and two-finger
## midpoint shifts pan (clamped around the room center); single-finger
## drag moves the joystick knob up to unit radius at a 47px throw.
func drag(index: int, point: Vector2):
	if not touches.has(index):
		return
	if touches.size() == 2:
		following = false
		var other: Vector2 = touches.values()[1 if touches.keys()[0] == index else 0]
		var old: Vector2 = touches[index]
		var pivot := ground((old + other) * .5)
		var span := old.distance_to(other)
		if span > 12 and point.distance_to(other) > 12:
			yaw = wrapf(yaw + (old - other).angle_to(point - other), -PI, PI)
			zoom = clampf(
				zoom * point.distance_to(other) / span,
				Terrain.MIN_ZOOM if terrain and not editing else .35,
				3.5
			)
		adjust_camera()
		focus += pivot - ground((point + other) * .5)
		var pivot_center: Vector3 = (
			player.position if editing else (Terrain.CENTER if terrain else center)
		)
		var reach := 520. if terrain and not editing else extent
		focus = pivot_center + (focus - pivot_center).limit_length(reach)
		adjust_camera()
	elif point.distance_to(anchor) > 10 or tap_id == -1:
		tap_id = -1
		if stick == index:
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
					zoom * (1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else .89),
					Terrain.MIN_ZOOM if terrain and not editing else .35,
					3.5
				)
				adjust_camera()
		elif event is InputEventMouseMotion:
			drag(0, event.position)


## Two cascaded low-pass filters smooth the stair steps in network samples.
## The exact damped solution stays between received positions even if packets
## stop. Limit catch-up speed after losses. Across a long offline gap,
## move only while hidden so the actor never slides through the lake.
func advance_partner(delta: float) -> float:
	var previous := partner.position
	var gap := previous.distance_to(partner_target)
	if gap > 8:
		rejoining = true
	var step := 1. if reduced_motion else delta / .15
	if rejoining:
		presence = move_toward(presence, 0., step)
		if presence == 0.:
			partner.hide()
			partner.position = partner_target
			partner_filtered = partner_target
			partner.rotation.y = partner_facing_target
			rejoining = false
		return 0.
	if presence < 1.:
		presence = move_toward(presence, 1., step)
		partner.visible = not editing
	if gap < .001:
		partner.position = partner_target
		partner_filtered = partner_target
	else:
		var t := (38. if fast_motion else 10.) * delta
		var decay := exp(-t)
		var next := (
			partner_target
			+ ((previous - partner_target) + (partner_filtered - partner_target) * t) * decay
		)
		partner_filtered = partner_target.lerp(partner_filtered, decay)
		next = previous.move_toward(next, 5.5 * delta)
		partner.position = constrain_walk(next) if terrain else next
	partner.rotation.y = lerp_angle(
		partner.rotation.y, partner_facing_target, 1. - exp(-(30. if fast_motion else 12.) * delta)
	)
	return previous.distance_to(partner.position)


## Moves the player with physics collision, orients the model toward
## velocity, drives the walk bob/roll cycle, interpolates the partner
## toward the server target.
func _physics_process(delta):
	if not player:
		return
	last_position = player.position
	var together := gesture == "holdHands"
	var last_partner := partner.position
	if together and preview:
		follow_hand(partner, player, delta)
		partner_target = partner.position
		partner_filtered = partner.position
		partner_facing_target = partner.rotation.y
	else:
		advance_partner(delta)
	var partner_step := last_partner.distance_to(partner.position)
	var input := axis
	if input.is_zero_approx():
		input = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var walking := active and not editing and input.length() > .09
	if (
		gesture
		and (
			player.position.distance_to(partner.position) > 2.65
			or not active
			or (walking and not leading)
		)
	):
		release_hands()
		together = false
	if together and not leading:
		follow_hand(player, partner, delta)
		following = true
		update_cutaway()
		moved.emit(Vector2(player.position.x, player.position.z), wrapf(player.rotation.y, -PI, PI))
	elif walking:
		player.velocity = (
			Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw) * (1.84 if together else 3.4)
		)
		player.rotation.y = lerp_angle(
			player.rotation.y, atan2(player.velocity.x, player.velocity.z), .24
		)
		# A fixed horizontal speed would make climbs faster than flat travel.
		# Shorten only natural hillside steps, leaving the dock and stairs intact.
		if terrain and player.position.y > .05:
			var predicted := constrain_walk(player.position + player.velocity * delta)
			var run: float = player.velocity.length() * delta
			if run > .00001:
				var grade: float = (predicted.y - player.position.y) / run
				player.velocity /= sqrt(1. + minf(9., grade * grade))
		player.move_and_slide()
		if building:
			player.position = constrain_walk(player.position)
		following = true
		update_cutaway()
		moved.emit(Vector2(player.position.x, player.position.z), wrapf(player.rotation.y, -PI, PI))
	local_pose.step(last_position.distance_to(player.position), delta, reduced_motion)
	remote_pose.step(partner_step, delta, reduced_motion)
	if terrain:
		layout.get_node("Snow").advance(delta)
	if gesture:
		gesture_time += delta
		var weight := smoothstep(0, .29, gesture_time)
		if not together:
			weight *= 1. - smoothstep(1.25, 1.65, gesture_time)
		local_pose.pose(player, partner, gesture, leading, weight)
		remote_pose.pose(partner, player, gesture, not leading, weight)
		if not together and gesture_time > 1.65:
			gesture = ""
	# Scale only the artwork, never the character body or collision shape.
	var weight := maxf(.001, smoothstep(0., 1., presence))
	if presence < 1.:
		remote_pose.model.basis = remote_pose.model.basis.scaled(Vector3.ONE * weight)
	partner.get_node("FootShadow").scale = Vector3.ONE * weight


## Follow at display cadence, including the tail after input stops. Interpolate
## between physics samples and use a frame-rate independent time constant.
## No distance threshold toggles camera movement at wide zoom.
func _process(delta):
	if player:
		var eye := player.position + Vector3.UP * .85
		RenderingServer.global_shader_parameter_set(
			"island_walker", Vector4(eye.x, eye.y, eye.z, smoothstep(.28, .58, zoom))
		)
	if not player or not following or editing or not active or touches.size() > 1:
		return
	var target := (
		last_position.lerp(player.position, Engine.get_physics_interpolation_fraction())
		+ Vector3.UP * .65
	)
	focus = focus.lerp(target, 1.0 - exp(-6.5 * delta))
	if focus.distance_squared_to(target) < .000001 and last_position == player.position:
		focus = target
		following = false
	camera.position = focus + camera.basis.z * camera_distance
