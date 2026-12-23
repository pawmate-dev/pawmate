## Balance circles and squares with no three alike in a row or column.
## Fixed cells lock clues while equality and cross marks link neighbours.
extends "res://games/puzzle.gd"
var fixed := {}
var relations := {}
var solution: PackedInt32Array
var row_patterns := []


## Mambo needs an even grid so each row and column can split evenly.
func board_size() -> int:
	return [4, 6, 8][level]


## Capital letters are immutable hints. Separators belong to cell pairs.
func load_level(record: Array):
	solution.resize(cell_count)
	for i in cell_count:
		var token: String = record[2][i]
		solution[i] = 1 if token.to_lower() == "c" else 2
		if token == token.to_upper():
			values[i] = solution[i]
			fixed[i] = true
	for mark in record[3]:
		relations[Vector2i(int(mark[0]), int(mark[1]))] = int(mark[2])


func generate():
	fixed.clear()
	relations.clear()
	solution = PackedInt32Array()
	_build_solution()
	values = PackedInt32Array()
	values.resize(cell_count)
	for i in cell_count:
		values[i] = solution[i] if fixed.has(i) else 0


## Backtrack row patterns with balanced symbols and no three in a row.
func _build_solution():
	row_patterns.clear()
	var half := width / 2
	for mask in 1 << width:
		var bits := []
		var ones := 0
		for x in width:
			var bit := (mask >> x) & 1
			bits.append(bit + 1)
			ones += bit
		if ones != half:
			continue
		var triples := false
		for x in range(2, width):
			if bits[x] == bits[x - 1] and bits[x] == bits[x - 2]:
				triples = true
				break
		if not triples:
			row_patterns.append(bits)
	var counts: Array[int] = []
	counts.resize(width * 2)
	var grid := []
	if not _fill_rows(0, grid, counts):
		# A checkerboard always exists, even if a custom RNG path failed.
		for y in width:
			var row := []
			for x in width:
				row.append(1 + ((x + y) % 2))
			grid.append(row)
	solution.resize(cell_count)
	for y in width:
		for x in width:
			solution[y * width + x] = grid[y][x]
	_choose_clues()


func _fill_rows(y: int, grid: Array, counts: Array) -> bool:
	if y == width:
		return true
	var options := row_patterns.duplicate()
	for _pick in options.size():
		if options.is_empty():
			break
		var index := rng.randi_range(0, options.size() - 1)
		var pattern: Array = options[index]
		options.remove_at(index)
		var valid := true
		for x in width:
			var symbol: int = pattern[x]
			var slot := x * 2 + symbol - 1
			if counts[slot] >= width / 2:
				valid = false
				break
		if not valid:
			continue
		if y >= 2:
			for x in width:
				if grid[y - 1][x] == pattern[x] and grid[y - 2][x] == pattern[x]:
					valid = false
					break
		if not valid:
			continue
		for x in width:
			counts[x * 2 + pattern[x] - 1] += 1
		grid.append(pattern)
		if _fill_rows(y + 1, grid, counts):
			return true
		grid.pop_back()
		for x in width:
			counts[x * 2 + pattern[x] - 1] -= 1
	return false


## Pick a mix of locked cells and pair marks from the solved grid.
func _choose_clues():
	var fixed_ratio: float = [0.3, 0.16, 0.07][level]
	var relation_ratio: float = [0.16, 0.25, 0.36][level]
	var cells: Array[int] = []
	for i in cell_count:
		cells.append(i)
	_shuffle(cells)
	var fixed_count := maxi(2, roundi(cell_count * fixed_ratio))
	for index in fixed_count:
		var cell: int = cells[index]
		fixed[cell] = solution[cell]
	var pairs: Array[Vector2i] = []
	for y in width:
		for x in width:
			var i := y * width + x
			if x + 1 < width:
				pairs.append(Vector2i(i, i + 1))
			if y + 1 < width:
				pairs.append(Vector2i(i, i + width))
	_shuffle(pairs)
	var relation_count := maxi(2, roundi(pairs.size() * relation_ratio))
	for index in relation_count:
		var pair: Vector2i = pairs[index]
		relations[pair] = 1 if solution[pair.x] == solution[pair.y] else 2


func _shuffle(items: Array):
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = items[i]
		items[i] = items[j]
		items[j] = swap


## Each tap cycles empty, square, circle. Locked clues never change.
func play(a: int, _b: int):
	if a < 0 or a >= cell_count or fixed.has(a):
		return
	values[a] = (values[a] + 1) % 3


func label(i: int) -> String:
	return "■" if values[i] == 1 else ("●" if values[i] == 2 else "")


## Cells that immediately break a relation, a triple or an overfilled line.
func error_cells() -> Dictionary:
	var result := {}
	for pair in relations:
		var left: int = values[pair.x]
		var right: int = values[pair.y]
		if not left or not right:
			continue
		var same := left == right
		if (same and relations[pair] == 2) or (not same and relations[pair] == 1):
			result[pair.x] = true
			result[pair.y] = true
	for y in width:
		for x in width:
			var i := y * width + x
			var value := values[i]
			if not value:
				continue
			if x >= 2 and values[i - 1] == value and values[i - 2] == value:
				result[i] = true
				result[i - 1] = true
				result[i - 2] = true
			if y >= 2 and values[i - width] == value and values[i - 2 * width] == value:
				result[i] = true
				result[i - width] = true
				result[i - 2 * width] = true
	var half := width / 2
	for y in width:
		var row_squares := 0
		var row_circles := 0
		for x in width:
			var value := values[y * width + x]
			if value == 1:
				row_squares += 1
			elif value == 2:
				row_circles += 1
		if row_squares > half or row_circles > half:
			for x in width:
				result[y * width + x] = true
	for x in width:
		var col_squares := 0
		var col_circles := 0
		for y in width:
			var value := values[y * width + x]
			if value == 1:
				col_squares += 1
			elif value == 2:
				col_circles += 1
		if col_squares > half or col_circles > half:
			for y in width:
				result[y * width + x] = true
	return result


func solved() -> bool:
	var half := width / 2
	var ok := true
	for i in cell_count:
		if values[i] != 1 and values[i] != 2:
			ok = false
	for y in width:
		var row := [0, 0, 0]
		for x in width:
			var value := values[y * width + x]
			row[value] += 1
			if x >= 2 and value == values[y * width + x - 1] and value == values[y * width + x - 2]:
				ok = false
		if row[1] != half or row[2] != half:
			ok = false
		for x in width:
			var value := values[y * width + x]
			if x >= 2 and value == values[y * width + x - 1] and value == values[y * width + x - 2]:
				ok = false
	for x in width:
		var col := [0, 0, 0]
		for y in width:
			var value := values[y * width + x]
			col[value] += 1
			if (
				y >= 2
				and value == values[(y - 1) * width + x]
				and value == values[(y - 2) * width + x]
			):
				ok = false
		if col[1] != half or col[2] != half:
			ok = false
	for pair in relations:
		var same: bool = values[pair.x] == values[pair.y]
		if (same and relations[pair] == 2) or (not same and relations[pair] == 1):
			ok = false
	return ok
