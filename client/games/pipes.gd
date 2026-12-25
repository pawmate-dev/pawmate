## Rotate all pipes into one connected network.
extends "res://games/puzzle.gd"
var solution: PackedInt32Array

var source := 0
var wrap_edges := 0


## The marked water source can be anywhere in the network.
func load_level(record: Array):
	links = true
	values = PackedInt32Array(record[2])
	source = int(record[3])
	wrap_edges = int(record[4])
	solution = PackedInt32Array(record[5])


## Some advanced layouts continue through opposite edges of the board.
## Water propagation and the win check must use identical neighbours.
func neighbor(i: int, d: int) -> int:
	var j := super.neighbor(i, d)
	if j >= 0:
		return j
	if d % 2 == 1 and wrap_edges & 1:
		return i + (1 - width if d == 1 else width - 1)
	if d % 2 == 0 and wrap_edges & 2:
		return posmod(i + directions[d], cell_count)
	return -1


func generate():
	links = true
	solution = tree()
	values = solution.duplicate()
	for i in cell_count:
		for step in rng.randi_range(0, 3):
			play(i, i)
	if solved():
		play(0, 0)


func play(a: int, _b: int):
	values[a] = (values[a] << 1 & 15) | (values[a] >> 3)


func solved() -> bool:
	return connected()
