## The reserve is a land-use boundary, independent of the installed tree kit.
## The footpath follows a sheltered valley north of the residential terrace.
extends RefCounted


static func protected(p: Vector3) -> bool:
	return density(p) > 0.


## Keep the same centreline as the ground shader, including its approach.
static func trail(z: float) -> float:
	return 6. + 6. * sin(z * .067) + 2. * sin(z * .13)


static func walkway(p: Vector3) -> bool:
	return p.z >= -182. and p.z <= -12. and absf(p.x - trail(p.z)) < 2.4


## Overlapping ellipses follow the north ridge, both lake flanks, the
## inland valley and coastal spurs. Leave gaps for beaches and settlements.
const STANDS = [
	Vector4(6, -105, 72, 77),
	Vector4(-76, -146, 87, 54),
	Vector4(106, -138, 94, 64),
	Vector4(-179, -215, 61, 98),
	Vector4(-211, -339, 62, 98),
	Vector4(-196, -454, 70, 96),
	Vector4(-121, -554, 109, 75),
	Vector4(-32, -597, 92, 61),
	Vector4(92, -558, 99, 72),
	Vector4(176, -480, 68, 87),
	Vector4(215, -367, 67, 105),
	Vector4(192, -242, 62, 76),
	Vector4(-148, -88, 58, 38),
	Vector4(131, -56, 55, 33),
	Vector4(-70, -46, 32, 22)
]


## Vary the woodland edge in world coordinates without depending on an
## imported model's bounds. The same field controls building exclusions.
static func density(p: Vector3) -> float:
	var d := 2.
	for stand in STANDS:
		var delta := Vector2((p.x - stand.x) / stand.z, (p.z - stand.y) / stand.w)
		d = minf(d, delta.length_squared())
	var edge := .15 * sin(.11 * p.x + .06 * p.z) + .12 * cos(.15 * p.z - .08 * p.x)
	return 1. - smoothstep(.48, 1.18, d + edge)


## A jittered grid keeps canopy density bounded. All trunk colliders in
## one sector share a physics body. Placement and seasonal meshes stay separate.
static func plant(island, root: Node3D, terrain):
	var stream := RandomNumberGenerator.new()
	stream.seed = 92613
	var trunks := {}
	var shape := BoxShape3D.new()
	shape.size = Vector3(.88, 2.4, .88)
	for x in range(-304, 305, 7):
		for z in range(-682, -14, 7):
			var p := Vector3(
				x + stream.randf_range(-1.75, 1.75), 0, z + stream.randf_range(-1.75, 1.75)
			)
			var cover := density(p)
			if cover <= 0 or walkway(p) or stream.randf() > cover * .94:
				continue
			var at: Vector3 = terrain.ground(p)
			if Vector2(at.x - p.x, at.z - p.z).length() > .01 or at.y < .4:
				continue
			var grade := Vector2(
				terrain.ground(p + Vector3.RIGHT).y - at.y,
				terrain.ground(p + Vector3.BACK).y - at.y
			)
			if grade.length() > 1.05:
				continue
			var turn := stream.randf_range(0, TAU)
			var scale := stream.randf_range(3.4, 5.7) * lerpf(.58, 1., cover)
			var width := stream.randf_range(1.85, 2.9)
			var size := Vector3(width, scale, width)
			var species := (
				"pine"
				if stream.randf() < .33 + terrain.habitat.get_noise_2d(p.x, p.z) * .48
				else "oak"
			)
			island.scatter(species, at, size, turn, "evergreen")
			var tile := Vector2i(floori(p.x / 64.), floori(p.z / 64.))
			if not trunks.has(tile):
				var body := StaticBody3D.new()
				body.set_meta("forest", true)
				trunks[tile] = body
				root.add_child(body)
			var collider := CollisionShape3D.new()
			collider.shape = shape
			collider.position = at + Vector3.UP * .86
			trunks[tile].add_child(collider)
			terrain.reserve(at)
			var q: Vector3 = terrain.ground(at + Vector3(2.1, 0, 1.6))
			if not walkway(q) and stream.randf() < .28:
				island.scatter("maple", q, Vector3(1.1, .56, 1.1), turn)
