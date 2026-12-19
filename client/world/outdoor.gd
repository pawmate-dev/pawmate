## The landing, entrance trail and garden rails share the house revision.
## Missing overrides mean the original island, including on older saves.
extends RefCounted

const Paint = preload("res://world/sculpt.gd")
const WOOD = Color("#ac6444")
const TOOLS = ["road", "fence", "dock"]
const SECTIONS = 4
const START = 13.44
const STEP = 1.36


## Deck length is a prefix, never detached planks floating offshore.
static func length_in_sections(plan: Dictionary) -> int:
	return int(plan.get("dock", str(SECTIONS)))


static func deck_end(plan: Dictionary) -> float:
	return START + STEP * length_in_sections(plan) - .24


## Only sparse deviations from the starter layout are serialized. Keep the
## vocabulary identical to the Go validator before using values as indices.
static func valid(id: String, value: String) -> bool:
	if id == "dock":
		return value in ["0", "1", "2", "3"]
	return (
		value == "off"
		and (
			id in ["road0", "road1", "road2", "road3", "road4"]
			or id in ["fence0", "fence1", "fence2", "fence3", "fence4", "fence5"]
		)
	)


## Use the same footprint for picking, distance tests and placement markers.
static func slots() -> Array:
	var result := []
	for i in 5:
		var center := Vector2(cos((i * 8 + 4) * .091) * .55 + .45, 5 + i * 2)
		result.append(["road", i, center, Vector2(1.16, 1)])
	for i in 6:
		var x: float = (2.3 + (i % 3 + .5) * 1.25) * (-1 if i < 3 else 1)
		result.append(["fence", i, Vector2(x, 6.8), Vector2(.625, .55)])
	for i in SECTIONS:
		result.append(["dock", i, Vector2(0, START + STEP * (i + .5)), Vector2(1.21, STEP * .5)])
	return result


static func present(plan: Dictionary, slot: Array) -> bool:
	if slot[0] == "dock":
		return slot[1] < length_in_sections(plan)
	return not plan.has(slot[0] + str(slot[1]))


## Check the deck first at the point where the last road section meets it.
static func pick(point: Vector3, tool: String) -> Array:
	var all := slots()
	all.reverse()
	for slot in all:
		if tool != slot[0] and tool != "erase":
			continue
		var offset: Vector2 = (Vector2(point.x, point.z) - slot[2]).abs()
		if offset.x <= slot[3].x and offset.y <= slot[3].y:
			return slot
	return []


## The dock can only grow or shrink one section at the shore-connected end.
static func edit(plan: Dictionary, slot: Array, erase: bool) -> Dictionary:
	if present(plan, slot) != erase:
		return plan
	var next := plan.duplicate()
	if slot[0] == "dock":
		var count := length_in_sections(plan)
		if slot[1] != count - int(erase):
			return plan
		count += -1 if erase else 1
		if count == SECTIONS:
			next.erase("dock")
		else:
			next["dock"] = str(count)
	else:
		var id: String = slot[0] + str(slot[1])
		if erase:
			next[id] = "off"
		else:
			next.erase(id)
	return next


## Rebuild rails and their physics together. Shared posts appear exactly once.
static func build(root: Node3D, ink, plan: Dictionary, trail: Array, editing: bool):
	var posts := {}
	for slot in slots():
		var center := Vector3(slot[2].x, 0, slot[2].y)
		var enabled := present(plan, slot)
		if editing:
			var h := .96 if slot[0] == "fence" and enabled else .05
			var marker := center + Vector3.UP * h
			ink.box(marker, Vector3(.36, .04, .09), PawmateColors.PAPER)
			if not enabled:
				ink.box(marker, Vector3(.09, .04, .36), PawmateColors.PAPER)
		if not enabled:
			continue
		if slot[0] == "road":
			for quad in trail[slot[1]]:
				ink.quad(quad[0], quad[1], quad[2], quad[3], Color("#ce9360"))
		elif slot[0] == "fence":
			for side in [-1, 1]:
				var post: Vector3 = center + Vector3.RIGHT * side * .625
				posts[roundi(post.x * 100)] = post
			for y in [.28, .76]:
				ink.box(center + Vector3.UP * y, Vector3(1.25, .15, .12), Color("#d38b59"))
			Paint.block(root, center + Vector3.UP * .5, Vector3(1.43, 1, .18))
	for post in posts.values():
		ink.box(post + Vector3.UP * .47, Vector3(.2, 1.14, .2), WOOD)
		ink.box(post + Vector3.UP * 1.05, Vector3(.21, .05, .21), Color("#ffc083"))
	var count := length_in_sections(plan)
	for i in count * 4:
		ink.box(
			Vector3(0, -.12, 13.6 + i * .34),
			Vector3(2.42, .22, .315),
			Color("#b87950").lightened(.035 * (i % 3))
		)
	if count == 0:
		return
	var supports := [14., deck_end(plan) - .14]
	if count == 4:
		supports.insert(1, 16.4)
	for side in [-1, 1]:
		for z in supports:
			var p := Vector3(1.12 * side, 0, z)
			ink.box(p, Vector3(.24, 1.55, .24), WOOD)
			ink.box(p + Vector3.UP * .76, Vector3(.26, .07, .26), Color("#f3b674"))
			Paint.block(root, p, Vector3(.24, 1.55, .24))
