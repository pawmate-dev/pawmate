## A seeded meadow enclosed by a scalloped sandy beach. The central 12 m
## square is always clear for building and the southern path stays walkable.
extends RefCounted
const Paint = preload("res://world/sculpt.gd")
const WOOD = Color("#ac6444")
const LEAF = Color("#56905c")
var ink := Paint.new()
## Batch repeated Blender props by shared mesh and local transform. A custom
## kit may contain several submeshes per prop, including nested transforms.
var templates: Node3D
var instances := {}
var rng := RandomNumberGenerator.new()


## Keep island positions, obstacles and random streams independent of art.
func scatter(id: String, at: Vector3, stretch := Vector3.ONE, turn := 0.0) -> bool:
	if not templates:
		return false
	var source := templates.find_child(id, true, false) as Node3D
	if not source:
		return false
	if not instances.has(source):
		instances[source] = []
	instances[source].append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(stretch), at))
	return true


## One draw per mesh for each kind of tree, stone and flower.
func batch(root: Node3D, node: Node3D, local: Transform3D, placements: Array, slot: String):
	local = local * node.transform
	if node is MeshInstance3D and node.mesh:
		var group := MultiMeshInstance3D.new()
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = node.mesh
		multi.instance_count = placements.size()
		for i in placements.size():
			multi.set_instance_transform(i, placements[i] * local)
		group.multimesh = multi
		if slot in ["marigold", "daisy", "poppy", "aster"]:
			group.set_meta("summer", true)
		if slot in ["bare", "oak", "maple", "pine"]:
			group.set_meta("foliage", slot)
			if node.get_active_material(0) is ShaderMaterial:
				group.material_override = node.get_active_material(0).duplicate()
		root.add_child(group)
	for child in node.get_children():
		if child is Node3D:
			batch(root, child, local, placements, slot)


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
	water.build(center, radii, lake)
	root.add_child(water)
	var previous := []
	for offset in [0., .28, 1.55, 3.3]:
		var ring := []
		for i in radii.size():
			var a := TAU * i / radii.size()
			var r: float = radii[i] + (-offset if lake else offset)
			ring.append(center + Vector3(cos(a) * r, -.08 - offset * .38, sin(a) * r))
		if not previous.is_empty():
			var color := Color("#99b766") if offset < .3 else Color("#f6d48c")
			for i in ring.size():
				if lake:
					ink.quad(previous[i - 1], previous[i], ring[i], ring[i - 1], color)
				else:
					ink.quad(previous[i - 1], ring[i - 1], ring[i], previous[i], color)
		previous = ring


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
		if i != 4:
			tree(root, p, i)
	var tufts := Paint.new()
	for i in 260:
		var p := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(6.3, 13.6)
		if (absf(p.x) < 6.3 and absf(p.z) < 6.3) or (p.z > 0 and absf(p.x) < 2):
			continue
		tufts.oval(p - Vector3.UP * .08, Vector3(.23, .021, .15), Color("#92ac62"), 5)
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
	tufts.bake(root).set_meta("summer", true)
	woodland(root, root.get_meta("terrain"))
	for body in root.get_children():
		if body is StaticBody3D:
			root.get_meta("terrain").reserve(body.position)
	ink.bake(root)
	for source in instances:
		batch(root, source, Transform3D.IDENTITY, instances[source], source.name)
	root.add_child(preload("res://world/climate.gd").new())


## Scatter small groves on the expanded meadow. Keep the home, high slopes
## and beaches clear. Collision and art share each sampled ground height.
func woodland(root: Node3D, terrain):
	rng.seed = 4845
	var trees: Array[Vector3] = []
	for i in 2800:
		var candidate := Vector3(rng.randf_range(-400, 400), 0, rng.randf_range(-760, 15))
		if candidate.length() < 15:
			continue
		var p: Vector3 = terrain.ground(candidate)
		if p.y > 25 or absf(candidate.x - p.x) + absf(candidate.z - p.z) > .05:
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
			trees.append(p)
