## Four small businesses share the house construction and physics system.
## Keep independent roofs so visiting a shop never opens the player's home.
extends RefCounted
const Town = preload("res://world/town.gd")
const Paint = preload("res://world/sculpt.gd")
const TILES = [Color("#ad6654"), Color("#56867b"), Color("#536883"), Color("#767778")]
const PIGMENTS = [Color("#bf5741"), Color("#408368"), Color("#366981"), Color("#916b50")]


## Build immutable envelopes from the validated plan. Include all bodies
## under the main building for spawn recovery and collision searches.
static func build(room) -> Array:
	var locale := AppLocalizations.load_locale(OS.get_locale_language())
	var sites := Town.lots(room.plan)
	var result := []
	var pavement := Paint.new()
	for x in range(-41, 41):
		if (
			Town.venue_at(sites, Vector2i(floori(x / 2.), 1)) >= 0
			or absi(x) < 5
			or room.plan.has("%d,1,f" % floori(x / 2.))
		):
			continue
		var p := Vector3(x + .5, -.061, 3)
		pavement.box(p, Vector3(.99, .062, 2.75), Color("#cabda6").lightened(.025 * (x % 3)))
		pavement.box(p + Vector3.BACK * 1.34, Vector3(.99, .085, .14), Color("#9eaaa4"))
	pavement.bake(room.building)
	for id in sites.size():
		var lot: Vector2i = sites[id]
		var centre := Vector3(lot.x * 2 + 3, 0, lot.y * 2 + 6)
		var cells := Town.shell(room.plan, id, lot)
		var shop := FallbackHome.house(
			cells, room.kit, false, Vector3.ZERO, room.terrain, TILES[id], id == 1
		)
		shop.name = Town.IDS[id]
		room.building.add_child(shop)
		var prompt := Node3D.new()
		prompt.name = "Entrance"
		prompt.position = centre
		shop.add_child(prompt)
		var walls := []
		for child in shop.get_children():
			if child.get_meta("furnishing", "") == "table":
				counter(child, id)
			if child.is_in_group("cutaway"):
				walls.append(child)
		var roof: Node3D
		if id == 1:
			roof = preload("res://world/storefront.gd").new().build(shop, id, centre, locale)
			Paint.block(shop, centre + Vector3(2.45, .93, .41), Vector3(.92, 1.86, .63))
		else:
			roof = shop.get_node("Roof")
			front(roof, id, centre)
		if id == 2:
			var mats := Paint.new()
			for x in [-2, 2]:
				mats.box(centre + Vector3(x, .012, -1), Vector3(1.1, .018, 1.78), PIGMENTS[id])
				for line in 3:
					mats.box(
						centre + Vector3(x, .023, -1.64 + .056 * line),
						Vector3(1.05, .006, .022),
						Color("#a8cbc8")
					)
			mats.bake(shop)
		result.append({"roof": roof, "walls": walls, "entry": prompt, "lot": lot})
	return result


## District landmarks use fabric awnings, lamps and product silhouettes.
## Mount overhead details on the roof so they clear the interior editor.
static func front(roof: Node3D, id: int, centre: Vector3):
	var ink := Paint.new()
	var tint: Color = PIGMENTS[id]
	var paper := Color("#fff1ce")
	var p := centre + Vector3(0, 2.22, .14)
	for j in 15:
		var a := p + Vector3((j - 7) * .39, 0, 0)
		var b := a + Vector3(0, -.28, .93)
		var u := Vector3.RIGHT * .198
		var cloth := paper if id == 1 and j % 2 else tint.lightened(.05 * (j % 2))
		ink.quad(a - u, a + u, b + u, b - u, cloth)
		ink.box(b - Vector3.UP * .08, Vector3(.39, .17, .045), cloth)
	for side in [-1, 1]:
		var at := p + Vector3(1.23 * side, -.66, .68)
		match id:
			0:
				ink.finish = Paint.Finish.LAMP
				ink.oval(at, Vector3(.19, .31, .19), tint, 12)
				ink.finish = Paint.Finish.PLAIN
				for end in [-1, 1]:
					ink.box(at + Vector3.UP * end * .28, Vector3(.19, .07, .19), Color("#473f36"))
			1:
				ink.box(at, Vector3(.17, .62, .045), paper)
				ink.box(at + Vector3.UP * .21, Vector3(.17, .08, .06), tint)
			2:
				ink.box(at, Vector3(.86, .065, .07), paper)
				for end in [-1, 1]:
					ink.box(at + Vector3.RIGHT * .31 * end, Vector3(.16, .36, .19), tint)
			3:
				ink.box(at, Vector3(.57, .42, .09), tint)
				ink.box(at + Vector3.UP * .23, Vector3(.2, .11, .065), paper)
				ink.box(at + Vector3.BACK * .05, Vector3(.52, .04, .05), paper)
	ink.bake(roof)


## The entrance apron is outside. Reduce only foreground walls inside.
static func reveal(shops: Array, cell: Vector2i, room) -> bool:
	var indoors := false
	for shop in shops:
		var inside := Rect2i(shop.lot, Vector2i(3, 3)).has_point(cell)
		indoors = indoors or inside
		shop.roof.visible = not inside and not room.editing
		for wall in shop.walls:
			var n: Vector3 = wall.basis.z
			var front: bool = (
				(wall.position - room.player.position).dot(n) * room.camera.basis.z.dot(n) > .01
			)
			wall.scale.y = .22 if room.editing or (inside and front) else 1.
	return indoors


## Fit accessories behind the two mugs. Parent them to each actual table,
## so a rotation, replacement or removal also changes the props.
static func counter(table: Node3D, id: int):
	var paint := Paint.new()
	var p := Vector3(.19, .804, -.35)
	var dark := Color("#314a51")
	match id:
		0:
			for x in 2:
				var bowl := p + Vector3(.38 * x - .17, .082, 0)
				paint.oval(bowl, Vector3(.158, .09, .158), Color("#94452c"), 10)
				paint.oval(
					bowl + Vector3.UP * .055, Vector3(.135, .064, .135), Color("#f8f3da"), 10
				)
		1:
			# Reuse the editable table footprint as a double-sided grocery fixture.
			for child in table.get_children():
				if child is Node3D:
					child.hide()
			var stock := [
				Color("#d65c41"),
				Color("#ecb94f"),
				Color("#559780"),
				Color("#98c9d2"),
				Color("#fff2cb")
			]
			paint.box(Vector3(0, .74, 0), Vector3(1.4, 1.46, .095), dark)
			for row in 4:
				var shelf := Vector3.UP * (.14 + row * .36)
				paint.box(shelf, Vector3(1.42, .077, 1.02), Color("#f0e5d1"))
				for side in [-1, 1]:
					for col in 7:
						var product := shelf + Vector3((col - 3) * .192, .17, side * .32)
						paint.box(
							product,
							Vector3(.162, .26 - .04 * (col % 2), .28),
							stock[(row + int(col / 2)) % 5]
						)
						paint.box(
							product + Vector3(0, .028, .14 * side),
							Vector3(.12, .048, .012),
							Color.WHITE
						)

		3:
			paint.box(p + Vector3.UP * .035, Vector3(.35, .055, .23), dark)
			paint.box(p + Vector3.UP * .21, Vector3(.075, .34, .07), dark)
			paint.box(p + Vector3.UP * .54, Vector3(.81, .51, .062), dark)
			paint.box(p + Vector3(0, .54, .034), Vector3(.74, .43, .018), Color("#99c3ce"))
	if paint.count:
		paint.bake(table)
