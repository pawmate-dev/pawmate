## Procedural island and modular furnishings. Optional GLB packs supply named
## replacements in metres, with origins at the floor centre or picture centre.
class_name FallbackHome
extends RefCounted
const Paint = preload("res://world/sculpt.gd")
const Plan = preload("res://world/plan.gd")
const WOOD = Color("#aa6446")
const CREAM = Color("#fff2d6")
const GREEN = Color("#589955")
const ROSE = Color("#f78a78")


## Clone only known parts. A pack never determines room collision or layout.
static func part(pack: Node3D, id: String) -> Node3D:
	if pack:
		var mesh := pack.find_child(id, true, false) as Node3D
		if mesh:
			var copy := mesh.duplicate() as Node3D
			copy.position = Vector3.ZERO
			return copy
	return null


## Two original woodland companions share a foot-level pivot for walking.
static func character(root: Node3D, id: String, p: Vector3, tint: Color, pack: Node3D):
	var body := part(pack, id)
	if not body:
		body = Node3D.new()
		var ink := Paint.new()
		var fur := Color("#995434") if id == "Inviter" else Color("#45435a")
		for side in [-1, 1]:
			ink.oval(Vector3(side * .15, .16, 0), Vector3(.117, .185, .14), fur)
			ink.oval(Vector3(side * .31, .55, 0), Vector3(.108, .17, .12), CREAM)
			ink.oval(Vector3(side * .295, 1.49, 0), Vector3(.15, .224, .13), fur)
			ink.oval(Vector3(side * .145, 1.15, .402), Vector3(.041, .068, .036), Color("#352033"))
		ink.oval(Vector3(0, .56, 0), Vector3(.33, .39, .31), tint)
		ink.oval(Vector3(0, 1.17, 0), Vector3(.49, .465, .44), fur, 12)
		ink.oval(Vector3(0, 1.1, .164), Vector3(.388, .333, .26), CREAM, 12)
		ink.oval(Vector3(0, 1.05, .43), Vector3(.052, .036, .036), fur)
		ink.bake(body)
	body.name = id
	body.position = p
	root.add_child(body)


static func build(pack: Node3D = null) -> Node3D:
	var root := Node3D.new()
	root.name = "Island"
	root.set_meta("island", true)
	preload("res://world/island.gd").new().build(root, pack)
	character(root, "Inviter", Vector3(.55, 0, 2.85), ROSE, pack)
	character(root, "Invitee", Vector3(1.7, 0, 2.85), Color("#6cbfc6"), pack)
	return root


## Furniture footprints stay fixed when a downloaded kit overrides the mesh.
static func furniture(root: Node3D, id: String, p: Vector3, turn: int, pack: Node3D):
	var obj := part(pack, id)
	if not obj:
		obj = Node3D.new()
		var ink := Paint.new()
		match id:
			"bed":
				ink.box(Vector3(0, .26, 0), Vector3(1.46, .52, 1.78), WOOD)
				ink.box(Vector3(0, .59, 0), Vector3(1.45, .22, 1.77), CREAM)
				ink.box(Vector3(0, .69, .29), Vector3(1.48, .2, 1.22), Color("#ffb53f"))
				ink.oval(Vector3(0, .75, -.59), Vector3(.59, .17, .29), Color.WHITE)
			"sofa":
				ink.box(Vector3(0, .36, 0), Vector3(1.76, .56, .91), ROSE)
				ink.box(Vector3(0, .81, -.37), Vector3(1.76, .74, .28), ROSE)
				for s in [-1, 1]:
					ink.box(Vector3(.78 * s, .64, 0), Vector3(.22, .47, 1), ROSE)
					ink.oval(Vector3(.39 * s, .78, -.13), Vector3(.29, .23, .14), CREAM)
			"table":
				ink.box(Vector3(0, .7, 0), Vector3(1.42, .16, 1.1), Color("#df9252"))
				for x in [-.55, .55]:
					for z in [-.4, .4]:
						ink.box(Vector3(x, .32, z), Vector3(.13, .65, .13), WOOD)
				ink.box(Vector3(.25, .81, 0), Vector3(.5, .07, .34), Color("#7abfb0"))
			"pot":
				ink.oval(Vector3(0, .31, 0), Vector3(.38, .42, .38), WOOD)
				for i in 5:
					ink.oval(
						Vector3(.24 * cos(i * 1.26), .86, .24 * sin(i * 1.26)),
						Vector3(.24, .47, .24),
						GREEN.lightened(i * .055)
					)
			"art":
				ink.box(Vector3.ZERO, Vector3(1.18, .91, .08), WOOD)
				ink.box(Vector3(0, 0, .05), Vector3(1, .74, .04), CREAM)
				ink.oval(Vector3(.15, .09, .08), Vector3(.22, .22, .035), ROSE)
				ink.oval(Vector3(-.15, -.18, .085), Vector3(.44, .17, .04), GREEN)
		ink.bake(obj)
	obj.rotation.y += turn * PI / 2
	obj.position = p
	root.add_child(obj)
	if id != "art":
		obj.set_meta("furnishing", id)
		var size: Vector3 = {
			"bed": Vector3(1.46, .9, 1.78),
			"sofa": Vector3(1.76, 1, .96),
			"pot": Vector3(.75, 1, .75),
			"table": Vector3(1.42, .8, 1.1)
		}[id]
		Paint.block(
			root, p + Vector3.UP * .5, size if turn % 2 == 0 else Vector3(size.z, size.y, size.x)
		)


