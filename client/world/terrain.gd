## A continuous annular mesh wraps a freshwater lake. The original home
## remains at (0,0) with a southern landing on the two-metre grid.
extends RefCounted

const CENTER := Vector3(0, 0, -361)
const SLICES := 512
const BANDS := 96
const MIN_ZOOM := .012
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


## Muted alpine turf, exposed rock and snow are painted by elevation
## instead of stacking separate cones or hiding gaps with boulders.
static func pigment(p: Vector3) -> Color:
	p.y /= 10.
	var grass := Color("#b0bd72").lerp(Color("#79a973"), smoothstep(0., 2.8, p.y))
	var rock := Color("#858798").lerp(Color("#bdb1ac"), smoothstep(3., 8., p.y))
	var rim := p.y + .48 * sin(1.3 * p.x) + .32 * sin(2. * p.z)
	return grass.lerp(rock, smoothstep(2.4, 4.1, rim)).lerp(
		Color("#fff6e5"), smoothstep(7.2, 8.1, rim)
	)


## Share vertices across rings, including the final seam, for smooth normals.
func build(root: Node3D):
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in vertices:
		surface.set_color(pigment(p))
		surface.add_vertex(p)
	for row in BANDS:
		for i in SLICES:
			var a := row * SLICES + i
			var b := row * SLICES + (i + 1) % SLICES
			for index in [a, a + SLICES, b + SLICES, a, b + SLICES, b]:
				surface.add_index(index)
	surface.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.
	material.metallic_specular = 0.
	surface.set_material(material)
	var land := MeshInstance3D.new()
	land.name = "Highlands"
	land.mesh = surface.commit()
	root.add_child(land)
	var island := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS
	disc.bottom_radius = RADIUS + 3
	disc.height = 1.4
	var grass := StandardMaterial3D.new()
	grass.albedo_color = pigment(Vector3.ZERO)
	disc.material = grass
	island.name = "Islet"
	island.mesh = disc
	island.position = ISLET - Vector3.UP * .78
	root.add_child(island)


## Project in the horizontal plane, then sample the same two triangles used
## by rendering. No Y coordinate needs to be trusted or sent by a peer.
func ground(point: Vector3) -> Vector3:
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
	var inner := lerpf(lake[i], lake[j], f)
	var outer := lerpf(coast[i], coast[j], f)
	var r := clampf(d.length(), inner + .55, outer - 1.)
	var p := point if r == d.length() else CENTER + d.normalized() * r
	if flat.distance_squared_to(islet) < pow(d.length() - r, 2):
		return islet
	var row := clampi(floori((r - inner) / (outer - inner) * BANDS), 0, BANDS - 1)
	var a := vertices[row * SLICES + i]
	var b := vertices[(row + 1) * SLICES + i]
	var c := vertices[(row + 1) * SLICES + j]
	var e := vertices[row * SLICES + j]
	var n := (b - a).cross(c - a)
	if (c - a).cross(p - a).y < 0:
		n = (c - a).cross(e - a)
	p.y = .08 + a.y - (n.x * (p.x - a.x) + n.z * (p.z - a.z)) / n.y
	return p
