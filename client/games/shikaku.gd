## Cut an integer rectangle recursively. Accept any exact cover with one
## matching clue per patch, even if it differs from the generated solution.
extends "res://games/puzzle.gd"
var solution := []


func generate():
	paired_tap = true
	cut(0, 0, N, N)


func cut(x: int, y: int, w: int, h: int):
	if w * h <= 2 or (w * h <= 6 and rng.randf() < .6):
		clues[(y + rng.randi_range(0, h - 1)) * N + x + rng.randi_range(0, w - 1)] = w * h
		solution.append([y * N + x, (y + h - 1) * N + x + w - 1])
	elif h == 1 or (w > 1 and rng.randf() < .5):
		var split := rng.randi_range(1, w - 1)
		cut(x, y, split, h)
		cut(x + split, y, w - split, h)
	else:
		var split := rng.randi_range(1, h - 1)
		cut(x, y, w, split)
		cut(x, y + split, w, h - split)


func play(a: int, b: int):
	if values[a]:
		var old := values[a]
		for i in COUNT:
			if values[i] == old:
				values[i] = 0
				regions[i] = 0
		return
	var cells := []
	var clue := -1
	for y in range(floori(mini(a, b) / 5.), floori(maxi(a, b) / 5.) + 1):
		for x in range(mini(a % N, b % N), maxi(a % N, b % N) + 1):
			var i := y * N + x
			if values[i]:
				return
			if clues.has(i):
				if clue >= 0:
					return
				clue = i
			cells.append(i)
	if clues.get(clue) != cells.size():
		return
	var colors := [1, 2, 3, 4, 5, 6, 7, 8]
	for i in cells:
		for d in 4:
			var j := neighbor(i, d)
			if j >= 0:
				colors.erase(regions[j])
	for i in cells:
		values[i] = clue + 1
		regions[i] = colors.front() if colors else 1


func solved() -> bool:
	return 0 not in values
