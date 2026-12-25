## Seed non-touching kings, then grow five contiguous districts around them.
extends "res://games/puzzle.gd"
var solution := []


## Keep the supplied colour regions, including disconnected visual corners.
func load_level(record: Array):
	regions = PackedInt32Array(record[2])
	for col in record[3]:
		solution.append(int(col))


## Every district must hold at least two cells. Reserve one neighbour for each
## seed before the growth phase so no district can be surrounded while still
## a singleton; retry seeds if those reservations collide.
func generate():
	while true:
		solution.clear()
		regions.fill(0)
		for y in width:
			var options := []
			for x in width:
				if x not in solution and (not y or absi(x - solution.back()) > 1):
					options.append(x)
			if not options:
				break
			solution.append(options[rng.randi_range(0, options.size() - 1)])
		if solution.size() < width:
			continue
		var frontier := []
		for y in width:
			var i: int = y * width + solution[y]
			regions[i] = y + 1
		var complete := true
		for y in width:
			var i: int = y * width + solution[y]
			var start := rng.randi_range(0, 3)
			var grown := false
			for d in 4:
				var j := neighbor(i, (start + d) % 4)
				if j >= 0 and not regions[j]:
					regions[j] = y + 1
					grown = true
					break
			if not grown:
				complete = false
				break
		if not complete:
			continue
		for i in cell_count:
			if regions[i] == 0:
				continue
			for d in 4:
				var j := neighbor(i, d)
				if j >= 0 and not regions[j]:
					frontier.append(i)
					break
		while frontier:
			var k := rng.randi_range(0, frontier.size() - 1)
			var i: int = frontier[k]
			var start := rng.randi_range(0, 3)
			frontier.remove_at(k)
			for d in 4:
				var j := neighbor(i, (start + d) % 4)
				if j >= 0 and not regions[j]:
					regions[j] = regions[i]
					frontier.append(j)
					frontier.append(i)
					break
		return


func play(a: int, _b: int):
	values[a] ^= 1


func label(i: int) -> String:
	return "♛" if values[i] else str(regions[i])


func solved() -> bool:
	var districts := {}
	var cols := {}
	var previous := -2
	for y in width:
		var found := -1
		for x in width:
			var i := y * width + x
			if not values[i]:
				continue
			if found >= 0 or absi(previous - x) < 2 or districts.has(regions[i]) or cols.has(x):
				return false
			districts[regions[i]] = true
			cols[x] = true
			found = x
		if found < 0:
			return false
		previous = found
	return true
