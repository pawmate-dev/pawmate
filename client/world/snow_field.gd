## CPU-only sampler. Each worker reads one immutable plan snapshot, terrain
## vertices and seeded noise. The render thread owns all scene and GPU state.
extends RefCounted

const Town = preload("res://world/town.gd")
const SIZE := 161
const RES := 8
var terrain
var noise: FastNoiseLite
var paving: Dictionary
var walkway: Dictionary
var obstacles: Dictionary
var result: Image


## Directional wind beds carry a second, smaller layer of fresh powder.
## Windward bark is thin, with a soft ridge in the lee of each trunk.
func deposit(p: Vector2, cell: Vector2i) -> float:
	if paving.has(cell):
		return 0.
	var drift := noise.get_noise_2d(p.x * .52 + p.y * .19, p.y)
	var fresh := noise.get_noise_2d(p.x * 1.7, p.y * 1.55)
	var depth := (
		.085 + .085 * smoothstep(-.5, .25, drift) + .114 * smoothstep(.04, .36, drift + fresh * .23)
	)
	if obstacles.has(cell):
		for tree in obstacles[cell]:
			var offset: Vector2 = p - tree
			depth += .135 * (1. - smoothstep(.18, 1.37, offset.distance_to(Vector2(.59, .23))))
			depth *= .55 + .45 * smoothstep(.31, .85, offset.length())
	var local := p - Vector2(cell) * 2
	var gap := 2.
	if local.x < .65 and paving.has(cell + Vector2i.LEFT):
		gap = local.x
	if local.x > 1.35 and paving.has(cell + Vector2i.RIGHT):
		gap = 2. - local.x
	if local.y < .65 and paving.has(cell + Vector2i.UP):
		gap = minf(gap, local.y)
	if local.y > 1.35 and paving.has(cell + Vector2i.DOWN):
		gap = minf(gap, 2. - local.y)
	# Feather the loose snow into the fixed, continuous cover on the walkway.
	var across := maxf(Town.WALK_NORTH - p.y, p.y - Town.WALK_SOUTH)
	if across < .65:
		var column := floori(p.x)
		for x in range(column - 1, column + 2):
			if walkway.has(x):
				var along := maxf(x - p.x, p.x - (x + 1))
				gap = minf(gap, maxf(0., maxf(across, along)))
	return (depth + .055 * (1. - smoothstep(.24, .65, gap))) * smoothstep(0., .31 + fresh * .1, gap)


## Store the actual terrain elevation and the thickness separately. At a
## shoreline the height falls back below water instead of bridging the bay.
func sample(p: Vector2) -> Color:
	var at := Vector3(p.x, 0, p.y)
	var g: Vector3 = terrain.ground(at)
	var margin := Vector2(g.x, g.z).distance_to(p)
	if margin > .44:
		return Color(-1, 0, 0)
	var depth := deposit(p, Vector2i((p * .5).floor()))
	if g.y > .02:
		var east: Vector3 = terrain.ground(at + Vector3.RIGHT * .4)
		var south: Vector3 = terrain.ground(at + Vector3.BACK * .4)
		var grade := Vector2(east.y - g.y, south.y - g.y).length() / .4
		depth *= 1. - smoothstep(.5, 1.1, grade)
	depth *= 1. - smoothstep(.0, .43, margin)
	return Color(g.y - .08, depth, 0)


## Shift by integral metres. Only sample the newly exposed strips so
## ordinary steps do not regenerate or move the existing drifts.
func generate(start: Vector2, origin: Vector2, field: Image):
	var shift := Vector2i((start - origin) * RES)
	var next := Image.create(SIZE, SIZE, false, Image.FORMAT_RGH)
	var bounds := Rect2i(0, 0, SIZE, SIZE)
	var retained := Rect2i()
	if field:
		retained = bounds.intersection(Rect2i(-shift, bounds.size))
		if retained.has_area():
			next.blit_rect(
				field, Rect2i(retained.position + shift, retained.size), retained.position
			)
	for row in SIZE:
		var col := 0
		while col < SIZE:
			if retained.has_point(Vector2i(col, row)):
				col = retained.end.x
				continue
			next.set_pixel(col, row, sample(start + Vector2(col, row) / RES))
			col += 1
	result = next
