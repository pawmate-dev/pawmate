## A continuous annular mesh wraps a freshwater lake. The original home
## remains at (0,0) with a southern landing on the two-metre grid.
extends RefCounted

const CENTER := Vector3(0, 0, -361)
const SLICES := 512
const BANDS := 96
const MIN_ZOOM := .012
## A shared, metre-scale habitat field groups trees along sheltered slopes.
var habitat := FastNoiseLite.new()
var occupied := {Vector2i(-1, 3): true}


## Reserve every cell intersecting a trunk or stone, including boundary straddlers.
func reserve(p: Vector3):
	for x in range(floori((p.x - .45) / 2), floori((p.x + .45) / 2) + 1):
		for z in range(floori((p.z - .45) / 2), floori((p.z + .45) / 2) + 1):
			occupied[Vector2i(x, z)] = true


func open(cell: Vector2i, water: bool = false) -> bool:
	if occupied.has(cell):
		return false
	var p = Vector3(cell.x * 2 + 1, 0, cell.y * 2 + 1)
	if preload("res://world/reserve.gd").protected(p):
		return false
	var g = ground(p)
	return water or (is_equal_approx(g.x, p.x) and is_equal_approx(g.z, p.z))


## Sample four corners for a level footing that clears the local slope.
## Cache only used cells, never allocate the entire island grid.
var heights := {}


func footing(cell: Vector2i) -> float:
	if heights.has(cell):
		return heights[cell]
	var high := 0.
	for x in [0, 1]:
		for z in [0, 1]:
			var h := ground(Vector3(2 * (cell.x + x), 0, 2 * (cell.y + z))).y
			high = maxf(high, h)
	var result := snappedf(high, .05)
	heights[cell] = result
	return result


var coast := PackedFloat32Array()
var lake := PackedFloat32Array()
var vertices := PackedVector3Array()

const ISLET := Vector3(24, 0, -350)
const RADIUS := 25.


## The server owns the geometry. Reject non-finite samples, inverted rings
## and out-of-world coordinates before allocating any rendering resources.
func read(bytes: PackedByteArray) -> bool:
	if (
		bytes.size() != 4 + SLICES * (BANDS + 3) * 4
		or bytes.slice(0, 4).get_string_from_ascii() != "PWI1"
	):
		return false
	habitat.seed = 1827
	habitat.frequency = .024
	habitat.fractal_octaves = 4
	vertices.resize(SLICES * (BANDS + 1))
	for i in SLICES:
		var offset := 4 + i * (BANDS + 3) * 4
		var inner := bytes.decode_float(offset)
		var outer := bytes.decode_float(offset + 4)
		if not (inner >= 60 and outer >= inner + 40 and outer <= 500):
			return false
		lake.append(inner)
		coast.append(outer)
		var angle := TAU * i / SLICES
		var axis := Vector3(cos(angle), 0, sin(angle))
		for j in BANDS + 1:
			var h := bytes.decode_float(offset + 8 + j * 4)
			if not (h >= 0 and h <= 180):
				return false
			vertices[j * SLICES + i] = (
				CENTER + axis * lerpf(inner, outer, float(j) / BANDS) + Vector3.UP * (h - .08)
			)
	return true


## Heights are metres. At this scale, forest reaches the summit. Only
## steep exposed faces lose their vegetation outside the snow season.
func pigment(p: Vector3) -> Color:
	var belt := smoothstep(.1, 12., p.y)
	var brush := smoothstep(-.6, .6, habitat.get_noise_2d(p.x, p.z))
	var canopy := Color("#386e62").lerp(Color("#98ad68"), brush)
	return Color("#afc694").lerp(canopy, belt)


## The beach and shader sample one cross section from the actual PWI rim.
## A high rock lip drops onto a narrow shelf while a flat cove carries
## sand well past low water. Keep the historic pier's bed slope unchanged.
func seabed(i: int, distance: float, freshwater: bool) -> float:
	var lip := vertices[i if freshwater else BANDS * SLICES + i].y
	var rock := smoothstep(.16, 1.8, lip)
	# Japanese foreshore survey range (Miyazaki, Niigata and Sakata).
	var sand := .084 + .018 * cos(TAU * i * 9. / SLICES)
	var slope := lerpf(sand, .52, rock)
	if freshwater:
		slope = .32
	else:
		slope = lerpf(.38, slope, smoothstep(4., 8., absf(i - SLICES * .25)))
	return -.08 + (lip + .08) * (1. - smoothstep(0., 1.2, distance)) - slope * distance


## Share vertices across rings, including the final seam, for smooth normals.
func build(root: Node3D):
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in vertices.size():
		var p := vertices[k]
		var radial := (
			vertices[k + SLICES if k < vertices.size() - SLICES else k]
			- vertices[k - SLICES if k >= SLICES else k]
		)
		var tangent := vertices[k + 1 if k % SLICES < SLICES - 1 else k - SLICES + 1] - p
		var steep := 1. - absf(tangent.cross(radial).normalized().y)
		var stone := Color("#697f80").lerp(
			Color("#c1bb9f"), 0.49 + habitat.get_noise_2d(p.x * 3, p.z * 3)
		)
		surface.set_color(pigment(p).lerp(stone, smoothstep(.21, .49, steep)))
		surface.add_vertex(p)
	for row in BANDS:
		for i in SLICES:
			var a := row * SLICES + i
			var b := row * SLICES + (i + 1) % SLICES
			for index in [a, a + SLICES, b + SLICES, a, b + SLICES, b]:
				surface.add_index(index)
	surface.generate_normals()
	var material = preload("res://world/sculpt.gd").material().duplicate()
	material.set_shader_parameter("meadow", true)
	surface.set_material(material)
	var land := MeshInstance3D.new()
	land.name = "Highlands"
	land.mesh = surface.commit()
	root.add_child(land)
	build_islet(root, material)