## Each edge owns one blocker except doors, where two jambs leave a 1.36 m
## passage. Shrinking the visual group never changes physics.
static func wall(
	root: Node3D, p: Vector3, vertical: bool, kind: String, pack: Node3D, bedside := 0
):
	var node := Node3D.new()
	root.add_child(node)
	node.position = p
	node.rotation.y = PI / 2 if vertical else 0
	node.add_to_group("cutaway")
	var ink := Paint.new()
	if kind == "wall" or kind in ["art", "back"]:
		ink.box(Vector3.UP * 1.1, Vector3(2, 2.2, .14), CREAM)
		if kind != "wall":
			furniture(
				node,
				"art",
				Vector3(0, 1.27, .096 if kind == "art" else -.096),
				0 if kind == "art" else 2,
				pack
			)
	else:
		for side in [-1, 1]:
			ink.box(Vector3(side * .84, 1.1, 0), Vector3(.32, 2.2, .16), CREAM)
			ink.box(Vector3(side * .69, .98, 0), Vector3(.09, 1.96, .2), WOOD)
			if kind == "door":
				Paint.block(
					root,
					p + node.basis.x * side * .84 + Vector3.UP,
					Vector3(.18, 2, .33) if vertical else Vector3(.33, 2, .18)
				)

		if kind == "window":
			ink.box(Vector3.UP * .39, Vector3(1.39, .78, .14), CREAM)
			ink.box(Vector3.UP * .8, Vector3(1.52, .1, .31), WOOD)
			ink.box(Vector3.UP * 1.48, Vector3(.07, 1.36, .1), WOOD)
			ink.box(Vector3.UP * 1.55, Vector3(1.4, .063, .1), WOOD)
			ink.box(Vector3.UP * 2.07, Vector3(1.46, .16, .19), WOOD)
	# Preserve readable openings even from directly overhead.
	if kind == "door":
		for side in [-1, 1]:
			ink.box(Vector3(.84 * side, 2.22, 0), Vector3(.34, .09, .24), WOOD)
	elif kind == "window":
		ink.box(Vector3.UP * 2.22, Vector3(2, .09, .26), WOOD)
		for side in [-1, 1]:
			ink.box(Vector3(.36 * side, 2.29, 0), Vector3(.62, .08, .2), Color("#81bccf"))
	else:
		ink.box(Vector3.UP * 2.22, Vector3(2, .09, .2), Color("#b76941"))
		if kind in ["art", "back"]:
			ink.box(Vector3(0, 2.3, .18 if kind == "art" else -.18), Vector3(1, .08, .21), ROSE)
	if bedside:
		hang_calendar(node, bedside)
	ink.bake(node)
	# Cutaways scale the visible group only. Share meshes with an unscaled
	# shadow-only sibling, including frames and wall-mounted decorations.
	var caster := Node3D.new()
	root.add_child(caster)
	caster.transform = node.transform
	caster.add_to_group("wall_shadow")
	for obj in node.find_children("*", "MeshInstance3D", true, false):
		var shadow := MeshInstance3D.new()
		shadow.mesh = obj.mesh
		var current: Node3D = obj
		while current != node:
			shadow.transform = current.transform * shadow.transform
			current = current.get_parent()
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		caster.add_child(shadow)
	if kind != "door":
		Paint.block(root, p + Vector3.UP, Vector3(.16, 2, 2) if vertical else Vector3(2, 2, .16))


