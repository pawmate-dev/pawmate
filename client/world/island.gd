## A seeded meadow enclosed by a scalloped sandy beach. The central 12 m
## square is always clear for building and the southern path stays walkable.
extends RefCounted
const Paint = preload("res://world/sculpt.gd")
const Reserve = preload("res://world/reserve.gd")
const WOOD = Color("#ac6444")
const LEAF = Color("#56905c")
var ink := Paint.new()
## Batch repeated Blender props by shared mesh and local transform. A custom
## kit may contain several submeshes per prop, including nested transforms.
var templates: Node3D
var instances := {}
var rng := RandomNumberGenerator.new()


## Keep island positions, obstacles and random streams independent of art.
func scatter(id: String, at: Vector3, stretch := Vector3.ONE, turn := 0.0, layer := "") -> bool:
	if not templates:
		return false
	var source := templates.find_child(id, true, false) as Node3D
	if not source:
		return false
	var key := id + ":" + layer
	if not instances.has(key):
		instances[key] = []
	instances[key].append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(stretch), at))
	return true


## Partition by 128 m squares. At walking zoom, offscreen groves can
## be culled as a unit instead of transforming every tree on the island.
func batch(
	root: Node3D, node: Node3D, local: Transform3D, placements: Array, slot: String, evergreen: bool
):
	local = local * node.transform
	if node is MeshInstance3D and node.mesh:
		var chunks := {}
		for pose in placements:
			var tile := Vector2i(floori(pose.origin.x / 128.), floori(pose.origin.z / 128.))
			if not chunks.has(tile):
				chunks[tile] = []
			chunks[tile].append(pose * local)
		var pigment = node.get_active_material(0)
		var tree_slot := slot in ["bare", "oak", "maple", "pine"]
		if pigment is ShaderMaterial and (tree_slot or slot != "stone"):
			pigment = pigment.duplicate()
			pigment.set_shader_parameter("plant", true)
		var distant: Mesh = (
			tree_proxy(slot) if tree_slot and slot != "bare" and pigment is ShaderMaterial else null
		)
		for group in chunks.values():
			plant_chunk(root, node.mesh, group, slot, pigment, distant, evergreen)
	for child in node.get_children():
		if child is Node3D:
			batch(root, child, local, placements, slot, evergreen)


## A proxy uses the same local pivot and linear colour contract as a GLB.
## The full model returns before branches are large enough to inspect.
static func tree_proxy(slot: String) -> Mesh:
	var paint := Paint.new()
	var pine := slot == "pine"
	var color: Color = {
		"pine": Color("#376e61"), "oak": Color("#538568"), "maple": Color("#88a859")
	}[slot]
	paint.oval(
		Vector3.UP * 2.94,
		Vector3(1.23, 1.72, 1.21) if pine else Vector3(1.55, 1.12, 1.39),
		color.srgb_to_linear(),
		7
	)
	paint.box(Vector3.UP * 1.1, Vector3(.28, 2.4, .28), Color("#725141").srgb_to_linear())
	return paint.surface.commit()


## Seasonal state stays on the batch. All chunks of a species share both
## meshes and one shader instance, including the autumn colour switch.
static func plant_chunk(
	root: Node3D,
	mesh: Mesh,
	group: Array,
	slot: String,
	pigment: Material,
	distant: Mesh,
	evergreen: bool
):
	var node := MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = group.size()
	for i in group.size():
		multi.set_instance_transform(i, group[i])
	node.multimesh = multi
	if slot in ["marigold", "daisy", "poppy", "aster"]:
		node.set_meta("summer", true)
	if slot in ["bare", "oak", "maple", "pine"]:
		node.set_meta("foliage", "pine" if evergreen else slot)
	if pigment is ShaderMaterial:
		node.material_override = pigment
	if distant:
		node.set_meta("near_mesh", mesh)
		node.set_meta("far_mesh", distant)
	root.add_child(node)


## Use one contour for water and sand. Keep the meadow stream stable
## when changing the resolution of the ocean.
func shore(root: Node3D):
	var terrain = templates.get_meta("terrain")
	root.set_meta("terrain", terrain)
	terrain.build(root)
	beach(root, terrain.CENTER, terrain.coast)
	beach(root, terrain.CENTER, terrain.lake, true)
	# Preserve positions of existing trees and rocks after removing static ripples.
	for i in 190 * 3:
		rng.randf()


