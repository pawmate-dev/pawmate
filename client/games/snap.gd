## Trace one continuous path through every cell, visiting numbered waypoints
## in order. Stepping back onto the previous cell retracts the tip; other
## occupied cells reject the touch so a long path can never be cut short.
extends "res://games/puzzle.gd"
var path: Array[int] = []
var solution: Array[int] = []
var clue_count := 0


## Waypoints use their order in the clue list, not the path index.
func load_level(record: Array):
	for i in record[2]:
		solution.append(int(i))
	for i in record[3]:
		clue_count += 1
		clues[int(i)] = clue_count


func generate():
	path.clear()
	clues.clear()
	values.fill(0)
	_make_path()
	solution = path.duplicate()
	_mark_waypoints()
	path.clear()
	values.fill(0)


## Start from a serpentine Hamiltonian path, then shuffle it with backbite
## moves. Every step keeps the path covering all cells exactly once.
func _make_path():
	for y in width:
		for step in width:
			var x := step if y % 2 == 0 else width - 1 - step
			path.append(y * width + x)
	var rounds := cell_count * 8
	for _step in rounds:
		if rng.randf() < .5:
			path.reverse()
		var end := path.size() - 1
		var tip := path[end]
		var options: Array[int] = []
		for d in 4:
			var j := neighbor(tip, d)
			if j >= 0:
				options.append(j)
		if options.is_empty():
			continue
		var pick: int = options[rng.randi_range(0, options.size() - 1)]
		var index := path.find(pick)
		if index < 0 or index >= end - 1:
			continue
		var shuffled: Array[int] = path.slice(0, index + 1)
		for cursor in range(end, index, -1):
			shuffled.append(path[cursor])
		path = shuffled


## Evenly spread the numbered dots, always keeping 1 and the final number.
func _mark_waypoints():
	clue_count = [5, 5, 4][level]
	clue_count = mini(clue_count, cell_count)
	var chosen := {0: true, cell_count - 1: true}
	while chosen.size() < clue_count:
		chosen[rng.randi_range(1, cell_count - 2)] = true
	var indexes: Array[int] = []
	for key in chosen:
		indexes.append(key)
	indexes.sort()
	for order in indexes.size():
		clues[path[indexes[order]]] = order + 1


func start_cell() -> int:
	for cell in clues:
		if clues[cell] == 1:
			return cell
	return -1


func is_adjacent(a: int, b: int) -> bool:
	for d in 4:
		if neighbor(a, d) == b:
			return true
	return false


func highest_clue() -> int:
	return clue_count


## Highest numbered waypoint already visited, so the next one is known.
func next_required() -> int:
	var found := 0
	for step in path:
		found = maxi(found, int(clues.get(step, 0)))
	return found + 1


func can_extend(target: int) -> bool:
	if target < 0 or target >= cell_count or values[target] or path.is_empty():
		return false
	if not is_adjacent(path.back(), target):
		return false
	var clue: int = clues.get(target, 0)
	if clue and clue != next_required():
		return false
	var last_clue: int = clues.get(path.back(), 0)
	if last_clue == clue_count and path.size() < cell_count:
		return false
	return true


func _append(target: int):
	path.append(target)
	values[target] = path.size()


func _pop():
	var target: int = path.pop_back()
	values[target] = 0


## b is the entered cell. An empty board accepts the cell numbered 1.
func play(_a: int, b: int):
	if b < 0 or b >= cell_count:
		return
	if path.is_empty():
		if clues.get(b, 0) == 1:
			_append(b)
		return
	var index := path.find(b)
	if index >= 0:
		if index == path.size() - 2:
			_pop()
		return
	if can_extend(b):
		_append(b)


func label(i: int) -> String:
	return str(clues.get(i, "")) if clues.has(i) else ""


func solved() -> bool:
	if path.size() != cell_count or path.is_empty():
		return false
	return clues.get(path.back(), 0) == clue_count
