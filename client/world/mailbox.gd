## The first landmark is outside the editable plot, within reach of the
## guest spawn. The flag and cream letter identify the mailbox from above.
extends RefCounted
const Paint = preload("res://world/sculpt.gd")
const POSITION = Vector3(-1.48, 0, 6.48)


static func build(root: Node3D) -> Node3D:
	var item := Node3D.new()
	item.name = "Mailbox"
	item.position = POSITION
	item.rotation.y = .38
	root.add_child(item)
	var red := Color("#c6523f")
	var cream := Color("#fff1cc")
	var post := Color("#745746")
	var clay := Paint.new()
	clay.box(Vector3(0, .44, 0), Vector3(.19, 1.12, .21), post)
	clay.box(Vector3(0, .91, 0), Vector3(1.01, .13, .87), post)
	clay.box(Vector3(0, 1.19, 0), Vector3(.94, .48, .8), red)
	clay.finish = Paint.Finish.METAL
	clay.box(Vector3(0, 1.47, 0), Vector3(.95, .15, .8), red)
	clay.box(Vector3(0, 1.56, 0), Vector3(1.03, .07, .91), Color("#884539"))
	clay.box(Vector3(0, 1.61, 0), Vector3(1.05, .038, .93), Color("#df6950"))
	clay.box(Vector3(0, 1.41, .47), Vector3(.82, .044, .19), Color("#913e38"))
	for side in [-1, 1]:
		clay.box(Vector3(side * .425, 1.22, .41), Vector3(.023, .46, .032), Color("#f1976f"))
		clay.box(Vector3(.48, 1.18, side * .21), Vector3(.04, .09, .073), Color("#e9b65f"))
	clay.box(Vector3(0, 1.32, .42), Vector3(.73, .095, .05), Color("#763c32"))
	clay.box(Vector3(0, 1.242, .495), Vector3(.58, .177, .072), cream)
	clay.oval(Vector3(0, 1.25, .54), Vector3(.066, .062, .035), red)
	clay.box(Vector3(.5, 1.56, 0), Vector3(.05, .69, .055), post)
	clay.box(Vector3(.62, 1.81, 0), Vector3(.28, .19, .08), Color("#ffbf45"))
	clay.bake(item)
	Paint.block(root, POSITION + Vector3.UP * .72, Vector3(.89, 1.55, .71))
	return item
