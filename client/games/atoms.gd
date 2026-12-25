## Sparse atoms joined by one or two horizontal or vertical bonds. Atoms sit
## at irregular grid cells like the Almanac Bridges levels: no two atoms are
## orthogonally adjacent, and bridges occupy the empty cells between pairs.
extends "res://games/puzzle.gd"
var solution := {}
var bonds := {}


## Portrait boards mirror the shipped Medium/Hard/Expert proportions.
func board_size() -> int:
	return [5, 7, 9][level]


func board_height() -> int:
	return [6, 9, 12][level]


## Decode the answer from bridge cells but leave the playable grid empty.
func load_level(record: Array):
	links = true
	var data: String = record[2]
	for i in cell_count:
		if data[i].is_valid_int():
			clues[i] = int(data[i])
	for i in clues:
		for d in [1, 2]:
			var j := next_atom(i, d)
			if j < 0:
				continue
			var token := data[neighbor(i, d)]
			if token in (["-", "="] if d == 1 else ["'", '"']):
				solution[edge(i, j)] = 1 if token in ["-", "'"] else 2


func generate():
	paired_tap = false
	links = true
	clues.clear()
	bonds.clear()
	solution.clear()
	values.fill(0)
	var goal: int = [8, 16, 23][level]
	for _attempt in 12:
		if _grow_irregular(goal):
			return
	_build_fallback(goal)


## Grow a connected tree of atoms by ray-casting from existing atoms to clear
## cells at least two squares away. All intermediate cells become bridge cells.
func _grow_irregular(goal: int) -> bool:
	var atoms_list: Array[int] = []
	var atom_cells := {}
	var bridge_cells := {}
	var degrees := {}
	var start := rng.randi_range(0, cell_count - 1)
	atoms_list.append(start)
	atom_cells[start] = true
	degrees[start] = 0
	var attempts := goal * 80
	while atoms_list.size() < goal and attempts > 0:
		attempts -= 1
		var source: int = atoms_list[rng.randi_range(0, atoms_list.size() - 1)]
		var sx := source % width
		var sy := floori(float(source) / width)
		var d := rng.randi_range(0, 3)
		var dx: int = [0, 1, 0, -1][d]
		var dy: int = [-1, 0, 1, 0][d]
		var options: Array = []
		var path: Array[int] = []
		var cx := sx + dx
		var cy := sy + dy
		var distance := 1
		while cx >= 0 and cx < width and cy >= 0 and cy < height:
			var cell := cy * width + cx
			if atom_cells.has(cell) or bridge_cells.has(cell):
				break
			path.append(cell)
			distance += 1
			if distance >= 2 and _clear_for_atom(cell, atom_cells):
				options.append([cell, path.duplicate()])
			cx += dx
			cy += dy
		if options.is_empty():
			continue
		var pick: Array = options[rng.randi_range(0, options.size() - 1)]
		var target: int = pick[0]
		var cells: Array = pick[1]
		var amount := rng.randi_range(1, 2)
		# At most one edge per direction means the source cannot exceed 8.
		if degrees[source] + amount > 8:
			continue
		for cell in cells:
			var index: int = cell
			if index != target:
				bridge_cells[index] = dx != 0
		atoms_list.append(target)
		atom_cells[target] = true
		degrees[target] = amount
		degrees[source] += amount
		var key := Vector2i(mini(source, target), maxi(source, target))
		solution[key] = amount
	if atoms_list.size() < goal:
		clues.clear()
		solution.clear()
		return false
	for atom in atoms_list:
		clues[atom] = degrees[atom]
	return true


func _clear_for_atom(cell: int, atom_cells: Dictionary) -> bool:
	var x := cell % width
	var y := floori(float(cell) / width)
	for d in 4:
		var nx: int = x + [0, 1, 0, -1][d]
		var ny: int = y + [-1, 0, 1, 0][d]
		if nx < 0 or nx >= width or ny < 0 or ny >= height:
			continue
		if atom_cells.has(ny * width + nx):
			return false
	return true


