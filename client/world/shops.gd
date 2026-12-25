## Four small businesses share the house construction and physics system.
## Keep independent roofs so visiting a shop never opens the player's home.
extends RefCounted
const Town = preload("res://world/town.gd")
const Paint = preload("res://world/sculpt.gd")


## Build immutable envelopes from the validated plan. Include all bodies
## under the main building for spawn recovery and collision searches.
static func build(room) -> Array:
	var locale := AppLocalizations.load_locale(OS.get_locale_language())
	var sites := Town.lots(room.plan)
	var result := []
	var pavement := Paint.new()
	pavement.finish = Paint.Finish.PAVING
	var curb_z := Town.WALK_SOUTH - Town.WALK_CURB * .5
	var slab_south := curb_z + .035
	for x in Town.walkway(room.plan, sites):
		var p := Vector3(x + .5, -.061, (Town.WALK_NORTH + slab_south) * .5)
		var slab := Vector3(.99, .062, slab_south - Town.WALK_NORTH)
		pavement.box(p, slab, Color("#cabda6").lightened(.025 * (x % 3)))
		pavement.box(
			Vector3(p.x, p.y, curb_z), Vector3(.99, .085, Town.WALK_CURB), Color("#9eaaa4")
		)
	pavement.bake(room.building)
	for id in sites.size():
		var lot: Vector2i = sites[id]
		var centre := Vector3(lot.x * 2 + 3, 0, lot.y * 2 + 6)
		var cells := Town.shell(room.plan, id, lot)
		var shop := FallbackHome.house(cells, room.kit, false, Vector3.ZERO, room.terrain, true)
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
			if id == 2 and child.get_meta("furnishing", "") == "sofa":
				weight_bench(child)
			if child.is_in_group("cutaway"):
				walls.append(child)
		var roof := preload("res://world/storefront.gd").new().build(shop, id, centre, locale)
		if id == 1:
			Paint.block(shop, centre + Vector3(2.45, .93, .41), Vector3(.92, 1.86, .63))
		if id == 2:
			var mats := Paint.new()
			for x in [-2, 2]:
				mats.box(centre + Vector3(x, .012, -1), Vector3(1.1, .018, 1.78), Color("#366981"))
				for line in 3:
					mats.box(
						centre + Vector3(x, .023, -1.64 + .056 * line),
						Vector3(1.05, .006, .022),
						Color("#a8cbc8")
					)
			mats.bake(shop)
		result.append({"roof": roof, "walls": walls, "entry": prompt, "lot": lot})
	return result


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


## The long bench rotates with the sofa slot and fits its existing blocker.
## Keep the bar on supports, with paired iron plates and a padded seat.
static func weight_bench(base: Node3D):
	for child in base.get_children():
		if child is Node3D:
			child.hide()
	var paint := Paint.new()
	var steel := Color("#9daeb0")
	var black := Color("#293846")
	paint.finish = Paint.Finish.METAL
	for s in [-1, 1]:
		paint.box(Vector3(.55 * s, .06, 0), Vector3(.13, .12, .8), black)
		paint.box(Vector3(.55 * s, .26, 0), Vector3(.11, .42, .11), steel)
		paint.box(Vector3(-.55, .68, s * .30), Vector3(.08, 1.31, .08), steel)
		for i in 2:
			paint.oval(
				Vector3(-.55, 1.25, s * (.39 + .05 * i)), Vector3(.221, .221, .059), black, 12
			)
	paint.box(Vector3(-.55, 1.25, 0), Vector3(.053, .053, .96), steel)
	paint.finish = Paint.Finish.PLAIN
	paint.box(Vector3(-.18, .51, 0), Vector3(1.23, .14, .45), Color("#327796"))
	paint.box(Vector3(.64, .51, 0), Vector3(.34, .14, .45), black)
	paint.bake(base)
