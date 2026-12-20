## Puzzle plug-in contract. Seeded generation is pure. Actions are two cell
## indices (equal for a single tap), so a pair never shares a cursor.
extends RefCounted
const N := 5
const COUNT := N * N
const DIRS := [-N, 1, N, -1]
var rng := RandomNumberGenerator.new()
var values := PackedInt32Array()
var regions := PackedInt32Array()
var clues := {}
var links := false
var paired_tap := false


func _init(number: int):
	rng.seed = number
	values.resize(COUNT)
	regions.resize(COUNT)
	generate()


func generate():
	pass


func play(_a: int, _b: int):
	pass


func solved() -> bool:
	return false


func label(i: int) -> String:
	return str(clues.get(i, ""))


func neighbor(i: int, d: int) -> int:
	var j: int = i + DIRS[d]
	return j if j >= 0 and j < COUNT and absi(i % N - j % N) < 2 else -1


## Grow a spanning tree from a random frontier. Every vertex participates.
func tree() -> PackedInt32Array:
	var result := PackedInt32Array()
	result.resize(COUNT)
	var frontier := [rng.randi_range(0, COUNT - 1)]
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
	return seen.size() == COUNT
