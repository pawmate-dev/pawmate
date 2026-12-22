## The southern landing is scenery in the editable mesh. A new dock or
## building replaces its cell, so no invisible obstacles survive a rebuild.
extends RefCounted

const Paint = preload("res://world/sculpt.gd")
const INK = Color("#324e57")
const CAP = Color("#d2d4c8")
const RED = Color("#df6543")
const WHITE = Color("#fff9df")


## Restrict the breakwater to the original flat apron. Custom maps may
## place their waterline elsewhere. Avoid consuming any landscape RNG.
static func build(ink: Paint, plan: Dictionary, terrain):
	if not is_equal_approx(terrain.coast[terrain.SLICES / 4] + terrain.CENTER.z, 15.):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 791
	for x in range(-8, 9):
		for z in range(7, 11):
			var p := Vector3(2 * x + 1, 0, 2 * z + 1)
			var seed_value := rng.randi()
			if plan.has("%d,%d,f" % [x, z]):
				continue
			if z == 7 or (z == 8 and x in [-3, -2, -1, 1, 2, 3]) or (z == 9 and x == -2):
				quay(ink, p, seed_value)
				if z == 8 and x in [-1, 1, 3]:
					fenders(ink, p)
				if z == 9:
					beacon(ink, p)
				elif z == 8 and x in [-3, 2]:
					mooring(ink, p)
			elif z == 8 or (z == 9 and x in [-4, -3, -1, 1, 2, 3, 4]) or (z == 10 and x == -2):
				reef(ink, p, seed_value)


## Staggered salt stains, tide marks and coping define the concrete edge.
static func quay(ink: Paint, p: Vector3, seed_value: int):
	ink.box(p - Vector3.UP * .83, Vector3(1.996, 1.04, 1.996), Color("#3e6669"))
	ink.box(p - Vector3.UP * .235, Vector3(1.99, .35, 1.99), Color("#82999a"))
	for j in 2:
		var at := p + Vector3(j - .5, -.058, 0)
		ink.box(
			at,
			Vector3(.989, .093, 1.985),
			Color("#b2c2bf").lightened(.055 * ((seed_value + j) % 4))
		)
		ink.box(at + Vector3(0, .013, .868), Vector3(.99, .081, .25), CAP)
		for i in 3:
			var h := .05 + .22 * absf(sin(seed_value % 81 + j * 5 + i * 7))
			ink.box(
				at + Vector3(.27 * (i - 1), -.05 - h * .5, .998),
				Vector3(.08 + .06 * i, h, .009),
				Color("#759093")
			)


## Small iron cleats and a pair of high-visibility paint bands.
static func mooring(ink: Paint, p: Vector3):
	var at := p + Vector3(0, 0, .57)
	ink.box(at, Vector3(.48, .08, .37), INK)
	ink.box(at + Vector3.UP * .16, Vector3(.2, .28, .18), INK)
	ink.box(at + Vector3.UP * .3, Vector3(.39, .085, .22), Color("#edac46"))
	for side in [-1, 1]:
		ink.box(at + Vector3(.36 * side, .002, 0), Vector3(.07, .014, .42), WHITE)


## Half-submerged rubber rings hang from the quay. The iron ladder
## continues below the lowest tide and remains independent of the pier.
static func fenders(ink: Paint, p: Vector3):
	for side in [-1, 1]:
		var c := p + Vector3(.61 * side, -.32, 1.08)
		ink.box(c + Vector3.UP * .23, Vector3(.036, .28, .055), INK)
		for i in 16:
			var a := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 16)
			var b := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / 16)
			var lip := Vector3.BACK * .072
			ink.quad(c + a * .24, c + a * .134, c + b * .134, c + b * .24, INK)
			ink.quad(
				c + a * .24 + lip,
				c + a * .134 + lip,
				c + b * .134 + lip,
				c + b * .24 + lip,
				INK.lightened(.1)
			)
			ink.quad(c + a * .24, c + a * .24 + lip, c + b * .24 + lip, c + b * .24, INK)
		ink.box(p + Vector3(.19 * side, -.33, 1.115), Vector3(.045, 1.47, .044), Color("#b37547"))
		ink.box(p + Vector3(.19 * side, .39, .98), Vector3(.047, .043, .31), Color("#ebb360"))
	for i in 6:
		ink.box(p + Vector3(0, .23 - i * .216, 1.115), Vector3(.39, .04, .04), Color("#e6b462"))


## Split stones have irregular planar crowns and a darker submerged foot.
static func reef(ink: Paint, p: Vector3, seed_value: int):
	var local := RandomNumberGenerator.new()
	local.seed = seed_value
	for j in 6:
		var center := p + Vector3(local.randf_range(-.68, .68), -.98, local.randf_range(-.65, .65))
		var radius := .69 if j == 0 else local.randf_range(.31, .56)
		var color := Color("#506f75").lightened(local.randf_range(0, .3))
		var top := center + Vector3(.12, radius * 1.24, .02)
		var lower: Array[Vector3] = []
		var upper: Array[Vector3] = []
		for i in 6:
			var axis := (
				Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6 + .21 * j)
				* radius
				* local.randf_range(.76, 1.16)
			)
			lower.append(center + axis)
			upper.append(
				top + axis * local.randf_range(.45, .85) - Vector3.UP * local.randf_range(.03, .19)
			)
		for i in 6:
			ink.quad(lower[i - 1], upper[i - 1], upper[i], lower[i], color)
			ink.tri(top, upper[i], upper[i - 1], color.lightened(.18))


## Tapered painted steel, gallery rail, lantern glazing and a weather cap.
static func beacon(ink: Paint, p: Vector3):
	var radii := [.86, .86, .62, .55, .48, .41, .4, .62, .62, .32, .32, .43, .055]
	var levels := [0., .18, .18, .92, 1.64, 2.36, 2.96, 2.96, 3.08, 3.08, 3.59, 3.59, 3.83]
	var colors := [INK, CAP, WHITE, RED, WHITE, RED, INK, INK, RED, Color("#ffdf88"), INK, RED]
	for i in 16:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 16)
		for j in colors.size():
			ink.finish = Paint.Finish.LAMP if j == 9 else Paint.Finish.METAL
			var low := p + Vector3.UP * float(levels[j])
			var high := p + Vector3.UP * float(levels[j + 1])
			ink.quad(
				low + a * radii[j],
				high + a * radii[j + 1],
				high + b * radii[j + 1],
				low + b * radii[j],
				colors[j]
			)
		ink.finish = Paint.Finish.PLAIN
		var rail := p + Vector3.UP * 3.42
		ink.quad(
			rail + a * .59,
			rail + a * .59 + Vector3.UP * .032,
			rail + b * .59 + Vector3.UP * .032,
			rail + b * .59,
			INK
		)
		if i % 2 == 0:
			ink.box(p + Vector3.UP * 3.25 + a * .59, Vector3(.033, .36, .033), INK)
			ink.box(p + Vector3.UP * 3.34 + a * .32, Vector3(.034, .54, .034), INK)
	ink.box(p + Vector3(0, .55, .57), Vector3(.38, .72, .09), INK)
	ink.box(p + Vector3(0, .55, .623), Vector3(.3, .64, .035), Color("#68888b"))
	ink.box(p + Vector3.UP * 3.94, Vector3(.042, .38, .042), INK)
