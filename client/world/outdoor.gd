## Grid v2 stores every outdoor piece as a regular two-metre cell.
extends RefCounted
const Paint = preload("res://world/sculpt.gd")
const TOOLS = ["road", "dock", "fence0", "fence1"]
const WOOD = Color("#ac6444")


## Expand sparse v1 overrides once. Preserve indoor extensions over the old path.
static func migrate(old: Dictionary) -> Dictionary:
	if old.has("grid"):
		return old
	var plan := old.duplicate()
	plan["grid"] = "2"
	for i in 5:
		var id := "0,%d,f" % (2 + i)
		if not plan.erase("road" + str(i)) and not plan.has(id):
			plan[id] = "road"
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
	if kind == "road":
		ink.box(p - Vector3.UP * .08, Vector3(2, .075, 2), Color("#ce9360"))
	elif kind == "dock":
		for j in 6:
			ink.box(
				p + Vector3(0, -.09, (j - 2.5) / 3.),
				Vector3(2, .18, .324),
				WOOD.lightened(.14 + .04 * (j % 2))
			)
		for s in [-1, 1]:
			ink.box(p + Vector3(.89 * s, -.7, 0), Vector3(.17, 1.3, .17), WOOD)
	else:
		var axis := Vector3.RIGHT if kind == "fence0" else Vector3.BACK
		for s in [-1, 1]:
			ink.box(p + axis * .91 * s + Vector3.UP * .38, Vector3(.16, .92, .16), WOOD)
		for y in [.24, .6]:
			ink.box(p + Vector3.UP * y, axis * 1.88 + Vector3.ONE * .12, WOOD.lightened(.18))
		Paint.block(root, p + Vector3.UP * .4, axis * 1.84 + Vector3(.16, .9, .16))
