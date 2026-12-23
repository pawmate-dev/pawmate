## Slate-blue roofs follow occupied cells. A rectangular run gets a pitched
## roof with a ridge, layered eaves and a louvred attic vent.
extends RefCounted
const Plan = preload("res://world/plan.gd")
const Paint = preload("res://world/sculpt.gd")
const TILE = Color("#66899a")
const EDGE = Color("#435f6b")
const PLASTER = Color("#eee9d2")
const SILL = 2.26


## Cover matching horizontal runs in successive rows. Never bridge missing
## tiles, courtyards or the space between disconnected buildings.
static func build(root: Node3D, plan: Dictionary, terrain, tile := TILE) -> MeshInstance3D:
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
		section(surface, center, w, d, tile)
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
static func section(ink: Paint, c: Vector3, w: int, d: int, tile: Color):
	var height := .53 + w * .32
	var up := Vector3.UP
	var ridge := c + up * height
	var depth := Vector3.BACK * (d + .43)
	var width := Vector3.RIGHT * (w + .41)
	var courses := w * 3 + 1
	for side in [-1, 1]:
		var edge: Vector3 = c + width * side
		var along: Vector3 = depth * side
		for i in courses:
			var a := ridge.lerp(edge, float(i) / courses)
			var b := ridge.lerp(edge, float(i + 1) / courses)
			var offset := up * .029
			# Align the raised ribs down the slope. A continuous dark
			# underlay fills the seams even on narrow editable extensions.
			ink.quad(a - along, b - along + offset, b + along + offset, a + along, EDGE)
			var tiles := 6 * d + 3
			for j in tiles:
				var start := float(j) / tiles
				var left := along * (2 * maxf(0, start) - 1) + up * .012
				var right := along * (2 * minf(1, start + 1. / tiles) - 1) + up * .012
				var seam := along.normalized() * .009
				var glaze := tile.lightened(.02 * ((j * 7 + i * 3 + i * j) % 5))
				ink.quad(
					a + left + seam, b + left + offset + seam, b + right + offset, a + right, glaze
				)
				ink.quad(
					b + left + offset + seam, b + left + offset, a + left, a + left + seam, EDGE
				)
				# Raised seams catch the sky on one face, shade on the other.
				var rib := along.normalized() * .045
				var crest := rib * .48 + up * .021
				ink.quad(
					a + left,
					b + left + offset,
					b + left + offset + crest,
					a + left + crest,
					glaze.lightened(.14)
				)
				ink.quad(
					a + left + crest,
					b + left + offset + crest,
					b + left + offset + rib,
					a + left + rib,
					EDGE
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
		ink.box(c + front + up * .04, Vector3(2 * w, .12, .16), EDGE)
		if w >= 2:
			for x in [-1, 1]:
				ink.box(
					c + front + Vector3(x * w * .43, height * .29, 0),
					Vector3(.092, height * .55, .092),
					EDGE
				)
			var p := c + front + up * (height * .38)
			ink.box(p, Vector3(.96, .5, .15), EDGE)
			for slat in 5:
				ink.box(
					p + Vector3(0, slat * .085 - .16, side * .09),
					Vector3(.85, .041, .08),
					tile.lightened(.33)
				)
		var gutter := edge - up * .145
		ink.box(gutter, Vector3(.16, .095, 2 * depth.z), tile.lightened(.24))
		for j in 2 * d:
			ink.box(gutter + Vector3.BACK * (j - d + .5), Vector3(.18, .13, .064), EDGE)
		ink.finish = Paint.Finish.DRIP
		for j in 2 * d:
			ink.box(
				gutter + Vector3(0, -.09, j - d + .5), Vector3(.016, .072, .016), Color("#d5edeb")
			)
		ink.finish = Paint.Finish.PLAIN
	ink.box(ridge, Vector3(.26, .19, 2 * depth.z + .12), EDGE)
	for j in 4 * d + 2:
		ink.box(
			ridge + Vector3(0, .05, (j - 2 * d - .5) * .5),
			Vector3(.28, .16, .478),
			tile.lightened(.17)
		)
	if w >= 3 and d >= 2:
		var base := c + Vector3(w * .56, height * .48, -d * .52)
		ink.box(base + up * .12, Vector3(.43, .37, .45), EDGE)
		ink.box(base + up * 1.23, Vector3(.049, 2.38, .049), EDGE)
		ink.box(base + up * 2.26, Vector3(1.26, .032, .032), EDGE)
		for i in 6:
			ink.box(
				base + Vector3(.22 * i - .55, 2.29, 0), Vector3(.026, .027, .72 - .084 * i), EDGE
			)
