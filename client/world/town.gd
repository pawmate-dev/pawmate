## Fixed six-metre shells on six surveyed lots. Only the lot assignment
## and furniture overrides travel in the revisioned home plan.
extends RefCounted
const IDS = ["restaurant", "market", "gym", "office"]
const CENTRES = [-17, 17, -27, 27, -37, 37]
const DEFAULTS = [
	{0: "table0", 2: "pot0", 3: "sofa1", 5: "table0"},
	{0: "pot0", 2: "table0", 3: "table0", 5: "table0"},
	{0: "pot0", 2: "pot0", 5: "sofa3"},
	{0: "table0", 2: "table0", 3: "sofa1", 5: "pot0"}
]


## First floor cell of a three by three parcel, with the entrance facing south.
static func corner(lot: int) -> Vector2i:
	return Vector2i(int((CENTRES[lot] - 3) / 2), -3)


static func lot_at(cell: Vector2i) -> int:
	for lot in CENTRES.size():
		if Rect2i(corner(lot), Vector2i(3, 4)).has_point(cell):
			return lot
	return -1


## Preserve old construction including the access strip outside the door.
static func available(plan: Dictionary, lot: int) -> bool:
	for x in 3:
		for z in 4:
			var p := corner(lot) + Vector2i(x, z)
			if plan.has("%d,%d,f" % [p.x, p.y]):
				return false
	return true


## Legacy layouts never lose buildings. Skip occupied sites and leave
## any unplaceable shop dormant until a parcel is released.
static func lots(plan: Dictionary) -> Array:
	var result := []
	if plan.has("town"):
		for ch in plan.town:
			result.append(int(ch))
	else:
		for lot in CENTRES.size():
			if available(plan, lot):
				result.append(lot)
			if result.size() == IDS.size():
				break
	return result


static func valid(plan: Dictionary) -> bool:
	var seen := {}
	if plan.has("town"):
		if typeof(plan.town) != TYPE_STRING or plan.town.length() != 4:
			return false
		for ch in plan.town:
			if ch not in "012345" or seen.has(ch) or not available(plan, int(ch)):
				return false
			seen[ch] = true
	return true


static func item_key(id: int, index: int) -> String:
	return "town:%d:%d" % [id, index]


## The centre aisle and entrance must always be free.
static func valid_item(key: String, value: String) -> bool:
	return (
		key.length() == 8
		and key[5] in "0123"
		and key[6] == ":"
		and key[7] in "023568"
		and (
			value == "floor"
			or (
				value.left(-1) in ["bed", "sofa", "table", "pot"]
				and value.right(1) in ["0", "1", "2", "3"]
			)
		)
	)


## Freeze the mapping before changing a parcel. Furniture follows the venue ID.
static func move(plan: Dictionary, id: int, lot: int) -> Dictionary:
	var sites := lots(plan)
	if (
		id < 0
		or id >= sites.size()
		or lot < 0
		or lot >= CENTRES.size()
		or lot in sites
		or not available(plan, lot)
		or sites.size() != 4
	):
		return plan
	sites[id] = lot
	var result := plan.duplicate()
	result["town"] = "".join(sites.map(func(n): return str(n)))
	return result


## Produce ordinary cells for the existing wall, collision and roof builders.
static func shell(plan: Dictionary, id: int, lot: int) -> Dictionary:
	var result := {}
	var start := corner(lot)
	for i in 3:
		for j in 3:
			var index := 3 * j + i
			result["%d,%d,f" % [start.x + i, start.y + j]] = plan.get(
				item_key(id, index), DEFAULTS[id].get(index, "floor")
			)
		result["%d,-3,h" % (start.x + i)] = "window" if i == 1 else "wall"
		result["%d,0,h" % (start.x + i)] = "door" if i == 1 else "window"
		for side in [0, 3]:
			result["%d,%d,v" % [start.x + side, start.y + i]] = "window" if i == 1 else "wall"
	return result