## Rebuild the small editable portion only. Island and avatars stay mounted.
static func house(
	plan: Dictionary, pack: Node3D, editing: bool, origin: Vector3, terrain
) -> Node3D:
	var root := Node3D.new()
	var ink := Paint.new()
	if editing:
		# Dotted reach boundary and a raised marker for the hidden avatar.
		ink.oval(origin + Vector3.UP * .08, Vector3(.23, .08, .23), PawmateColors.ROSE)
		for step in 80:
			var angle := TAU * step / 80
			var dot := origin + Vector3(cos(angle), 0, sin(angle)) * Plan.BUILD_RADIUS
			dot.y = terrain.ground(dot).y
			ink.oval(dot + Vector3.UP * .055, Vector3(.085, .04, .085), PawmateColors.PAPER, 8)
		Plan.Outdoor.grid(ink, origin, terrain)
	var calendars := {}
	for id in plan:
		if not id.contains(","):
			continue
		var fields: PackedStringArray = id.split(",")
		var p := Vector3(int(fields[0]) * 2, 0, int(fields[1]) * 2)
		var kind: String = plan[id]
		var cell := Vector2i(int(fields[0]), int(fields[1]))
		if fields[2] != "f" and not Plan.indoor_cell(plan, Plan.key(cell.x, cell.y)):
			cell -= Vector2i.RIGHT if fields[2] == "v" else Vector2i.DOWN
		p.y = terrain.footing(cell)
		if fields[2] == "f":
			p += Vector3(1, 0, 1)
			if p.y > .04 and kind not in ["fence0", "fence1"]:
				ink.box(p - Vector3.UP * (p.y * .5 + .09), Vector3(2, p.y, 2), Color("#997858"))
			if kind in Plan.Outdoor.TOOLS:
				Plan.Outdoor.draw(root, ink, p, kind)
				continue
			for i in 5:
				ink.box(
					p + Vector3(0, -.08, (i - 2) * .4),
					Vector3(1.985, .16, .388),
					Color("#f7c483").lightened(.06 * (i % 3))
				)
			if kind != "floor":
				furniture(root, kind.left(-1), p, int(kind.right(1)), pack)
		else:
			var vertical := fields[2] == "v"
			var side := 0
			if kind == "wall":
				var offset := Vector2i.RIGHT if vertical else Vector2i.DOWN
				for signum in [1, -1]:
					var bed := Vector2i(int(fields[0]), int(fields[1]))
					if signum < 0:
						bed -= offset
					if str(plan.get(Plan.key(bed.x, bed.y), "")).begins_with("bed"):
						if not calendars.has(bed):
							calendars[bed] = true
							side = signum
							break
			wall(
				root, p + (Vector3.BACK if vertical else Vector3.RIGHT), vertical, kind, pack, side
			)
	ink.bake(root)
	preload("res://world/roof.gd").build(root, plan, terrain)
	return root


## The pivot stays on the floor for range checks. Only the visible wall
## owns the target so shadow copies never open a second calendar.
static func hang_calendar(wall_node: Node3D, side: int):
	var anchor := Node3D.new()
	anchor.name = "BedCalendar"
	anchor.position = Vector3(-.49, 0, .13 * side)
	anchor.rotation.y = PI if side < 0 else 0.0
	wall_node.add_child(anchor)
	var ink := Paint.new()
	ink.box(Vector3(0, 1.43, 0), Vector3(.82, .84, .09), WOOD)
	ink.box(Vector3(0, 1.43, .05), Vector3(.78, .8, .05), CREAM)
	ink.box(Vector3(0, 1.74, .08), Vector3(.8, .2, .06), ROSE)
	for x in [-.22, .22]:
		ink.oval(Vector3(x, 1.84, .1), Vector3(.045, .1, .04), WOOD)
	for row in 3:
		for col in 4:
			var marked := row == 1 and col == 2
			ink.oval(
				Vector3((col - 1.5) * .17, 1.52 - row * .17, .085),
				Vector3(.06, .06, .018) if marked else Vector3(.035, .035, .014),
				ROSE if marked else WOOD
			)
	ink.bake(anchor)