## Two wooded knolls flank the old level landing. The central pad and
## outermost metre stay flat for construction and the rounded bank.
static func islet_height(p: Vector3) -> float:
	var r := p.length()
	var ridge := exp(-pow((p.z + .55 * p.x - 6.) / 7., 2))
	return smoothstep(3., 13., r) * (1. - smoothstep(14., 24., r)) * (.65 + 3.1 * ridge)


## Cap the spit on compact custom maps to preserve a channel to the lake shore.
func build_islet(root: Node3D, material: Material):
	var clearance := float(Array(lake).min()) - ISLET.distance_to(CENTER) - 5.
	var island := MeshInstance3D.new()
	# Keep the circular playable core, but give its outer bank an
	# asymmetric fringe that descends under the lake instead of a cylinder.
	var bank := SurfaceTool.new()
	bank.begin(Mesh.PRIMITIVE_TRIANGLES)
	bank.set_material(material)
	for row in 27:
		for i in 96:
			var a := TAU * i / 96
			var spit := pow(.5 + .5 * cos(2. * a + .9 + .65 * sin(3. * a)), 3.)
			var lip := minf(
				clearance, RADIUS + 1.8 + 10. * spit + .8 * cos(5 * a) + .6 * sin(9 * a)
			)
			var r := float(row) if row < 25 else lip + 2.6 * (row - 25)
			var p := Vector3(r * cos(a), 0, r * sin(a))
			p.y = islet_height(p) - .08 if row < 26 else -1.38
			bank.set_color(
				(
					pigment(p).lerp(Color("#608764"), smoothstep(0., 3., p.y))
					if row < 25
					else Color("#c8ba94") if row == 25 else Color("#6d8582")
				)
			)
			bank.add_vertex(p)
			if row > 0:
				var j := (row - 1) * 96 + i
				var k := (row - 1) * 96 + (i + 1) % 96
				for index in [j, j + 96, k + 96]:
					bank.add_index(index)
				if row > 1:
					for index in [j, k + 96, k]:
						bank.add_index(index)
	bank.generate_normals()
	island.name = "Islet"
	island.mesh = bank.commit()
	island.position = ISLET
	root.add_child(island)


## Intersect a ray with the straight chord between two radial samples.
## Linear interpolation of the radii drifts on deeply indented shores.
static func chord(a: float, b: float, weights: Vector2) -> float:
	return a * b / (weights.x * b + weights.y * a)


## Project in the horizontal plane, then sample the same two triangles used
## by rendering. No Y coordinate needs to be trusted or sent by a peer.
func ground(point: Vector3, walk_beach := false) -> Vector3:
	var flat := Vector3(point.x, 0, point.z)
	var islet := ISLET + (flat - ISLET).limit_length(RADIUS - .4)
	var d := point - CENTER
	d.y = 0
	if d.is_zero_approx():
		d = Vector3.BACK
	var sector := fposmod(atan2(d.z, d.x) / TAU, 1.) * SLICES
	var i := floori(sector) % SLICES
	var j := (i + 1) % SLICES
	var f := sector - floorf(sector)
	var angle := TAU / SLICES
	var weights := Vector2(sin((1 - f) * angle), sin(f * angle)) / sin(angle)
	var inner := chord(lake[i], lake[j], weights)
	var outer := chord(coast[i], coast[j], weights)
	# The intertidal strip is walkable, but remains outside the building grid.
	# Match both devices independently of their local wave phase.
	if walk_beach and d.length() > outer - 1.:
		var slope := lerpf(-seabed(i, 1., false) - .08, -seabed(j, 1., false) - .08, f)
		var lip := lerpf(seabed(i, 0., false), seabed(j, 0., false), f)
		if slope > .05 and slope < .14 and lip < -.065:
			var reach := minf(d.length() - outer, .60 / slope)
			if reach >= 0.:
				var shore := CENTER + d.normalized() * (outer + reach)
				shore.y = .08 + lerpf(seabed(i, reach, false), seabed(j, reach, false), f)
				return shore
			outer += 1.
	var r := clampf(d.length(), inner + .55, outer - 1.)
	var p := point if r == d.length() else CENTER + d.normalized() * r
	if flat.distance_squared_to(islet) < pow(d.length() - r, 2):
		islet.y = islet_height(islet - ISLET)
		return islet
	var row := clampi(floori((r - inner) / (outer - inner) * BANDS), 0, BANDS - 1)
	# Chords move monotonically outward even for a custom jagged coastline.
	while row > 0 and r < ring_distance(i, j, row, weights):
		row -= 1
	while row < BANDS - 1 and r > ring_distance(i, j, row + 1, weights):
		row += 1
	var a := vertices[row * SLICES + i]
	var b := vertices[(row + 1) * SLICES + i]
	var c := vertices[(row + 1) * SLICES + j]
	var e := vertices[row * SLICES + j]
	var n := (b - a).cross(c - a)
	if (c - a).cross(p - a).y < 0:
		n = (c - a).cross(e - a)
	p.y = .08 + a.y - (n.x * (p.x - a.x) + n.z * (p.z - a.z)) / n.y
	return p


## Evaluate the same radial fraction as the mesh generator.
func ring_distance(i: int, j: int, row: int, weights: Vector2) -> float:
	var u := float(row) / BANDS
	return chord(lerpf(lake[i], coast[i], u), lerpf(lake[j], coast[j], u), weights)
