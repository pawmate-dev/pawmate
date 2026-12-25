## The reserve is a land-use boundary, independent of the installed tree kit.
## The footpath follows a sheltered valley north of the residential terrace.
extends RefCounted


static func protected(p: Vector3) -> bool:
	return Vector2((p.x - 6.) / 72., (p.z + 105.) / 77.).length_squared() < 1.


## Keep the same centreline as the ground shader, including its approach.
static func trail(z: float) -> float:
	return 6. + 6. * sin(z * .067) + 2. * sin(z * .13)


static func walkway(p: Vector3) -> bool:
	return p.z >= -182. and p.z <= -12. and absf(p.x - trail(p.z)) < 4.5


## Keep the entire coastal terrace free of scenery, including spare land
## for dragged buildings and the foot of the approach to the forest path.
static func district(p: Vector3) -> bool:
	return absf(p.x) < 46. and p.z > -22.


## A jittered grid keeps canopy density bounded. All trunk colliders in
## one sector share a physics body. Placement and seasonal meshes stay separate.
static func plant(island, root: Node3D, terrain):
	var stream := RandomNumberGenerator.new()
	stream.seed = 92613
	var trunks := {}
	var shape := BoxShape3D.new()
	shape.size = Vector3(.88, 2.4, .88)
	for x in range(-400, 401, 6):
		for z in range(-760, 24, 6):
			var p := Vector3(
				x + stream.randf_range(-1.75, 1.75), 0, z + stream.randf_range(-1.75, 1.75)
			)
			if district(p) or walkway(p):
				continue
			var at: Vector3 = terrain.ground(p)
			if Vector2(at.x - p.x, at.z - p.z).length() > .01 or at.y < .22:
				continue
			var grade := Vector2(
				terrain.ground(p + Vector3.RIGHT).y - at.y,
				terrain.ground(p + Vector3.BACK).y - at.y
			)
			# The canopy closes above the coastal fringe and thins on cliffs.
			var cover := lerpf(.62, .99, smoothstep(.22, 3., at.y))
			if grade.length() > 1.42 or stream.randf() > cover:
				continue
			var turn := stream.randf_range(0, TAU)
			var scale := stream.randf_range(3.4, 5.7) * lerpf(.58, 1., cover)
			var width := stream.randf_range(2.14, 2.98)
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
			if not district(q) and not walkway(q) and stream.randf() < .28:
				island.scatter("maple", q, Vector3(1.1, .56, 1.1), turn)
