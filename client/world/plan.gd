## Shared two-metre grid. Floor entries own one optional furnishing, horizontal
## and vertical edges are canonical even when two rooms share the same wall.
extends RefCounted

const ITEMS = ["sofa", "bed", "table", "pot"]
const EDGES = ["wall", "door", "window", "art", "back"]
const TOOLS = ["floor", "wall", "door", "window", "sofa", "bed", "table", "pot", "art", "erase"]


static func key(x: int, z: int, side := "f") -> String:
	return "%d,%d,%s" % [x, z, side]


## Starting footprint and openings for an unedited couple.
static func initial() -> Dictionary:
	var plan := {}
	for x in range(-2, 2):
		for z in range(-2, 2):
			plan[key(x, z)] = "floor"
		plan[key(x, -2, "h")] = "window" if x in [-1, 1] else "wall"
		plan[key(x, 2, "h")] = "door" if x == 0 else "wall"
		plan[key(-2, x, "v")] = "wall"
		plan[key(2, x, "v")] = "window" if x == 0 else "wall"
		plan[key(0, x, "v")] = "door" if x == 0 else "wall"
	plan["-1,2,h"] = "window"
	plan["-2,-2,f"] = "bed0"
	plan["-1,-2,f"] = "pot0"
	plan["0,-2,f"] = "sofa0"
	plan["1,-1,f"] = "table0"
	plan["-2,-2,h"] = "art"
	plan["-2,1,f"] = "pot0"
	return plan


## Check both network and local plans before constructing geometry. Wall
## decorations face an occupied floor cell and never float after demolition.
static func valid(plan: Dictionary) -> bool:
	if plan.size() > 120:
		return false
	var floors := 0
	for id in plan:
		if not id is String or not plan[id] is String:
			return false
		var parts: PackedStringArray = id.split(",")
		if parts.size() != 3:
			return false
		var x := int(parts[0])
		var z := int(parts[1])
		var side := parts[2]
		var kind: String = plan[id]
		if id != key(x, z, side) or x < -3 or x > 3 or z < -3 or z > 3:
			return false
		if side == "f":
			floors += 1
			if (
				x == 3
				or z == 3
				or (
					kind != "floor"
					and (kind.left(-1) not in ITEMS or kind.right(1) not in ["0", "1", "2", "3"])
				)
			):
				return false
		else:
			if side not in ["h", "v"] or kind not in EDGES:
				return false
			var front := key(x, z)
			var back := key(x - int(side == "v"), z - int(side == "h"))
			if not plan.has(front) and not plan.has(back):
				return false
			if (kind == "art" and not plan.has(front)) or (kind == "back" and not plan.has(back)):
				return false
			if (
				kind == "door"
				and (plan.get(front, "floor") != "floor" or plan.get(back, "floor") != "floor")
			):
				return false
	return floors > 0


## Select the closest wall edge, using the tapped side for picture orientation.
## Erasing near an edge removes the hanging item first, then the wall.
static func edit(plan: Dictionary, point: Vector3, tool: String, turn: int) -> Dictionary:
	var x := floori(point.x / 2)
	var z := floori(point.z / 2)
	var dx := point.x - 2 * roundf(point.x / 2)
	var dz := point.z - 2 * roundf(point.z / 2)
	var vertical := absf(dx) < absf(dz)
	var edge := key(roundi(point.x / 2), z, "v") if vertical else key(x, roundi(point.z / 2), "h")
	var cell := key(x, z)
	var next := plan.duplicate()
	if tool == "erase":
		if minf(absf(dx), absf(dz)) < .45 and plan.has(edge):
			if plan[edge] in ["art", "back"]:
				next[edge] = "wall"
			else:
				next.erase(edge)
		elif plan.get(cell, "floor") == "floor":
			next.erase(cell)
		else:
			next[cell] = "floor"
	elif tool in EDGES:
		if tool == "art":
			if plan.get(edge) != "wall":
				return plan
			next[edge] = "art" if (dx if vertical else dz) >= 0 else "back"
		elif plan.get(edge) not in ["art", "back"]:
			next[edge] = tool
	elif tool == "floor" and not plan.has(cell):
		next[cell] = "floor"
	elif tool in ITEMS and plan.get(cell) == "floor":
		next[cell] = tool + str(turn % 4)
	return next if valid(next) else plan
