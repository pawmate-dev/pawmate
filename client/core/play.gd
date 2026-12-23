## One reliable QUIC event stream per pair. The inviter orders co-op moves
## and replays race inputs on a second board before declaring a winner.
extends Node
signal changed
signal offered
signal gesture(action: String)
const Catalog = preload("res://games/catalog.gd")
var record: Array = []
const GAMES = {
	"shikaku": preload("res://games/shikaku.gd"),
	"arrows": preload("res://games/arrows.gd"),
	"kings": preload("res://games/kings.gd"),
	"pipes": preload("res://games/pipes.gd"),
	"snap": preload("res://games/snap.gd"),
	"atoms": preload("res://games/atoms.gd"),
	"mambo": preload("res://games/mambo.gd"),
	"mosaic": preload("res://games/mosaic.gd")
}
const MODES = ["solo", "coop", "race"]
const GESTURES = ["kiss", "hug", "holdHands", "release"]
var session
var transport
var phase := "idle"
var game := "shikaku"
var mode := "solo"
var difficulty := 0
var number := 0
var host := false
var board
var rival
var started := 0
var result := ""
var elapsed := 0
var guest := {}
var demo := true
var timeout := 0
var staging: Thread


func mount(state):
	session = state
	transport = state.realtime
	transport.game_event.connect(receive)
	transport.disconnected.connect(disconnected)
	var saved = state.vault.read("user://guest-games.paw")
	if saved is Dictionary:
		guest = saved
	if is_inside_tree() and FileAccess.file_exists(Catalog.PACK):
		prepare_library()


## Let the island render before decoding badges. Each frame prepares at
## most one texture, and an early click can populate the same cache first.
func prepare_library():
	if OS.has_feature("android") and not Catalog.backing:
		staging = Thread.new()
		if staging.start(Catalog.stage_pack) == OK:
			while staging.is_alive():
				await get_tree().process_frame
				if not is_inside_tree():
					return
			Catalog.use_staged_pack(staging.wait_to_finish())
		staging = null
	for id in GAMES:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		Catalog.sprite("dark_" + id)


## Join only at shutdown if the app is closed during the initial copy.
func _exit_tree():
	if staging and staging.is_started():
		staging.wait_to_finish()
		staging = null


func history() -> Dictionary:
	if demo:
		return guest
	if not session.data.has("games"):
		session.data.games = {}
	return session.data.games


## Store daily aggregates only. Never include chat, identities or access codes.
func finish(outcome: String, msec: int):
	if phase != "playing":
		return
	phase = "done"
	elapsed = clampi(msec, 1, 86400000)
	result = outcome
	var date := Time.get_date_string_from_system()
	var row := {
		"nonce": Crypto.new().generate_random_bytes(16).hex_encode(),
		"day": date,
		"game": game,
		"mode": mode,
		"outcome": outcome,
		"millis": elapsed
	}
	accumulate(history(), row, false)
	if demo:
		session.vault.write(guest, "user://guest-games.paw")
	else:
		if not session.data.has("unsent_rounds"):
			session.data.unsent_rounds = {}
		session.data.unsent_rounds[row.nonce] = row
		session.save()
	changed.emit()


func send(action: String, fields := []) -> bool:
	return (
		not demo
		and transport.send_event(
			(
				("p1|%d|%s" % [number, action] + ("|" + "|".join(fields) if fields else ""))
				. to_utf8_buffer()
			)
		)
	)


func pose(action: String) -> bool:
	return demo or send("pose", [action])


func start(id: String, kind: String, level := 0):
	leave()
	game = id
	mode = kind
	difficulty = clampi(level, 0, 2)
	number = randi_range(1, 2147483646)
	host = true
	record = Catalog.level(game, difficulty, number)
	var invitation := [game, mode, str(difficulty)]
	if record:
		invitation.append(str(record.hash()))
	if mode == "solo":
		begin()
	elif send("invite", invitation):
		phase = "waiting"
		timeout = Time.get_ticks_msec() + 25000
		changed.emit()
	else:
		stop()


func accept():
	if phase != "offer":
		return
	if send("accept", [str(record.hash())] if record else []):
		begin()
	else:
		stop()


func begin():
	board = GAMES[game].new(number, difficulty, record)
	rival = GAMES[game].new(number, difficulty, record) if mode == "race" and host else null
	phase = "playing"
	started = Time.get_ticks_msec()
	changed.emit()