## Last-resort dense ladder if random growth used up its attempts.
func _build_fallback(goal: int) -> void:
	var atoms_list: Array[int] = []
	for y in range(0, height, 2):
		for x in range(0, width, 2):
			atoms_list.append(y * width + x)
	atoms_list = atoms_list.slice(0, mini(goal, atoms_list.size()))
	for index in atoms_list.size():
		clues[atoms_list[index]] = 0
	for index in range(1, atoms_list.size()):
		var left: int = atoms_list[index - 1]
		var right: int = atoms_list[index]
		var key := Vector2i(mini(left, right), maxi(left, right))
		solution[key] = 1
		clues[left] += 1
		clues[right] += 1


func edge(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


func next_atom(a: int, d: int) -> int:
	var b := neighbor(a, d)
	while b >= 0 and not clues.has(b):
		b = neighbor(b, d)
	return b


func degree(a: int) -> int:
	return values[a]


## Strict interior intersections only. Sharing an endpoint is legal.
func crosses(a: Vector2i, b: Vector2i) -> bool:
	var horizontal := a.y - a.x < width
	if horizontal == (b.y - b.x < width):
		return false
	var row := a if horizontal else b
	var col := b if horizontal else a
	var crossing := row.x - row.x % width + col.x % width
	return row.x < crossing and crossing < row.y and col.x < crossing and crossing < col.y


func _toggle(key: Vector2i):
	var old: int = bonds.get(key, 0)
	if old == 0:
		for other in bonds:
			if crosses(key, other):
				return
	var amount := (old + 1) % 3
	if amount:
		bonds[key] = amount
	else:
		bonds.erase(key)
	values[key.x] += amount - old
	values[key.y] += amount - old


## Find the pair of nearest atoms around a tapped cell in its row or column.
func edge_for_cell(cell: int) -> Vector2i:
	if clues.has(cell):
		return Vector2i(-1, -1)
	var horizontal: Array[int] = [1, 3]
	var vertical: Array[int] = [0, 2]
	for d in [1, 2]:
		var left := next_atom(cell, d)
		var opposite: int = (d + 2) % 4
		var right := next_atom(cell, opposite)
		if left >= 0 and right >= 0 and bonds.has(edge(left, right)):
			return edge(left, right)
	for d in horizontal:
		var left := next_atom(cell, d)
		var opposite: int = (d + 2) % 4
		var right := next_atom(cell, opposite)
		if left >= 0 and right >= 0:
			return edge(left, right)
	for d in vertical:
		var top := next_atom(cell, d)
		var opposite: int = (d + 2) % 4
		var bottom := next_atom(cell, opposite)
		if top >= 0 and bottom >= 0:
			return edge(top, bottom)
	return Vector2i(-1, -1)


## Tests and tutorial replay call play(atom, atom); taps send play(cell, cell)
## for the empty square between two dots.
func play(a: int, b: int):
	if a < 0 or a >= cell_count:
		return
	if clues.has(a) and b >= 0 and b < cell_count and clues.has(b) and a != b:
		for d in 4:
			if next_atom(a, d) == b:
				_toggle(edge(a, b))
				return
		return
	if a == b or not clues.has(a):
		var key := edge_for_cell(a)
		if key.x >= 0:
			_toggle(key)


func solved() -> bool:
	var starts := clues.keys()
	if starts.is_empty():
		return false
	for a in clues:
		if values[a] != clues[a]:
			return false
	var visited := {}
	var queue := [starts[0]]
	while queue:
		var a: int = queue.pop_back()
		if visited.has(a):
			continue
		visited[a] = true
		for key in bonds:
			if key.x == a:
				queue.append(key.y)
			elif key.y == a:
				queue.append(key.x)
	return visited.size() == clues.size()
