## A continuous annular mesh wraps a freshwater lake. The original home
## remains at (0,0) and the southern landing still starts at z=13.44.
extends RefCounted

const CENTER := Vector3(0, 0, -32)
const SLICES := 256
const BANDS := 52
const MIN_ZOOM := .105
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
	return water or (is_equal_approx(g.x, p.x) and is_equal_approx(g.z, p.z) and g.y < .03)


var coast := PackedFloat32Array()
var lake := PackedFloat32Array()
var vertices := PackedVector3Array()


## Unlike random noise, a periodic contour closes exactly. The south-facing
## inlet blends into a known radius to keep the old home and pier connected.
func _init():
	for i in SLICES:
		var a := TAU * i / SLICES
		var r := (
			40.5
			+ 5.3 * cos(3 * a + .5)
			+ 3.2 * sin(5 * a - .4)
			+ 2.2 * cos(8 * a)
			+ .9 * sin(15 * a)
		)
		coast.append(lerpf(r, 47., smoothstep(.82, .996, sin(a))))
		lake.append(
			(
				13.7
				+ 2.1 * cos(2 * a - .5)
				+ 1.4 * sin(3 * a + .7)
				+ .8 * cos(6 * a - .6)
				+ .34 * sin(9 * a)
			)
		)
	for row in BANDS + 1:
		for i in SLICES:
			var a := TAU * i / SLICES
			var u := float(row) / BANDS
			var p := CENTER + Vector3(cos(a), 0, sin(a)) * lerpf(lake[i], coast[i], u)
			p.y = elevation(p, u) - .08
			vertices.append(p)


## Five connected summits straddle a winding northern ridge. Both beaches
## meet the water mesh at the same base height. The southern yard stays flat.
static func elevation(p: Vector3, u: float) -> float:
	var north := smoothstep(8., 21., -p.z - 32.)
	var ridge := .54 + .067 * sin(.28 * p.x) + .042 * cos(.58 * p.x)
	var peaks := 8.5 + 2.65 * cos(.535 * p.x) + 1.1 * sin(.9 * p.x) + .65 * cos(1.25 * p.x)
	var slope := exp(-pow((u - ridge) * 5., 2.))
	var foothills := .7 + .48 * cos(.34 * p.z) + .52 * sin(.23 * p.x + .2 * p.z)
	var inland := smoothstep(.02, .2, u) * (1. - smoothstep(.83, .99, u))
	return inland * (north * peaks * slope + maxf(0., foothills) * smoothstep(15., 28., p.length()))


## Muted alpine turf, exposed rock and snow are painted by elevation
## instead of stacking separate cones or hiding gaps with boulders.
static func pigment(p: Vector3) -> Color:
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


## Project in the horizontal plane, then sample the same two triangles used
## by rendering. No Y coordinate needs to be trusted or sent by a peer.
func ground(point: Vector3) -> Vector3:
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
