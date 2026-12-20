## Clay-tiled roofs follow occupied cells. A rectangular run gets a pitched
## roof with a ridge, layered eaves and a small round attic light.
extends RefCounted
const Plan = preload("res://world/plan.gd")
const Paint = preload("res://world/sculpt.gd")
const TILE = Color("#cb7059")
const EDGE = Color("#995642")
const PLASTER = Color("#f8deb7")
const SILL = 2.26


## Cover matching horizontal runs in successive rows. Never bridge missing
## tiles, courtyards or the space between disconnected buildings.
static func build(root: Node3D, plan: Dictionary, terrain) -> MeshInstance3D:
	var surface := Paint.new()
	var cells := {}
	for id in plan:
		if id.ends_with(",f") and Plan.indoor_cell(plan, id):
			var parts = id.split(",")
			var cell := Vector2i(int(parts[0]), int(parts[1]))
			cells[cell] = terrain.footing(cell)
	var ordered = cells.keys()
	ordered.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	for start in ordered:
		if not cells.has(start):
			continue
		var height: float = cells[start]
		var w := 1
		while cells.get(start + Vector2i(w, 0)) == height:
			w += 1
		var d := 0
		while full_row(cells, start + Vector2i(0, d), w, height):
			for i in w:
				cells.erase(start + Vector2i(i, d))
			d += 1
		var center := Vector3(start.x * 2 + w, SILL + height, start.y * 2 + d)
		section(surface, center, w, d)
	var roof := surface.bake(root)
	roof.name = "Roof"
	# The open interior gets daylight from above. Full-height wall casters
	# provide the same sunlight and shade in both views.
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return roof


static func full_row(cells: Dictionary, start: Vector2i, width: int, height: float) -> bool:
	for i in width:
		if cells.get(start + Vector2i(i, 0)) != height:
			return false
	return true


## Both slopes overlap the ridge. The lip beneath each course gives a warm
## edge without textures or a separate draw call per tile.
static func section(ink: Paint, c: Vector3, w: int, d: int):
	var height := .53 + w * .39
	var up := Vector3.UP
	var ridge := c + up * height
	var depth := Vector3.BACK * (d + .2)
	var width := Vector3.RIGHT * (w + .18)
	var courses := w * 2 + 1
	for side in [-1, 1]:
		var edge: Vector3 = c + width * side
		var along: Vector3 = depth * side
		for i in courses:
			var a := ridge.lerp(edge, float(i) / courses)
			var b := ridge.lerp(edge, float(i + 1) / courses)
			var offset := up * .068
			ink.quad(
				a - along,
				b - along + offset,
				b + along + offset,
				a + along,
				TILE.lightened(.022 * (i % 2))
			)
			ink.quad(b - along + offset, b - along, b + along, b + along + offset, EDGE)
			for end in [-1, 1]:
				var z: Vector3 = along * end
				var l := a + z
				var r := b + z + offset
				if end > 0:
					ink.quad(l, r, r - up * .115, l - up * .115, EDGE)
				else:
					ink.quad(r, l, l - up * .115, r - up * .115, EDGE)
		ink.box(edge - up * .046, Vector3(.15, .16, depth.z * 2), EDGE)
		var front: Vector3 = Vector3.BACK * side * (d + .055)
		ink.tri(c + front + width * side, c + front - width * side, ridge + front, PLASTER)
		if w >= 2:
			var p := c + front + up * (height * .38)
			ink.oval(p, Vector3(.36, .36, .072), EDGE, 20)
			ink.oval(p + Vector3.BACK * .046 * side, Vector3(.28, .28, .063), Color("#87b7c3"), 20)
			ink.box(p + Vector3.BACK * .12 * side, Vector3(.055, .58, .044), PLASTER)
			ink.box(p + Vector3.BACK * .12 * side, Vector3(.58, .055, .044), PLASTER)
	ink.box(ridge, Vector3(.26, .19, 2 * depth.z + .12), TILE.lightened(.14))
	if w >= 3 and d >= 2:
		var base := c + Vector3(w * .5, height * .72, -d * .45)
		ink.box(base, Vector3(.66, 1.42, .67), PLASTER)
		ink.box(base + up * .72, Vector3(.8, .18, .81), EDGE)
		ink.box(base + up * .82, Vector3(.56, .03, .57), Color("#74483b"))
