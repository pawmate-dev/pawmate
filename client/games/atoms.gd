## Each neighboring pair may share one bond. Satisfy every valence.
extends "res://games/puzzle.gd"
var solution: PackedInt32Array


func degree(bits: int) -> int:
	var count := 0
	for d in 4:
		count += (bits >> d) & 1
	return count


func generate():
	links = true
	paired_tap = true
	solution = tree()
	for i in COUNT:
		clues[i] = degree(solution[i])


func play(a: int, b: int):
	for d in 4:
		if neighbor(a, d) == b:
			values[a] ^= 1 << d
			values[b] ^= 1 << ((d + 2) % 4)


func solved() -> bool:
	for i in COUNT:
		if degree(values[i]) != clues[i]:
			return false
	return connected()
