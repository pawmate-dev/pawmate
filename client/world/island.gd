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
func batch(root: Node3D, node: Node3D, local: Transform3D, placements: Array):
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
		root.add_child(group)
	for child in node.get_children():
		if child is Node3D:
			batch(root, child, local, placements)


## Matching ring indices avoid seams between water, sand and turf.
func shore():
	var previous := []
	for tier in [
		[15.0, -.08, "b0bd72"],
		[15.2, -.38, "9bb467"],
		[16.3, -.42, "e3c17e"],
		[16.65, -.69, "ffcc81"],
		[16.9, -.7, "e8fff1"],
		[18.4, -.71, "83c8c1"],
		[21, -.73, "6ab9bd"],
		[90, -.8, "61a4b1"]
	]:
		var ring := []
		for i in 96:
			var a := TAU * i / 96
			var r: float = tier[0] + .63 * sin(5 * a) + .34 * cos(9 * a) + .17 * sin(19 * a)
			ring.append(Vector3(cos(a) * r, tier[1], sin(a) * r))
		for i in 96:
			if previous.is_empty():
				ink.tri(Vector3(0, -.08, 0), ring[i - 1], ring[i], Color(tier[2]))
			else:
				ink.quad(previous[i - 1], ring[i - 1], ring[i], previous[i], Color(tier[2]))
		previous = ring
	for i in 190:
		var p := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(18, 36)
		ink.box(
			p - Vector3.UP * .68, Vector3(rng.randf_range(.15, 1.2), .01, .08), Color("#b4eee0")
		)


## Meandering dirt trail joins the initial front doorway to the landing.
func path():
	var left := Vector3(-.9, -.055, 3.9)
	var right := Vector3(1, -.055, 3.9)
	for i in 41:
		var z := 4 + i * .25
		var mid := Vector3(cos(i * .091) * .55 + .45, -.055, z)
		var l := mid - Vector3.RIGHT * rng.randf_range(.95, 1.18)
		var r := mid + Vector3.RIGHT * rng.randf_range(.95, 1.18)
		ink.quad(left, right, r, l, Color("#ce9360"))
		left = l
		right = r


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
	if scatter(id, p, stretch, turn):
		return
	var tint: Color = {"maple": Color("#ebbb58"), "pine": Color("#599486"), "oak": Color("#80a575")}[id]
	var crown := Vector3(1.36, 1.87, 1.32) if id == "pine" else Vector3(1.65, 1.53, 1.54)
	ink.oval(p + Vector3.UP * 1.14, Vector3(.38, 1.85, .36), WOOD)
	ink.oval(p + Vector3.UP * h, crown * stretch, tint, 18)


## Keep randomness local so both devices see identical paths and obstacles.
func build(root: Node3D, pack: Node3D = null):
	templates = pack
	rng.seed = 2318
	shore()
	path()
	for i in 16:
		var a := i * TAU / 16
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(10.5, 12.9)
		if i != 4:
			tree(root, p, i)
	for i in 260:
		var p := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(6.3, 13.6)
		if (absf(p.x) < 6.3 and absf(p.z) < 6.3) or (p.z > 0 and absf(p.x) < 2):
			continue
		ink.oval(p - Vector3.UP * .08, Vector3(.23, .021, .15), Color("#92ac62"), 5)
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
		var start := Vector3(2.3 * side, 0, 6.8)
		for j in 4:
			var p: Vector3 = start + Vector3.RIGHT * side * j * 1.25
			ink.box(p + Vector3.UP * .47, Vector3(.2, 1.14, .2), WOOD)
			ink.box(p + Vector3.UP * 1.05, Vector3(.21, .05, .21), Color("#ffc083"))
		for y in [.28, .76]:
			ink.box(start + Vector3(side * 1.875, y, 0), Vector3(3.75, .15, .12), Color("#d38b59"))
		Paint.block(root, start + Vector3(side * 1.875, .5, 0), Vector3(3.9, 1, .18))
	for side in [-1, 1]:
		for i in 8:
			flower(
				Vector3(side * (2.64 + .44 * i), 0, 7.22 + .13 * sin(i)),
				[Color.WHITE, Color("#f58348"), Color("#ffd457")][i % 3]
			)
	# A small landing at the end of the path, with pilings on both sides.
	for i in 16:
		ink.box(
			Vector3(0, -.12, 13.6 + i * .34),
			Vector3(2.42, .22, .315),
			Color("#b87950").lightened(.035 * (i % 3))
		)
	for side in [-1, 1]:
		for z in [14.0, 16.4, 18.5]:
			var p := Vector3(1.12 * side, 0, z)
			ink.box(p, Vector3(.24, 1.55, .24), WOOD)
			ink.box(p + Vector3.UP * .76, Vector3(.26, .07, .26), Color("#f3b674"))
			Paint.block(root, p, Vector3(.24, 1.55, .24))
	ink.bake(root)
	for source in instances:
		batch(root, source, Transform3D.IDENTITY, instances[source])
