## Street elevations in metres relative to the centre of each entrance.
## A single cutaway hides the front glazing and roof together on entry.
extends RefCounted
const Paint = preload("res://world/sculpt.gd")
const PAPER = Color("#fff5da")
const FRAME = Color("#304956")
const SAGE = Color("#167b62")
const CITRUS = Color("#f39232")
const KEYS = ["signDiner", "signMarket", "signGym", "signOffice"]
var ink := Paint.new()
var shell := Node3D.new()


## Keep the front wall shadow when the camera looks into the shop.
func build(parent: Node3D, id: int, at: Vector3, locale: AppLocalizations) -> Node3D:
	shell.name = "Roof"
	shell.position = at
	parent.add_child(shell)
	var text := Label3D.new()
	text.name = "Sign"
	text.text = locale.t(KEYS[id])
	text.font = PawmateTheme.font(700)
	text.font_size = 80
	text.outline_size = 0
	text.pixel_size = .0054
	text.modulate = FRAME
	shell.add_child(text)
	market(text)
	var mesh := ink.bake(shell)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow := MeshInstance3D.new()
	shadow.mesh = mesh.mesh
	shadow.position = at
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(shadow)
	return shell


## Shop windows share the house's reflective glass. Slide both entry
## leaves behind the sidelights and keep a clear 1.36 metre passage.
func glazed(height: float, metal: Color):
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/pane.gdshader")
	for s in [-1, 1]:
		var pane := MeshInstance3D.new()
		var glass := QuadMesh.new()
		glass.size = Vector2(2.28, height)
		glass.material = material
		pane.mesh = glass
		pane.position = Vector3(s * 1.84, height / 2, 0)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.add_child(pane)
		for x in [.72, 1.44, 2.19, 2.97]:
			ink.box(Vector3(s * x, height / 2, 0), Vector3(.075, height, .115), metal)
		for y in [.08, height - .04]:
			ink.box(Vector3(s * 1.84, y, 0), Vector3(2.32, .1, .14), metal)
		ink.box(Vector3(s * 1.08, 1.1, .078), Vector3(.73, .07, .025), metal)
	ink.box(Vector3(0, height, 0), Vector3(6.12, .14, .27), metal)


## Parapet, roof membrane, paired condenser units and intake louvers.
func plant_room(h: float):
	ink.box(Vector3(0, h, -3), Vector3(6.22, .23, 6.23), Color("#99a5a4"))
	for s in [-1, 1]:
		ink.box(Vector3(3.06 * s, h + .15, -3), Vector3(.14, .33, 6.26), PAPER)
		ink.box(Vector3(0, h + .15, -3 + s * 3.06), Vector3(6.12, .33, .14), PAPER)
		var unit := Vector3(1.48 + s * .58, h + .47, -4.6)
		ink.box(unit, Vector3(1, .74, .65), Color("#dedcc9"))
		ink.box(unit + Vector3.BACK * .33, Vector3(.86, .58, .03), FRAME)
		for i in 7:
			ink.box(unit + Vector3(0, .074 * (i - 3), .36), Vector3(.87, .024, .05), PAPER)


## A continuous illuminated fascia wraps the corner above stocked windows.
## The projecting beverage cabinet is flush with the right-hand pier.
func market(text: Label3D):
	glazed(2.34, Color("#879ba2"))
	plant_room(2.88)
	ink.box(Vector3(0, 2.56, -3), Vector3(6.16, .62, 6.09), PAPER)
	ink.finish = Paint.Finish.LAMP
	ink.box(Vector3(0, 2.79, .29), Vector3(6.4, 1.06, .8), PAPER)
	for s in [-1, 1]:
		ink.box(Vector3(s * 3.1, 2.79, -2.73), Vector3(.2, 1.06, 5.94), PAPER)
		for band in [[3.18, .18, SAGE], [3.03, .065, CITRUS], [2.36, .13, SAGE]]:
			ink.box(Vector3(s * 3.205, band[0], -2.51), Vector3(.025, band[1], 6.42), band[2])
			if s == 1:
				ink.box(Vector3(0, band[0], .7), Vector3(6.42, band[1], .03), band[2])
	text.position = Vector3(0, 2.71, .715)
	text.modulate = SAGE
	ink.finish = Paint.Finish.METAL
	var p := Vector3(2.45, .93, .41)
	ink.box(p, Vector3(.92, 1.86, .63), Color("#ba3d32"))
	ink.box(p + Vector3(0, .38, .32), Vector3(.81, .91, .035), PAPER)
	ink.box(p + Vector3(0, -.62, .32), Vector3(.62, .19, .045), FRAME)
	ink.box(p + Vector3(.24, -.25, .34), Vector3(.28, .21, .07), FRAME)
	for j in 3:
		for i in 6:
			ink.box(
				p + Vector3((i - 2.5) * .125, .14 + j * .28, .35),
				Vector3(.08, .17, .043),
				[SAGE, CITRUS, FRAME][(i + j) % 3]
			)
		ink.box(p + Vector3(0, .012 + j * .28, .36), Vector3(.8, .048, .04), FRAME)
