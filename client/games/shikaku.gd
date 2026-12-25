## Cut an integer rectangle recursively. Accept any exact cover with one
## matching clue per patch, even if it differs from the generated solution.
extends "res://games/puzzle.gd"
var solution := []
## Rectangles with one clue but the wrong area remain on the board so the
## player can see and revise them; the renderer draws them translucent.
var invalid := {}


## Keep clue placement independent of the accepted rectangle partition.
func load_level(record: Array):
	paired_tap = true
	# Negative cells are outside irregular boards and never accept input.
	if record.size() > 3:
		for cell in record[3]:
			values[int(cell)] = -1
	for patch in record[2]:
		clues[int(patch[2])] = int(patch[3])
		solution.append([int(patch[0]), int(patch[1])])


func generate():
	paired_tap = true
	cut(0, 0, width, width)


## Partition only along cuts leaving at least two squares on both sides.
## Every clue describes a rectangle of area >= 2, including thin strips.
func cut(x: int, y: int, w: int, h: int):
	var cuts: Array[Vector2i] = []
	for split in range(1, w):
		if split * h >= 2 and (w - split) * h >= 2:
			cuts.append(Vector2i(split, 0))
	for split in range(1, h):
		if split * w >= 2 and (h - split) * w >= 2:
			cuts.append(Vector2i(0, split))
	if cuts.is_empty() or (w * h <= 8 and rng.randf() < .6):
		clues[(y + rng.randi_range(0, h - 1)) * width + x + rng.randi_range(0, w - 1)] = w * h
		solution.append([y * width + x, (y + h - 1) * width + x + w - 1])
		return
	var split := cuts[rng.randi_range(0, cuts.size() - 1)]
	if split.x:
		cut(x, y, split.x, h)
		cut(x + split.x, y, w - split.x, h)
	else:
		cut(x, y, w, split.y)
		cut(x, y + split.y, w, h - split.y)


func play(a: int, b: int):
	if values[a] < 0:
		return
	if values[a]:
		var old := values[a]
		for i in cell_count:
			if values[i] == old:
				values[i] = 0
				regions[i] = 0
		invalid.erase(old)
		return
	var cells := []
	var clue := -1
	for y in range(floori(mini(a, b) / float(width)), floori(maxi(a, b) / float(width)) + 1):
		for x in range(mini(a % width, b % width), maxi(a % width, b % width) + 1):
			var i := y * width + x
			if values[i]:
				return
			if clues.has(i):
				if clue >= 0:
					return
				clue = i
			cells.append(i)
	if clue < 0:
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
	if clues.get(clue) != cells.size():
		invalid[clue + 1] = true


func solved() -> bool:
	return 0 not in values and invalid.is_empty()
