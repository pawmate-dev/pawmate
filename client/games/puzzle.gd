## Puzzle plug-in contract. Seeded generation is pure. Actions are two cell
## indices (equal for a single tap), so a pair never shares a cursor.
extends RefCounted
var level: int
var width: int
var height: int
var cell_count: int
var directions: Array[int]
var rng := RandomNumberGenerator.new()
var values := PackedInt32Array()
var regions := PackedInt32Array()
var clues := {}
var links := false
var paired_tap := false


func _init(number: int, difficulty := 0, record: Array = []):
	level = clampi(difficulty, 0, 2)
	width = board_size() if record.is_empty() else int(record[0])
	height = board_height() if record.is_empty() else int(record[1])
	cell_count = width * height
	directions = [-width, 1, width, -1]
	rng.seed = number
	values.resize(cell_count)
	regions.resize(cell_count)
	if record.is_empty():
		generate()
	else:
		load_level(record)


## Archive records use row-major indices. JSON numbers must be converted
## before use as dictionary keys or inputs to bit operations.
func load_level(_record: Array):
	pass


## Override per game when a smaller or even grid suits the puzzle rules.
func board_size() -> int:
	return [5, 7, 9][level]


## Most games are square; Atoms overrides this with portrait boards.
func board_height() -> int:
	return width


func generate():
	pass


func play(_a: int, _b: int):
	pass


func solved() -> bool:
	return false


func label(i: int) -> String:
	return str(clues.get(i, ""))


func neighbor(i: int, d: int) -> int:
	var j: int = i + directions[d]
	return j if j >= 0 and j < cell_count and absi(i % width - j % width) < 2 else -1


## Grow a spanning tree from a random frontier. Every vertex participates.
func tree() -> PackedInt32Array:
	var result := PackedInt32Array()
	result.resize(cell_count)
	var frontier := [rng.randi_range(0, cell_count - 1)]
	while frontier:
		var k := rng.randi_range(0, frontier.size() - 1)
		var i: int = frontier[k]
		var options := []
		for d in 4:
			var j := neighbor(i, d)
			if j >= 0 and not result[j]:
				options.append(d)
		if options.is_empty():
			frontier.remove_at(k)
			continue
		var d: int = options[rng.randi_range(0, options.size() - 1)]
		var j := neighbor(i, d)
		result[i] |= 1 << d
		result[j] |= 1 << ((d + 2) % 4)
		frontier.append(j)
	return result


## Reject dangling pipes and closed disconnected cycles.
func connected() -> bool:
	var seen := {}
	var queue := [0]
	while queue:
		var i: int = queue.pop_back()
		if seen.has(i):
			continue
		seen[i] = true
		for d in 4:
			if values[i] & (1 << d):
				var j := neighbor(i, d)
				if j < 0 or not values[j] & (1 << ((d + 2) % 4)):
					return false
				queue.append(j)
	return seen.size() == cell_count
