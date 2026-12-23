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
	match id:
		0:
			diner(text)
		1:
			market(text)
		2:
			gym(text)
		3:
			office(text)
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


## A timber shop with a street-parallel tiled ridge. Deep eaves shelter
## the split noren, paper lanterns and sliding lattice doors.
func diner(text: Label3D):
	var wood := Color("#653f2c")
	var tile := Color("#40556a")
	var red := Color("#ac3935")
	glazed(2.26, wood)
	ink.box(Vector3(0, 2.47, -3), Vector3(6.16, .56, 6.12), PAPER)
	for s in [-1, 1]:
		for i in 14:
			ink.box(Vector3((.79 + .16 * i) * s, 1.14, .09), Vector3(.043, 2.26, .06), wood)
		for y in [.32, 1.38, 1.98]:
			ink.box(Vector3(1.83 * s, y, .125), Vector3(2.33, .074, .06), wood)
		ink.box(Vector3(1.83 * s, .23, .1), Vector3(2.31, .46, .09), wood)
		var lamp := Vector3(1.35 * s, 1.68, .59)
		ink.finish = Paint.Finish.LAMP
		ink.oval(lamp, Vector3(.215, .36, .215), Color("#ef5530"), 14)
		ink.finish = Paint.Finish.PLAIN
		for end in [-1, 1]:
			ink.box(lamp + Vector3.UP * .34 * end, Vector3(.22, .078, .22), wood)
		ink.box(lamp + Vector3.UP * .6, Vector3(.028, .5, .028), wood)
		# Stepped courses overlap down to the rain gutter.
		for row in 13:
			var p := Vector3(0, 3.98 - row * .108, -3 + s * (.15 + row * .29))
			ink.box(p, Vector3(6.94, .155, .36), tile.lightened(.035 * (row % 2)))
		var x: float = 3.06 * s
		var a := Vector3(x, 2.68, -6)
		var b := Vector3(x, 3.98, -3)
		var c := Vector3(x, 2.68, 0)
		ink.tri(a, b, c, PAPER)
		ink.tri(c, b, a, PAPER)
		ink.box(b - Vector3.UP * .7, Vector3(.12, 1.3, .15), wood)
	ink.box(Vector3(0, 4.09, -3), Vector3(7.04, .2, .25), tile)
	ink.box(Vector3(0, 2.51, .68), Vector3(6.98, .16, .25), wood)
	ink.box(Vector3(0, 2.22, .53), Vector3(2.32, .07, .065), wood)
	ink.finish = Paint.Finish.LINEN
	for i in 6:
		ink.box(Vector3((i - 2.5) * .323, 1.97, .54), Vector3(.31, .5, .038), red)
	ink.finish = Paint.Finish.TIMBER
	ink.box(Vector3(0, 2.59, .86), Vector3(2.68, .77, .14), wood)
	ink.box(Vector3(0, 2.59, .94), Vector3(2.54, .62, .06), Color("#efc387"))
	text.position = Vector3(0, 2.59, .99)


## Steel portal frames carry a barrel vault. Curved transverse seams
## and clerestory panes follow the same arch at both ends.
func gym(text: Label3D):
	var blue := Color("#265579")
	var sky := Color("#81b8c5")
	glazed(2.35, blue)
	ink.box(Vector3(0, 2.73, -3), Vector3(6.15, .94, 6.12), blue)
	for s in [-1, 1]:
		for j in 5:
			ink.box(Vector3(3.13 * s, 1.61, -1.5 * j), Vector3(.2, 3.22, .15), blue)
		ink.box(Vector3(2.87 * s, 1.61, .17), Vector3(.28, 3.22, .34), blue)
		ink.box(Vector3(2.05 * s, 2.73, .11), Vector3(.94, .08, .09), PAPER)
		for k in [-1, 1]:
			ink.box(Vector3(2.05 * s + .32 * k, 2.73, .12), Vector3(.14, .37, .12), PAPER)
	for i in 24:
		var x: float = -3.36 + i * .28
		var a := Vector3(x, 4.52 - .113 * x * x, .38)
		var b := Vector3(x + .28, 4.52 - .113 * (x + .28) * (x + .28), .38)
		var depth := Vector3.FORWARD * 6.76
		ink.quad(a, b, b + depth, a + depth, sky.lightened(.055 * (i % 2)))
		ink.quad(a + depth, b + depth, b, a, blue)
		for k in 7:
			var rib := depth * k / 6. + Vector3.UP * .028
			ink.quad(
				a + rib,
				b + rib,
				b + rib + Vector3.FORWARD * .054,
				a + rib + Vector3.FORWARD * .054,
				PAPER
			)
		for z in [.075, -6.075]:
			var base := Vector3(x, 3.15, z)
			var top := Vector3(x, a.y, z)
			var right := Vector3(x + .28, b.y, z)
			var tint := blue if i % 4 == 0 else Color("#82aabc")
			ink.quad(base, top, right, base + Vector3.RIGHT * .28, tint)
			ink.quad(base + Vector3.RIGHT * .28, right, top, base, tint)
	text.position = Vector3(0, 2.73, .11)
	text.modulate = PAPER
	text.pixel_size = .0049


## A recessed upper office sits behind a narrow maintenance balcony.
## Wrap the ribbon windows around the corners and shade the lobby below.
func office(text: Label3D):
	var concrete := Color("#d6ccaf")
	var glazing := Color("#58859a")
	glazed(2.36, FRAME)
	ink.box(Vector3(0, 3.88, -3.06), Vector3(6.12, 3.28, 5.99), concrete)
	plant_room(5.52)
	for s in [-1, 1]:
		ink.box(Vector3(2.7 * s, 1.64, .11), Vector3(.68, 3.28, .48), concrete)
		ink.box(Vector3(3.07 * s, 4.37, -3.06), Vector3(.1, 1.38, 5.86), FRAME)
		for j in 6:
			ink.box(Vector3(3.13 * s, 4.37, -.62 - j * .97), Vector3(.04, 1.23, .89), glazing)
	ink.box(Vector3(0, 4.37, -.035), Vector3(5.95, 1.38, .12), FRAME)
	for i in 8:
		ink.box(
			Vector3((i - 3.5) * .74, 4.37, .045),
			Vector3(.67, 1.23, .048),
			glazing.lightened(.08 * (i % 3))
		)
	ink.box(Vector3(0, 3.19, .4), Vector3(6.38, .22, 1.16), PAPER)
	for i in 17:
		ink.box(Vector3(.37 * (i - 8), 3.69, .88), Vector3(.036, .84, .046), FRAME)
	ink.box(Vector3(0, 4.1, .88), Vector3(6.03, .056, .064), FRAME)
	ink.box(Vector3(0, 2.72, .28), Vector3(3.08, .67, .18), FRAME)
	text.position = Vector3(0, 2.72, .39)
	text.modulate = PAPER
