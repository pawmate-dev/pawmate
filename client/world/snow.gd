## Snow is local visual state. Both devices sample the same wind and terrain,
## but tracks follow the poses each device actually saw, including offline walks.
extends Node3D

const Sampler = preload("res://world/snow_field.gd")
const Paint = preload("res://world/sculpt.gd")
const Town = preload("res://world/town.gd")
const SIZE := Sampler.SIZE
const HALF := 10
const RES := Sampler.RES
const TRACK_SIZE := 576
const TRACK_RES := 24
const STEP := .64
var snowing := false
var winter := false
var room
var terrain
var blanket := ShaderMaterial.new()
var powder := ShaderMaterial.new()
var pavement := ShaderMaterial.new()
var cap := MeshInstance3D.new()
var patch := MeshInstance3D.new()
var noise := FastNoiseLite.new()
var field: Image
var tracks: Image
var heights: ImageTexture
var impressions: ImageTexture
var origin := Vector2.ZERO
var track_origin := Vector2.ZERO
var clock := 0.
var prints := []
var walkers := {}
var obstacles := {}
var paving := {}
var roads := {}
var walkway := {}
var job: Sampler
var task := -1
var pending := Vector2.ZERO
var dirty := false
var detail := 0.


func _init():
	name = "Snow"


## Cache obstacle centres by nearby cell, independent of replaceable GLBs.
## The map shader samples a mipmapped, island-sized wind field.
func _ready():
	var island := get_parent()
	room = island.get_parent()
	terrain = island.get_meta("terrain")
	noise.seed = 8841
	noise.frequency = .055
	noise.fractal_octaves = 3
	var wind := noise.get_image(256, 256)
	wind.generate_mipmaps()
	powder.shader = preload("res://world/powder.gdshader")
	blanket.shader = preload("res://world/snow.gdshader")
	pavement.shader = blanket.shader
	var texture := ImageTexture.create_from_image(wind)
	blanket.set_shader_parameter("deposits", texture)
	powder.set_shader_parameter("deposits", texture)
	pavement.set_shader_parameter("deposits", texture)
	cap.material_override = pavement
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cap)
	noise.frequency = .34
	for item in island.get_children():
		if item.has_meta("forest"):
			for trunk in item.get_children():
				register_obstacle(Vector2(trunk.position.x, trunk.position.z))
		elif item is StaticBody3D:
			register_obstacle(Vector2(item.position.x, item.position.z))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 20
	plane.subdivide_width = 319
	plane.subdivide_depth = 319
	patch.mesh = plane
	patch.custom_aabb = AABB(Vector3(-10, -1, -10), Vector3(20, 183, 20))
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.material_override = powder
	patch.hide()
	add_child(patch)


## Bucket static trunks and boulders only once per island installation.
func register_obstacle(p: Vector2):
	var cell := Vector2i((p * .5).floor())
	for x in range(-1, 2):
		for z in range(-1, 2):
			var key := cell + Vector2i(x, z)
			if not obstacles.has(key):
				obstacles[key] = []
			obstacles[key].append(p)


## Keep the original terrain and shadows. Seasonal changes never modify
## collision or the network pose, and thawing clears both walkers' trails.
func set_winter(enabled: bool):
	winter = enabled
	if not enabled and room.player:
		for actor in [room.player, room.partner]:
			actor.get_node("FootShadow").position.y = .009
	for id in ["Highlands", "Islet"]:
		get_parent().get_node(id).material_override = blanket if enabled else null
	patch.hide()
	prints.clear()
	walkers.clear()
	tracks = null
	field = null
	clock = 0
	invalidate()


## Re-evaluate the footprint after a local edit or remote layout update.
func invalidate():
	paving = {}
	roads = {}
	var sites := Town.lots(room.plan)
	walkway = Town.walkway(room.plan, sites)
	# Exclude covered floors and outdoor slabs from the camera-local powder.
	for lot in sites:
		for x in 3:
			for z in 3:
				paving[lot + Vector2i(x, z)] = true
	for id in room.plan:
		if id.ends_with(",f") and room.plan[id] not in ["fence0", "fence1"]:
			var parts = id.split(",")
			var cell := Vector2i(int(parts[0]), int(parts[1]))
			paving[cell] = true
			if room.plan[id] == "road":
				roads[cell] = true
	cap.mesh = null
	pavement.set_shader_parameter("track_detail", 0.)
	if winter:
		build_cap()
	field = null
	patch.hide()


