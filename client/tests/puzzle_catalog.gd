## Replay the supplied board answers through public moves. Use -- --all
## for the full pack, or sample each tier in the normal smoke suite.
extends SceneTree
const Play = preload("res://core/play.gd")
const Catalog = preload("res://games/catalog.gd")


func _initialize():
	if not Catalog.available():
		quit()
		return
	# Exercise the APK path on desktop too, including a reader already in use.
	var worker := Thread.new()
	assert(worker.start(Catalog.stage_pack) == OK)
	assert(Catalog.use_staged_pack(worker.wait_to_finish()))
	var total := 0
	for id in Play.GAMES:
		assert(Catalog.sprite(id))
		for tier in 3:
			var count := int(
				Catalog.archive.read_file("%s/%d/count" % [id, tier]).get_string_from_utf8()
			)
			assert(count > 0)
			var step := 1 if "--all" in OS.get_cmdline_user_args() else maxi(1, count / 10)
			for index in range(0, count, step):
				var record := Catalog.level(id, tier, index)
				var board = Play.GAMES[id].new(index, tier, record)
				if board.solved() or not solve(id, board):
					printerr("Failed replay ", id, " ", tier, " ", index)
					quit(1)
					return
				total += 1
		print(id, " verified through ", total)
	quit()


## Exercise actions in their real order, including multi-turn pipes,
## double bridges and complete bent-arrow paths.
func solve(id: String, board) -> bool:
	match id:
		"shikaku", "mosaic":
			for pair in board.solution:
				board.play(pair[0], pair[1])
		"snap", "arrows":
			for i in board.solution:
				board.play(i, i)
		"atoms":
			for edge in board.solution:
				for n in board.solution[edge]:
					board.play(edge.x, edge.y)
		"mambo", "pipes":
			for i in board.cell_count:
				for j in 4:
					if board.values[i] == board.solution[i]:
						break
					board.play(i, i)
		"kings":
			var districts := {}
			for region in board.regions:
				districts[region] = districts.get(region, 0) + 1
			assert(not districts.values().has(1))
			for y in board.height:
				var pos: int = y * board.width + board.solution[y]
				board.play(pos, pos)
	return board.solved()
