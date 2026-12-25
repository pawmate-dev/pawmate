## Paint whole connected areas until the board becomes one colour. Tapping a
## cell recolours its current area, and touching areas of the same colour join.
extends "res://games/puzzle.gd"
var solution: Array = []
var palette_size := 4


func board_size() -> int:
	return [5, 7, 9][level]


var remaining := -1
var initial := PackedInt32Array()


## The supplied solution length is also the move budget. Replaying the
## same board after exhaustion never generates a different challenge.
func load_level(record: Array):
	values = PackedInt32Array(record[2])
	initial = values.duplicate()
	palette_size = int(record[4])
	for action in record[3]:
		solution.append([int(action[0]), int(action[1])])
	remaining = solution.size()


func generate():
	palette_size = [4, 5, 6][level]
	values.fill(0)
	solution.clear()
	var regions := _grow_regions()
	var region_count := 0
	for id in regions:
		region_count = maxi(region_count, id)
	var names := PackedInt32Array()
	names.resize(region_count + 1)
	for id in range(1, region_count + 1):
		var banned := {}
		for i in cell_count:
			if regions[i] != id:
				continue
			for d in 4:
				var j := neighbor(i, d)
				if j >= 0 and regions[j] < id and regions[j] > 0:
					banned[names[regions[j]]] = true
		var choices: Array[int] = []
		for color in range(1, palette_size + 1):
			if not banned.has(color):
				choices.append(color)
		names[id] = (
			choices[rng.randi_range(0, choices.size() - 1)]
			if choices
			else rng.randi_range(1, palette_size)
		)
	for i in cell_count:
		values[i] = names[regions[i]]
	var initial := values.duplicate()
	_build_solution()
	values = initial


## Random connected regions grown from seeds like a small stained-glass panel.
func _grow_regions() -> PackedInt32Array:
	var regions := PackedInt32Array()
	regions.resize(cell_count)
	var seeds: Array[int] = []
	var count := maxi(3, roundi(cell_count * [0.36, 0.3, 0.24][level]))
	while seeds.size() < count:
		var cell := rng.randi_range(0, cell_count - 1)
		if cell not in seeds:
			seeds.append(cell)
	for id in seeds.size():
		regions[seeds[id]] = id + 1
	var frontier: Array[int] = seeds.duplicate()
	while frontier:
		var at := rng.randi_range(0, frontier.size() - 1)
		var i: int = frontier[at]
		var dirs: Array[int] = [0, 1, 2, 3]
		for _pick in 4:
			var pick := rng.randi_range(0, dirs.size() - 1)
			var d: int = dirs[pick]
			dirs.remove_at(pick)
			var j := neighbor(i, d)
			if j >= 0 and not regions[j]:
				regions[j] = regions[i]
				frontier.append(j)
				if _can_grow(i, regions):
					frontier.append(i)
				break
		if not _can_grow(i, regions):
			frontier.erase(i)
	return regions


func _can_grow(i: int, regions: PackedInt32Array) -> bool:
	for d in 4:
		var j := neighbor(i, d)
		if j >= 0 and not regions[j]:
			return true
	return false


## Greedily merge every area into the colour of the top-left corner.
func _build_solution():
	var moves := 0
	while not solved() and moves < cell_count * 2:
		moves += 1
		var target := values[0]
		var seed := -1
		for i in cell_count:
			if values[i] == target:
				continue
			for d in 4:
				var j := neighbor(i, d)
				if j >= 0 and values[j] == target:
					seed = i
					break
			if seed >= 0:
				break
		if seed < 0:
			# Pick any other component if it does not touch the root yet.
			for i in cell_count:
				if values[i] != target:
					seed = i
					break
		if seed < 0:
			break
		var encoded := target - 1
		play(seed, encoded)
		solution.append([seed, encoded])


## b encodes the chosen palette slot (0-based), a is a cell in the area.
func play(a: int, b: int):
	if remaining == 0:
		values = initial.duplicate()
		remaining = solution.size()
		return
	if a < 0 or a >= cell_count or b < 0 or b >= palette_size:
		return
	var target := b + 1
	var old := values[a]
	if old == target:
		return
	if remaining > 0:
		remaining -= 1
	var seen := {a: true}
	var queue := [a]
	while queue:
		var i: int = queue.pop_back()
		values[i] = target
		for d in 4:
			var j := neighbor(i, d)
			if j >= 0 and not seen.has(j) and values[j] == old:
				seen[j] = true
				queue.append(j)


func label(i: int) -> String:
	return str(values[i]) if i >= 0 and i < cell_count else ""


func solved() -> bool:
	var color := values[0]
	for i in cell_count:
		if values[i] != color:
			return false
	return true