## Keep the upper surface above the stone and merge adjoining tiles at
## identical world coordinates. This mesh only changes with the layout or season.
func build_cap():
	var ink := Paint.new()
	for x in walkway:
		var bounds := Rect2(x, Town.WALK_NORTH, 1., Town.WALK_SOUTH - Town.WALK_NORTH)
		cover_rect(ink, bounds, 0.)
	for cell in roads:
		cover_rect(ink, Rect2(Vector2(cell) * 2., Vector2.ONE * 2.), terrain.footing(cell))
	if ink.count:
		cap.mesh = ink.surface.commit()


## Coarse world-space relief is enough for shallow snow on hard surfaces.
## Every edge sample is shared by neighbouring tiles at the same footing.
func cover_rect(ink: Paint, bounds: Rect2, height: float):
	var columns := ceili(bounds.size.x * 4.)
	var rows := ceili(bounds.size.y * 4.)
	var stride := columns + 1
	var points := PackedVector3Array()
	for z in range(rows + 1):
		for x in range(stride):
			var p := bounds.position + bounds.size * Vector2(float(x) / columns, float(z) / rows)
			points.append(Vector3(p.x, height + cap_depth(p), p.y))
	for z in rows:
		for x in columns:
			var i := z * stride + x
			ink.quad(
				points[i], points[i + 1], points[i + stride + 1], points[i + stride], Color.WHITE
			)


## Sample the same shallow relief for the mesh and the avatars' contact shadows.
func cap_depth(p: Vector2) -> float:
	return .047 + .036 * noise.get_noise_2d(p.x * 1.5 + p.y * .4, p.y * 1.4)


## Finish only completed jobs on the physics thread. A changed layout
## replaces the paving dictionary, invalidating any in-flight samples.
func recenter(start: Vector2):
	if task >= 0:
		if not WorkerThreadPool.is_task_completed(task):
			return
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		if is_same(job.paving, paving) and pending.distance_to(start) < 3:
			apply_field(pending, job.result)
		job = null
	if field and start == origin:
		return
	job = Sampler.new()
	job.terrain = terrain
	job.noise = noise
	job.paving = paving
	job.walkway = walkway
	job.obstacles = obstacles
	pending = start
	task = WorkerThreadPool.add_task(job.generate.bind(start, origin, field))


## Reap the outstanding worker before releasing its terrain and noise.
func _exit_tree():
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)


func apply_field(start: Vector2, next: Image):
	field = next
	origin = start
	patch.position = Vector3(start.x + HALF, 0, start.y + HALF)
	powder.set_shader_parameter("origin", origin)
	if not heights:
		heights = ImageTexture.create_from_image(field)
		powder.set_shader_parameter("field", heights)
	else:
		heights.update(field)


## Repaint only after a foot lands or the bounded track window moves.
## Negative pressure represents the soft displaced rim around a boot.
func stamp(point: Vector2, heading: Vector2, born: float):
	var center := (point - track_origin) * TRACK_RES
	var side := heading.orthogonal()
	for y in range(maxi(0, floori(center.y) - 7), mini(TRACK_SIZE, ceili(center.y) + 7)):
		for x in range(maxi(0, floori(center.x) - 7), mini(TRACK_SIZE, ceili(center.x) + 7)):
			var offset := (Vector2(x + .5, y + .5) - center) / TRACK_RES
			var along := offset.dot(heading)
			var across := offset.dot(side)
			var toe := Vector2(across / .127, (along - .042) / .173).length()
			var heel := Vector2(across / .098, (along + .094) / .11).length()
			var d := minf(toe, heel)
			if d >= 1.42:
				continue
			var pressure := 1. - smoothstep(.48, 1.04, d)
			pressure -= .83 * smoothstep(.84, 1.12, d) * (1. - smoothstep(1.12, 1.42, d))
			var old := tracks.get_pixel(x, y)
			if pressure < 0 and old.r > 0 and clock - old.g < 70:
				continue
			tracks.set_pixel(x, y, Color(pressure, born, 0))
	dirty = true


