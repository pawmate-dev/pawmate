## Four small businesses share the house construction and physics system.
## Keep independent roofs so visiting a shop never opens the player's home.
extends RefCounted
const Town = preload("res://world/town.gd")
const Paint = preload("res://world/sculpt.gd")
const PIGMENTS = [Color("#bf5741"), Color("#408368"), Color("#366981"), Color("#916b50")]


## Build immutable envelopes from the validated plan. Include all bodies
## under the main building for spawn recovery and collision searches.
static func build(room) -> Array:
	var sites := Town.lots(room.plan)
	var result := []
	var pavement := Paint.new()
	for x in range(-41, 41):
		if absi(x) < 5:
			continue
		var p := Vector3(x + .5, -.061, 3)
		pavement.box(p, Vector3(.99, .062, 2.75), Color("#cabda6").lightened(.025 * (x % 3)))
		pavement.box(p + Vector3.BACK * 1.34, Vector3(.99, .085, .14), Color("#9eaaa4"))
	pavement.bake(room.building)
	for id in sites.size():
		var lot: int = sites[id]
		var centre := Vector3(Town.CENTRES[lot], 0, 0)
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
			if child.is_in_group("cutaway"):
				walls.append(child)
		var roof := shop.get_node("Roof")
		front(roof, id, centre)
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
		var inside := Rect2i(Town.corner(shop.lot), Vector2i(3, 3)).has_point(cell)
		indoors = indoors or inside
		shop.roof.visible = not inside and not room.editing
		for wall in shop.walls:
			var n: Vector3 = wall.basis.z
			var front: bool = (
				(wall.position - room.player.position).dot(n) * room.camera.basis.z.dot(n) > .01
			)
			wall.scale.y = .22 if room.editing or (inside and front) else 1.
	return indoors