func leave():
	if phase in ["waiting", "offer", "playing"] and mode != "solo":
		send("leave")
	phase = "idle"
	board = null
	rival = null
	record = []


func stop():
	phase = "unavailable"
	changed.emit()


func disconnected():
	gesture.emit("release")
	if mode != "solo" and phase in ["waiting", "playing", "offer"]:
		stop()


func _process(_delta):
	if phase in ["waiting", "offer"] and Time.get_ticks_msec() > timeout:
		send("leave")
		stop()


## Co-op guests wait for the ordered echo. Race guests render immediately.
func move(a: int, b: int, remote := false):
	if phase != "playing":
		return
	if mode != "solo" and (not remote or (mode == "coop" and host)):
		if not send("move", [str(a), str(b)]):
			stop()
			return
		if mode == "coop" and not host:
			return
	var puzzle = rival if remote and mode == "race" else board
	if not puzzle:
		return
	puzzle.play(a, b)
	if puzzle.solved() and host:
		var ms := Time.get_ticks_msec() - started
		var outcome := "complete"
		if mode == "race":
			outcome = "loss" if remote else "win"
		if (
			mode != "solo"
			and not send(
				"end", [str(ms), "complete" if mode == "coop" else ("win" if remote else "loss")]
			)
		):
			stop()
			return
		finish(outcome, ms)
	else:
		changed.emit()


## Accept only bounded indices and known plug-ins. The seed doubles as
## a round identifier so delayed moves cannot affect the next board.
func receive(packet: PackedByteArray):
	if demo or packet.size() > 96:
		return
	var fields := packet.get_string_from_ascii().split("|")
	if fields.size() < 3 or fields[0] != "p1" or not fields[1].is_valid_int():
		return
	var id := int(fields[1])
	var action := fields[2]
	if action == "pose" and fields.size() == 4 and fields[3] in GESTURES:
		gesture.emit(fields[3])
		return
	dispatch(id, action, fields)


## Ignore stale sessions and invalid cell indices before touching puzzle state.
func dispatch(id: int, action: String, fields: PackedStringArray):
	if action == "invite" and fields.size() in [6, 7] and phase == "idle":
		if fields[3] not in GAMES or fields[4] not in ["coop", "race"] or id < 1 or id > 2147483646:
			return
		if fields[5] not in ["0", "1", "2"]:
			return
		number = id
		difficulty = int(fields[5])
		host = false
		game = fields[3]
		mode = fields[4]
		# Never deserialize levels from peers. When exports differ, use
		# the same seeded fallback on both ends before accepting moves.
		record = Catalog.level(game, difficulty, number) if fields.size() == 7 else []
		if record and str(record.hash()) != fields[6]:
			record = []
		phase = "offer"
		timeout = Time.get_ticks_msec() + 25000
		offered.emit()
		return
	if id != number or mode == "solo":
		return
	if action == "leave" and phase in ["waiting", "offer", "playing"]:
		stop()
	elif action == "accept" and host and phase == "waiting":
		if fields.size() == 3:
			record = []
		elif fields.size() != 4 or fields[3] != str(record.hash()):
			return
		begin()
	elif phase == "playing" and fields.size() == 5:
		if action == "move":
			for i in [3, 4]:
				if (
					not fields[i].is_valid_int()
					or int(fields[i]) < 0
					or int(fields[i]) >= board.cell_count
				):
					return
			move(int(fields[3]), int(fields[4]), true)
		elif action == "end" and not host and fields[3].is_valid_int():
			if fields[4] in (["win", "loss"] if mode == "race" else ["complete"]):
				finish(fields[4], clampi(int(fields[3]), 1, 86400000))


## The pending device already counted its result. Other devices rebuild
## identical daily totals from the authenticated role and ordered cursor.
static func accumulate(days: Dictionary, row: Dictionary, partner: bool):
	if not days.has(row.day):
		days[row.day] = {}
	var key: String = row.game + "_" + row.mode + ("_partner" if partner else "")
	var stats: Dictionary = days[row.day].get(key, {"plays": 0, "best": 0, "wins": 0, "losses": 0})
	stats.plays += 1
	if row.outcome == "loss":
		stats.losses += 1
	else:
		if row.outcome == "win":
			stats.wins += 1
		if not stats.best or row.millis < stats.best:
			stats.best = int(row.millis)
	days[row.day][key] = stats
