## Fixed six-metre shells on the coastal terrace. Only the NW cell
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

const AREA = Rect2i(-20, -8, 40, 12)
const SIZE = Vector2i(3, 4)
const START = [Vector2i(-6, -3), Vector2i(3, -3), Vector2i(-10, -3), Vector2i(7, -3)]
const WALK_SOUTH := 4.41
const WALK_NORTH := 1.625
const WALK_CURB := .14


## The same metre-wide columns carry the stone paving and its winter cover.
## The house now aligns with the shop fronts at z = 0, so its frontage joins
## the shared street; only plan cells actually occupying the paving row cut it.
static func walkway(plan: Dictionary, sites: Array) -> Dictionary:
	var columns := {}
	for x in range(-41, 41):
		var cell := Vector2i(floori(x / 2.), 1)
		if venue_at(sites, cell) < 0 and not plan.has("%d,1,f" % cell.x):
			columns[x] = true
	return columns


## The fourth row is reserved for the approach. Never cover the mailbox.
static func available(plan: Dictionary, corner: Vector2i, others: Array) -> bool:
	var rect := Rect2i(corner, SIZE)
	if not AREA.encloses(rect) or rect.has_point(Vector2i(-1, 3)):
		return false
	for other in others:
		if rect.intersects(Rect2i(other, SIZE)):
			return false
	for x in SIZE.x:
		for z in SIZE.y:
			if plan.has("%d,%d,f" % [corner.x + x, corner.y + z]):
				return false
	return true


## Starting positions form a close street. On old maps keep pre-existing
## player builds intact by looking for other clear parcels on the terrace.
static func lots(plan: Dictionary) -> Array:
	var sites := []
	if plan.has("town"):
		var encoded = plan.town
		if not encoded is String or encoded.length() > 27:
			return []
		if encoded.length() == 4:
			for ch in encoded:
				if ch not in "012345":
					return []
				sites.append(Vector2i(int((CENTRES[int(ch)] - 3) / 2), -3))
		else:
			for pair in encoded.split(";"):
				var coords: PackedStringArray = pair.split(",")
				if coords.size() != 2:
					return []
				var x := int(coords[0])
				var z := int(coords[1])
				if pair != "%d,%d" % [x, z] or x < -20 or x > 17 or z < -8 or z > 0:
					return []
				sites.append(Vector2i(x, z))
		return sites
	for cell in START:
		if available(plan, cell, sites):
			sites.append(cell)
	if sites.size() < 4:
		for z in range(-8, 1):
			for x in range(-20, 18):
				var cell := Vector2i(x, z)
				if available(plan, cell, sites):
					sites.append(cell)
				if sites.size() == 4:
					return sites
	return sites


## Keep the same validation boundary as the Go service.
static func valid(plan: Dictionary) -> bool:
	if not plan.has("town"):
		return true
	var sites := lots(plan)
	if sites.size() != 4:
		return false
	var seen := []
	for cell in sites:
		if not available(plan, cell, seen):
			return false
		seen.append(cell)
	return true


static func venue_at(sites: Array, cell: Vector2i) -> int:
	for i in sites.size():
		if Rect2i(sites[i], SIZE).has_point(cell):
			return i
	return -1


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
static func move(plan: Dictionary, id: int, cell: Vector2i) -> Dictionary:
	var sites := lots(plan)
	if sites.size() != 4 or id < 0 or id >= 4 or cell == sites[id]:
		return plan
	sites[id] = cell
	var result := plan.duplicate()
	result["town"] = ";".join(sites.map(func(c): return "%d,%d" % [c.x, c.y]))
	return result if valid(result) else plan


## Produce ordinary cells for the existing wall, collision and roof builders.
static func shell(plan: Dictionary, id: int, start: Vector2i) -> Dictionary:
	var result := {}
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