## Keep recent prints in world space when the camera moves. Rebasing the
## clock avoids half-float loss of precision on long-running sessions.
func refresh_tracks():
	if tracks and (track_origin - origin + Vector2.ONE * 2).length_squared() <= 2 and clock < 256:
		return
	var shift := clock if clock >= 256 else 0.
	clock -= shift
	track_origin = origin - Vector2.ONE * 2
	tracks = Image.create(TRACK_SIZE, TRACK_SIZE, false, Image.FORMAT_RGH)
	for step in prints:
		step.born -= shift
		stamp(step.point, step.heading, step.born)
	powder.set_shader_parameter("track_origin", track_origin)
	pavement.set_shader_parameter("track_origin", track_origin)
	dirty = true


## Integrate actual travel, ignoring rejoin corrections, edits and idle
## rotation. Track the two actors independently even while holding hands.
func walk(body: CharacterBody3D, pose, hidden: bool):
	var here := Vector2(body.position.x, body.position.z)
	var here_cell := Vector2i((here * .5).floor())
	var state: Dictionary = walkers.get(body, {"last": here, "stride": 0., "side": 1.})
	var delta: Vector2 = here - state.last
	state.last = here
	walkers[body] = state
	if hidden or delta.length() > .85:
		state.stride = 0.
	else:
		state.stride += delta.length()
		if state.stride >= STEP:
			state.stride -= STEP
			var heading := delta.normalized()
			var point: Vector2 = here + heading.orthogonal() * .134 * state.side
			state.side *= -1.
			var cell := Vector2i((point * .5).floor())
			if not paving.has(cell):
				prints.append({"point": point, "heading": heading, "born": clock})
				if prints.size() > 256:
					prints.pop_front()
				if tracks and patch.visible:
					stamp(point, heading, clock)
	var lift := 0.
	var pixel := (here - origin) * RES
	if roads.has(here_cell):
		lift = cap_depth(here)
	elif here.y >= Town.WALK_NORTH and here.y < Town.WALK_SOUTH and walkway.has(floori(here.x)):
		lift = maxf(0., cap_depth(here) - body.position.y)
	elif (
		patch.visible
		and pixel.x >= 0
		and pixel.y >= 0
		and pixel.x < SIZE - 1
		and pixel.y < SIZE - 1
	):
		var x := floori(pixel.x)
		var y := floori(pixel.y)
		var a := lerpf(field.get_pixel(x, y).g, field.get_pixel(x + 1, y).g, pixel.x - x)
		var b := lerpf(field.get_pixel(x, y + 1).g, field.get_pixel(x + 1, y + 1).g, pixel.x - x)
		var radius := here.distance_to(Vector2(room.focus.x, room.focus.z))
		lift = maxf(
			0., lerpf(a, b, pixel.y - y) * detail * (1. - smoothstep(5., 9.35, radius)) - .08
		)
	pose.model.position.y += maxf(0., lift - .038)
	body.get_node("FootShadow").position.y = .009 + lift


## Called after the pose animator has restored the imported rest transforms.
func advance(delta: float):
	if not winter:
		return
	clock += delta * (4. if snowing else 1.)
	while prints and clock - prints.front().born > 90.:
		prints.pop_front()
	detail = 0. if room.editing else smoothstep(.32, .72, room.zoom)
	var focus := Vector2(room.focus.x, room.focus.z)
	if detail > 0.:
		recenter(focus.round() - Vector2.ONE * HALF)
	patch.visible = (
		detail > 0. and field != null and (focus - origin - Vector2.ONE * HALF).length() < 2.
	)
	if not patch.visible:
		tracks = null
	else:
		refresh_tracks()
		powder.set_shader_parameter("focus", Vector2(room.focus.x, room.focus.z))
		powder.set_shader_parameter("clock", clock)
		powder.set_shader_parameter("detail", detail)
	pavement.set_shader_parameter("track_detail", detail if patch.visible else 0.)
	pavement.set_shader_parameter("clock", clock)
	walk(room.player, room.local_pose, room.editing)
	walk(room.partner, room.remote_pose, room.editing or room.presence < 1.)
	if dirty and tracks:
		if not impressions:
			impressions = ImageTexture.create_from_image(tracks)
			powder.set_shader_parameter("tracks", impressions)
			pavement.set_shader_parameter("tracks", impressions)
		else:
			impressions.update(tracks)
		dirty = false