## Slope matches the bed attribute in the water shader. The surface
## physically intersects this strip at different radii as the tide moves.
func beach(root: Node3D, center: Vector3, radii: PackedFloat32Array, lake := false):
	var water := preload("res://world/water.gd").new()
	water.name = "Lake" if lake else "Ocean"
	var terrain = root.get_meta("terrain")
	water.build(center, radii, terrain, lake)
	root.add_child(water)
	ink.finish = Paint.Finish.SHORE
	var previous := []
	for offset in [0., .4, .8, 1.2, 2.4, 4.4, 6.8, 10., 14.4, 18.]:
		var ring := []
		for i in radii.size():
			var a := TAU * i / radii.size()
			var r: float = radii[i] + (-offset if lake else offset)
			ring.append(center + Vector3(cos(a) * r, terrain.seabed(i, offset, lake), sin(a) * r))
		if not previous.is_empty():
			var color := Color("#96ac79") if offset < .5 else Color("#e8d6ad")
			for i in ring.size():
				var stone: float = smoothstep(.05, .85, terrain.seabed(i, 0., lake))
				var finish := color.lerp(Color("#77888a").lightened(.08 * (i % 3)), stone)
				if lake:
					ink.quad(previous[i - 1], previous[i], ring[i], ring[i - 1], finish)
				else:
					ink.quad(previous[i - 1], ring[i - 1], ring[i], previous[i], finish)
		previous = ring
	if not lake:
		rock_shelf(terrain, center, radii)
	ink.finish = Paint.Finish.PLAIN


## Joints in the rock break up the exposed rim. Their feet extend beneath
## the lowest tide. Sandy coves and the editable landing stay clear.
func rock_shelf(terrain, center: Vector3, radii: PackedFloat32Array):
	var local := RandomNumberGenerator.new()
	local.seed = 7429
	for i in radii.size():
		var high: float = terrain.seabed(i, 0., false)
		if high < .32:
			continue
		var a := TAU * i / radii.size()
		var axis := Vector3(cos(a), 0, sin(a))
		for j in 5:
			var extent := local.randf_range(.52, 1.64)
			var base := (
				center
				+ axis * (radii[i] + local.randf_range(.1, 4.4))
				+ axis.cross(Vector3.UP) * local.randf_range(-2., 2.)
			)
			var y := local.randf_range(.18, .88) * high - .18 * j
			var top := base + Vector3.UP * y
			var color := Color("#4f7174").lightened(local.randf_range(.02, .29))
			for k in 6:
				var u := axis.rotated(Vector3.UP, k * TAU / 6.) * extent
				var v := axis.rotated(Vector3.UP, (k + 1) * TAU / 6.) * extent
				var l := top + u * .69 - Vector3.UP * (.24 * u.x + .14)
				var r := top + v * .69 - Vector3.UP * (.24 * v.x + .14)
				ink.quad(base + u - Vector3.UP * 1.32, l, r, base + v - Vector3.UP * 1.32, color)
				ink.tri(top, r, l, color.lightened(.26))


## Tilt petals toward the initial camera so flowers read against grass.
func flower(p: Vector3, color: Color):
	var species := "daisy"
	if color == Color("#ffc541") or color == Color("#ffd457"):
		species = "marigold"
	elif color == Color("#9890df"):
		species = "aster"
	elif color != Color.WHITE:
		species = "poppy"
	if scatter(species, p):
		return
	ink.box(p + Vector3.UP * .15, Vector3(.038, .42, .038), LEAF)
	ink.oval(p + Vector3(.09, .09, 0), Vector3(.13, .05, .07), LEAF, 5)
	for i in 5:
		var angle := i * TAU / 5
		ink.oval(
			p + Vector3(.105 * cos(angle), .39 + .085 * sin(angle), -.065 * sin(angle)),
			Vector3(.1, .09, .09),
			color,
			5
		)
	ink.oval(p + Vector3(0, .43, .06), Vector3.ONE * .09, Color("#ffbd25"), 6)


## Vary silhouette and aspect independently of the placement stream. A
## replacement kit must never move obstacles or change the meadow seed.
func tree(root: Node3D, p: Vector3, i: int):
	var h := rng.randf_range(2.4, 3.6)
	var variation := RandomNumberGenerator.new()
	variation.seed = 7142 + i
	var turn := variation.randf_range(0, TAU)
	var stretch := Vector3(
		variation.randf_range(.88, 1.11), .68 + h * .11, variation.randf_range(.84, 1.09)
	)
	var id: String = ["maple", "pine", "oak", "oak"][i % 4]
	Paint.block(root, p + Vector3.UP * .7, Vector3(.86, 1.5, .86))
	if id != "pine":
		scatter("bare", p, stretch, turn)
	if scatter(id, p, stretch, turn):
		return
	var tint: Color = {"maple": Color("#91ae6c"), "pine": Color("#599486"), "oak": Color("#80a575")}[id]
	var crown := Vector3(1.36, 1.87, 1.32) if id == "pine" else Vector3(1.65, 1.53, 1.54)
	ink.oval(p + Vector3.UP * 1.14, Vector3(.38, 1.85, .36), WOOD)
	ink.oval(p + Vector3.UP * h, crown * stretch, tint, 18)


