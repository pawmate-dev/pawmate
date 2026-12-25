## Grid v2 stores every outdoor piece as a regular two-metre cell.
extends RefCounted
const Paint = preload("res://world/sculpt.gd")
const TOOLS = ["road", "dock", "fence0", "fence1"]
const WOOD = Color("#9c664d")


## Expand sparse v1 overrides once. Preserve indoor extensions over the old path.
static func migrate(old: Dictionary) -> Dictionary:
	if old.has("grid"):
		return old
	var plan := old.duplicate()
	plan["grid"] = "2"
	# The old house sat on z = 2, so the path started behind its door. The
	# house now fronts the street at z = 0, so the approach begins there.
	for i in 5:
		var id := "0,%d,f" % (2 + i)
		if not plan.erase("road" + str(i)) and not plan.has(id):
			plan[id] = "road"
	# The front door now opens at z = 0. Fill the two cells between it and
	# the old road start so the sandstone path reaches the doorstep.
	for z in 2:
		var apron := "0,%d,f" % z
		if not plan.has(apron):
			plan[apron] = "road"
	for i in 6:
		if not plan.erase("fence" + str(i)):
			plan["%d,3,f" % ((-2 - i % 3) if i < 3 else 1 + i % 3)] = "fence0"
	for i in clampi(int(str(old.get("dock", 4))), 0, 4):
		plan["0,%d,f" % (7 + i)] = "dock"
	plan.erase("dock")
	return plan


## Flood from land so removing a supporting tile cannot strand a pier.
static func connected(plan: Dictionary, terrain) -> bool:
	var pending := {}
	var queue := []
	for id in plan:
		if plan[id] != "dock":
			continue
		var fields = id.split(",")
		var cell := Vector2i(int(fields[0]), int(fields[1]))
		pending[cell] = true
		for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if terrain.open(cell + d):
				queue.append(cell)
				break
	while queue:
		var cell = queue.pop_back()
		if pending.erase(cell):
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				queue.append(cell + d)
	return pending.is_empty()


## Mark usable footprints around the current player, including pier extensions.
static func grid(ink, origin: Vector3, terrain):
	for x in range(floori(origin.x / 2) - 6, floori(origin.x / 2) + 7):
		for z in range(floori(origin.z / 2) - 6, floori(origin.z / 2) + 7):
			var p := Vector3(x * 2 + 1, .04, z * 2 + 1)
			if (
				Vector2(p.x - origin.x, p.z - origin.z).length() > 12.01
				or not terrain.open(Vector2i(x, z), true)
			):
				continue
			p.y += terrain.footing(Vector2i(x, z))
			var color = (
				PawmateColors.SOFT_BROWN if terrain.open(Vector2i(x, z)) else PawmateColors.LAVENDER
			)
			for s in [-1, 1]:
				ink.box(p + Vector3.RIGHT * .98 * s, Vector3(.047, .02, 1.96), color)
				ink.box(p + Vector3.BACK * .98 * s, Vector3(1.96, .02, .047), color)


static func draw(root, ink, p: Vector3, kind: String):
	ink.finish = Paint.Finish.PAVING if kind == "road" else Paint.Finish.TIMBER
	if kind == "road":
		ink.box(p - Vector3.UP * .08, Vector3(2, .075, 2), Color("#dbac79"))
		# Flush sandstone pieces leave the walkable surface unchanged.
		for j in 4:
			var slab := p + Vector3(.11 * sin(p.z * 3 + j), -.044, (j - 1.5) * .48)
			var tint := Color("#e8c592").lightened(.042 * (j % 3))
			ink.oval(slab, Vector3(.67 + .08 * cos(j + p.z), .019, .248), tint, 9)
			ink.oval(
				slab + Vector3(.79 * (-1 if j % 2 else 1), 0, .08),
				Vector3(.087, .014, .059),
				tint,
				6
			)
	elif kind == "dock":
		for j in 6:
			ink.box(
				p + Vector3(0, -.09, (j - 2.5) / 3.),
				Vector3(2, .18, .324),
				WOOD.lightened(.14 + .04 * (j % 2))
			)
			for side in [-1, 1]:
				var nail := p + Vector3(.83 * side, .004, (j - 2.5) / 3.)
				ink.box(nail, Vector3(.047, .012, .047), Color("#536365"))
				ink.box(
					nail + Vector3(-side * .29, 0, .074 * side),
					Vector3(.34 + .16 * sin(j * 3.4), .006, .013),
					WOOD
				)
		for s in [-1, 1]:
			var post := p + Vector3(.89 * s, 0, 0)
			ink.box(post, Vector3(.19, .62, .19), WOOD)
			ink.box(post + Vector3.UP * .31, Vector3(.21, .034, .21), Color("#deb58c"))
			for ring in 3:
				ink.box(
					post + Vector3.UP * (.14 + .04 * ring),
					Vector3(.213, .028, .213),
					Color("#f0d2a2")
				)
			ink.box(p + Vector3(.89 * s, -.7, 0), Vector3(.17, 1.3, .17), WOOD)
	else:
		var axis := Vector3.RIGHT if kind == "fence0" else Vector3.BACK
		for s in [-1, 1]:
			ink.box(p + axis * .91 * s + Vector3.UP * .38, Vector3(.16, .92, .16), WOOD)
		for y in [.24, .6]:
			ink.box(p + Vector3.UP * y, axis * 1.88 + Vector3.ONE * .12, WOOD.lightened(.18))
		Paint.block(root, p + Vector3.UP * .4, axis * 1.84 + Vector3(.16, .9, .16))

	ink.finish = Paint.Finish.PLAIN
