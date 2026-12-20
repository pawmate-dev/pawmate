## Rotate all pipes into one connected network.
extends "res://games/puzzle.gd"
var solution: PackedInt32Array


func generate():
	links = true
	solution = tree()
	values = solution.duplicate()
	for i in COUNT:
		for step in rng.randi_range(0, 3):
			play(i, i)
	if solved():
		play(0, 0)


func play(a: int, _b: int):
	values[a] = (values[a] << 1 & 15) | (values[a] >> 3)


func solved() -> bool:
	return connected()
