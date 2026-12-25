## Shared two-metre grid. Floor entries own one optional furnishing, horizontal
## and vertical edges are canonical even when two rooms share the same wall.
extends RefCounted

const Town = preload("res://world/town.gd")
const Outdoor = preload("res://world/outdoor.gd")
const BUILD_RADIUS := 12.0
const ITEMS = ["sofa", "bed", "table", "pot"]
const EDGES = ["wall", "door", "window", "art", "back"]
const TOOLS = ["floor", "wall", "door", "window", "sofa", "bed", "table", "pot", "art", "erase"]


## Snap once for both range checks and edits. A wall is owned by either
## adjoining cell, even when the user taps outside the boundary.
static func selection(plan: Dictionary, point: Vector3, tool: String) -> Vector3i:
	var x := floori(point.x / 2)
	var z := floori(point.z / 2)
	var dx := point.x - 2 * roundf(point.x / 2)
	var dz := point.z - 2 * roundf(point.z / 2)
	var vertical := absf(dx) < absf(dz)
	var edge := (
		Vector3i(roundi(point.x / 2), 1, z) if vertical else Vector3i(x, 2, roundi(point.z / 2))
	)
	var erase_edge := (
		tool == "erase" and minf(absf(dx), absf(dz)) < .45 and plan.has(target_key(edge))
	)
	return edge if tool in EDGES or erase_edge else Vector3i(x, 0, z)


static func target_key(target: Vector3i) -> String:
	return key(target.x, target.z, ["f", "v", "h"][target.y])


## Use the snapped centre instead of the pointer position. This also
## prevents tapping the near end of a wall to modify an unreachable edge.
static func restriction(target: Vector3i, origin: Vector3) -> String:
	var cell := Vector2i(target.x, target.z)
	var side := Vector2i(int(target.y == 1), int(target.y == 2))
	var snapped := Vector2(cell * 2 + Vector2i.ONE - side)
	return "buildCloser" if snapped.distance_to(Vector2(origin.x, origin.z)) > BUILD_RADIUS else ""


static func key(x: int, z: int, side := "f") -> String:
	return "%d,%d,%s" % [x, z, side]


## Starting footprint and openings for an unedited couple.
static func initial() -> Dictionary:
	var plan := Outdoor.migrate({})
	# Align the front wall with the shop fronts at z = 0 so the shared
	# walkway runs in front of every door instead of through this house.
	for x in range(-2, 2):
		for z in range(-4, 0):
			plan[key(x, z)] = "floor"
		plan[key(x, -4, "h")] = "window" if x in [-1, 1] else "wall"
		plan[key(x, 0, "h")] = "door" if x == 0 else "wall"
	for z in range(-4, 0):
		plan[key(-2, z, "v")] = "wall"
		plan[key(2, z, "v")] = "window" if z == -2 else "wall"
		plan[key(0, z, "v")] = "door" if z == -2 else "wall"
	plan["-1,0,h"] = "window"
	plan["-2,-4,f"] = "bed0"
	plan["-1,-4,f"] = "pot0"
	plan["0,-4,f"] = "sofa0"
	plan["1,-3,f"] = "table0"
	plan["-2,-4,h"] = "art"
	plan["-2,-1,f"] = "pot0"
	return plan


## Check both network and local plans before constructing geometry. Wall
## decorations face an occupied floor cell and never float after demolition.
static func valid(plan: Dictionary) -> bool:
	if plan.size() > 1025 or not Town.valid(plan):
		return false
	var floors := 0
	var indoor := 0
	for id in plan:
		if not id is String or not plan[id] is String:
			return false
		if id == "grid" and plan[id] == "2":
			continue
		indoor += 1
		if id == "groceries":
			if plan[id].length() != 6 or not plan[id].replace("1", "").replace("0", "").is_empty():
				return false
			continue
		if id == "town" or (id.begins_with("town:") and Town.valid_item(id, plan[id])):
			continue
		var parts: PackedStringArray = id.split(",")
		if parts.size() != 3:
			return false
		var x := int(parts[0])
		var z := int(parts[1])
		var side := parts[2]
		var kind: String = plan[id]
		if id != key(x, z, side) or absi(x) > 511 or absi(z) > 511:
			return false
		if side == "f":
			if kind in Outdoor.TOOLS:
				continue
			floors += 1
			if (
				kind != "floor"
				and (kind.left(-1) not in ITEMS or kind.right(1) not in ["0", "1", "2", "3"])
			):
				return false
		else:
			if side not in ["h", "v"] or kind not in EDGES:
				return false
			var front := key(x, z)
			var back := key(x - int(side == "v"), z - int(side == "h"))
			if not indoor_cell(plan, front) and not indoor_cell(plan, back):
				return false
			if (
				(kind == "art" and not indoor_cell(plan, front))
				or (kind == "back" and not indoor_cell(plan, back))
			):
				return false
			if kind == "door" and (blocked(plan, front) or blocked(plan, back)):
				return false
	return floors > 0 and indoor <= 1024


static func indoor_cell(plan: Dictionary, id: String) -> bool:
	return plan.has(id) and plan[id] not in Outdoor.TOOLS


static func blocked(plan: Dictionary, id: String) -> bool:
	return plan.get(id, "floor") not in ["floor", "road", "dock"]


## Select the closest wall edge, using the tapped side for picture orientation.
## Erasing near an edge removes the hanging item first, then the wall.
static func edit(
	plan: Dictionary, target: Vector3i, point: Vector3, tool: String, turn: int
) -> Dictionary:
	var sites := Town.lots(plan)
	var cell := Vector2i(target.x, target.z)
	var shop := Town.venue_at(sites, cell)
	if target.y != 0:
		var other := cell - (Vector2i.RIGHT if target.y == 1 else Vector2i.DOWN)
		if shop >= 0 or Town.venue_at(sites, other) >= 0:
			return plan
	elif shop >= 0:
		var local := cell - Vector2i(sites[shop])
		var key_name := Town.item_key(shop, local.y * 3 + local.x)
		var item := "floor" if tool == "erase" else tool + str(turn % 4)
		if not Town.valid_item(key_name, item):
			return plan
		var revised := plan.duplicate()
		revised[key_name] = item
		return revised if valid(revised) else plan
	var id := target_key(target)
	var next := plan.duplicate()
	if tool == "erase":
		if target.y != 0:
			if plan[id] in ["art", "back"]:
				next[id] = "wall"
			else:
				next.erase(id)
		elif plan.get(id, "floor") == "floor" or plan.get(id) in Outdoor.TOOLS:
			next.erase(id)
		else:
			next[id] = "floor"
	elif tool in EDGES:
		if tool == "art":
			if plan.get(id) != "wall":
				return plan
			next[id] = (
				"art"
				if (point.x >= target.x * 2 if target.y == 1 else point.z >= target.z * 2)
				else "back"
			)
		elif plan.get(id) not in ["art", "back"]:
			next[id] = tool
	elif (tool == "floor" or tool in ["road", "dock"]) and not plan.has(id):
		next[id] = tool
	elif tool == "fence" and not plan.has(id):
		next[id] = "fence" + str(turn % 2)
	elif tool in ITEMS and plan.get(id) == "floor":
		next[id] = tool + str(turn % 4)
	return next if valid(next) else plan