## Keep randomness local so both devices see identical paths and obstacles.
func build(root: Node3D, pack: Node3D = null):
	templates = pack
	rng.seed = 2318
	shore(root)
	for i in 82:
		rng.randf()
	for i in 16:
		var a := i * TAU / 16
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(10.5, 12.9)
		if i == 12:
			p.x -= 2.55
		if i != 4:
			tree(root, p, i)
	var tufts := Paint.new()
	for i in 260:
		var p := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(6.3, 13.6)
		if (absf(p.x) < 6.3 and absf(p.z) < 6.3) or (p.z > 0 and absf(p.x) < 2):
			continue
		reeds(tufts, p, i)
		if i % 6 == 0:
			for j in 4:
				flower(
					p + Vector3(rng.randf_range(-.54, .54), 0, rng.randf_range(-.45, .45)),
					[Color.WHITE, Color("#ffc541"), Color("#f57365"), Color("#9890df")][(i + j) % 4]
				)
		elif i % 9 == 0:
			if not scatter("stone", p):
				ink.oval(p, Vector3(.62, .54, .57), Color("#939aa0"))
			Paint.block(root, p, Vector3(.9, .8, .8))
	for side in [-1, 1]:
		for i in 8:
			flower(
				Vector3(side * (2.64 + .44 * i), 0, 7.22 + .13 * sin(i)),
				[Color.WHITE, Color("#f58348"), Color("#ffd457")][i % 3]
			)
	var grass = tufts.bake(root)
	grass.set_meta("summer", true)
	grass.material_override = Paint.material().duplicate()
	grass.material_override.set_shader_parameter("plant", true)
	woodland(root, root.get_meta("terrain"))
	Reserve.plant(self, root, root.get_meta("terrain"))
	for body in root.get_children():
		if body is StaticBody3D and not body.has_meta("forest"):
			root.get_meta("terrain").reserve(body.position)
	ink.bake(root)
	for key in instances:
		var source = templates.find_child(key.get_slice(":", 0), true, false)
		batch(
			root,
			source,
			Transform3D.IDENTITY,
			instances[key],
			source.name,
			key.ends_with(":evergreen")
		)
	root.add_child(preload("res://world/snow.gd").new())
	root.add_child(preload("res://world/climate.gd").new())
	if is_equal_approx(templates.get_meta("terrain").coast[128], 376.):
		root.add_child(preload("res://world/seabirds.gd").new())


## Creased blades share one summer batch. Choose the bend independently
## of scenery positions and keep the stem anchored at the grass height.
static func reeds(paint: Paint, p: Vector3, seed_value: int):
	paint.finish = Paint.Finish.GRASS
	for i in 9:
		var a := i * 2.4 + seed_value * 1.3
		var dir := Vector3(cos(a), 0, sin(a))
		var stem := p + dir * (.032 * i) - Vector3.UP * .09
		var tip := stem + Vector3.UP * (.16 + .095 * sin(a * 1.37)) + dir * .11
		var side := dir.cross(Vector3.UP) * .034
		var color := Color("#639255").lightened(.075 * (i % 4))
		paint.tri(stem - side, tip, stem + side, color)
		paint.tri(stem + side, tip, stem - side, color)


## Scatter small groves on the expanded meadow. Keep the home, high slopes
## and beaches clear. Collision and art share each sampled ground height.
func woodland(root: Node3D, terrain):
	rng.seed = 4845
	var trees: Array[Vector3] = []
	for i in 2800:
		var candidate := Vector3(rng.randf_range(-400, 400), 0, rng.randf_range(-760, 15))
		if (
			candidate.length() < 15
			or Reserve.protected(candidate)
			or Reserve.walkway(candidate)
			or (absf(candidate.x) < 44 and candidate.z > -13 and candidate.z < 9)
		):
			continue
		var p: Vector3 = terrain.ground(candidate)
		var gradient := Vector2(
			terrain.ground(p + Vector3.RIGHT).y - p.y, terrain.ground(p + Vector3.BACK).y - p.y
		)
		if gradient.length() > 1.18 or absf(candidate.x - p.x) + absf(candidate.z - p.z) > .05:
			continue
		if i % 4 == 0:
			for j in 4:
				var at: Vector3 = terrain.ground(p + Vector3(.38 * j, 0, .4 * sin(j)))
				flower(at, [Color.WHITE, Color("#ffd457"), Color("#9890df")][i % 3])
		elif i % 7 == 0:
			if not scatter("stone", p):
				ink.oval(p, Vector3(.62, .54, .57), Color("#939aa0"))
			Paint.block(root, p, Vector3(.9, .8, .8))
		elif not trees.any(func(other): return p.distance_squared_to(other) < 6.25):
			tree(root, p, i + 16)
			# Low coppice fills the wind shadows of established trees.
			# Its own seed cannot shift another tree or any collision box.
			if terrain.habitat.get_noise_2d(p.x, p.z) < .05:
				for j in 4:
					var angle := j * 2.4 + i * 1.7
					var q: Vector3 = terrain.ground(
						p + Vector3(cos(angle), 0, sin(angle)) * (1.3 + .22 * j)
					)
					var size := .58 + .3 * cos(i * 3.1 + j)
					scatter("oak", q, Vector3(size, .28 * size, size), angle)
			trees.append(p)
