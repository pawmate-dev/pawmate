## Clear every arrow in turn. An arrow may leave only when its ray to the edge
## has no remaining arrow; blocked taps leave the board unchanged.
extends "res://games/puzzle.gd"
var solution: Array[int] = []


## Smaller square boards keep each tap-to-clear puzzle brisk.
func board_size() -> int:
	return [5, 6, 7][level]


## Every segment maps to the same head. Preserve the path after removal
## so the renderer can slide the tail around corners without a second model.
var paths := {}
var heads := {}
var hint := -1


func load_level(record: Array):
	for raw in record[2]:
		var path := PackedInt32Array(raw)
		var tip := path[-1]
		var direction := directions.find(tip - path[-2])
		paths[tip] = path
		for cell in path:
			heads[cell] = tip
			values[cell] = direction + 1
	for i in record[3]:
		solution.append(int(i))


func suggest():
	for cell in solution:
		if can_clear(cell):
			hint = cell
			break


func generate():
	values.fill(0)
	solution.clear()
	var target := int(cell_count * [0.55, 0.68, 0.8][level])
	var attempts := cell_count * 24
	while solution.size() < target and attempts > 0:
		attempts -= 1
		var cell := rng.randi_range(0, cell_count - 1)
		if values[cell]:
			continue
		var options: Array[int] = []
		for d in 4:
			if ray_clear(cell, d):
				options.append(d)
		if options.is_empty():
			continue
		var d: int = options[rng.randi_range(0, options.size() - 1)]
		values[cell] = d + 1
		# Later insertions must leave first, so the newest arrow is on top.
		solution.push_front(cell)


## Every intermediate cell between i and the edge must already be empty.
func ray_clear(i: int, d: int) -> bool:
	var j := neighbor(i, d)
	while j >= 0:
		if values[j]:
			return false
		j = neighbor(j, d)
	return true


## Cells from the arrow tip to the first blocker or wall along its heading.
## A value of 1 means contact begins at the current cell edge; larger values
## leave clear cells for the arrowhead to travel before impact.
func blocked_distance(tip: int) -> int:
	if tip < 0 or tip >= cell_count or not values[tip]:
		return 0
	var d: int = values[tip] - 1
	var j := neighbor(tip, d)
	var steps := 1
	while j >= 0 and not values[j]:
		steps += 1
		j = neighbor(j, d)
	return steps


func can_clear(i: int) -> bool:
	return (
		i >= 0 and i < cell_count and values[i] != 0 and ray_clear(heads.get(i, i), values[i] - 1)
	)


func play(a: int, _b: int):
	if can_clear(a):
		var tip: int = heads.get(a, a)
		for cell in paths.get(tip, [a]):
			values[cell] = 0
		if hint == tip:
			hint = -1


func label(i: int) -> String:
	return ["↑", "→", "↓", "←"][values[i] - 1] if values[i] else ""


func solved() -> bool:
	for i in cell_count:
		if values[i]:
			return false
	return true
