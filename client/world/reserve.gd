## The reserve is a land-use boundary, independent of the installed tree kit.
## The footpath follows a sheltered valley north of the residential terrace.
extends RefCounted


static func protected(p: Vector3) -> bool:
	return Vector2((p.x - 6.) / 72., (p.z + 105.) / 77.).length_squared() <= 1.


## Keep the same centreline as the ground shader, including its approach.
static func trail(z: float) -> float:
	return 6. + 6. * sin(z * .067) + 2. * sin(z * .13)


static func walkway(p: Vector3) -> bool:
	return p.z >= -182. and p.z <= -12. and absf(p.x - trail(p.z)) < 2.4


## Use jittered plots so gaps between tall canopy trees receive understory.
## Source positions never depend on asset availability or frame time.
static func plant(island, root: Node3D, terrain):
	var stream := RandomNumberGenerator.new()
	stream.seed = 92613
	const Paint = preload("res://world/sculpt.gd")
	for x in range(-67, 80, 6):
		for z in range(-181, -27, 6):
			var p := Vector3(
				x + stream.randf_range(-1.6, 1.6), 0, z + stream.randf_range(-1.6, 1.6)
			)
			if not protected(p) or walkway(p):
				continue
			var at: Vector3 = terrain.ground(p)
			if Vector2(at.x - p.x, at.z - p.z).length() > .01:
				continue
			var turn := stream.randf_range(0, TAU)
			var scale := stream.randf_range(3.6, 5.8)
			var width := stream.randf_range(1.85, 2.9)
			var size := Vector3(width, scale, width)
			var species := "pine" if stream.randf() < .21 else "oak"
			island.scatter(species, at, size, turn, "evergreen")
			Paint.block(root, at + Vector3.UP * .78, Vector3(.95, 1.8, .95))
			var q: Vector3 = terrain.ground(at + Vector3(2.1, 0, 1.6))
			if not walkway(q) and stream.randf() < .62:
				island.scatter("maple", q, Vector3(1.1, .56, 1.1), turn)
