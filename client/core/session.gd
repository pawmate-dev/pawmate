# Session and offline-capable business state for a paired couple.
#
# All persistent state lives in one encrypted dictionary written through
# Vault. The server remains authoritative for messages, read receipts
# and room occupancy; the outbox and cached partner position make the
# client usable while offline.
extends Node

# Emitted when the server reports a different world digest than the client
# requested; main.gd handles the actual download in the UI layer.
signal layout_requested(digest: String)
signal changed
signal connection
const API = preload("res://core/api.gd")
# Collaborators and data snapshot. Keys in `data`: role, server, token,
# pair_id, profile, partner_profile, history, outbox, draft, cursor,
# read_id, partner_read_id, unread, older, me, partner, world.
var api := API.new()
var vault := preload("res://core/vault.gd").new()
var data := {}
# Concurrency and lifecycle flags. Requests are serialized per pipeline
# to keep cursor/read-id updates ordered.
var online := false
var busy := false
var sending := false
var persistent := false
var room_busy := false
# Last room position successfully acknowledged by the server, and the
# current reported world digest so change detection is cheap.
var published := []
var partner_changed := false
var active := true
var save_pending := false


## Debounces frequent edits (typing, dragging) into a single encrypted
## write roughly two thirds of a second after the last change.
func schedule_save():
	if save_pending:
		return
	save_pending = true
	await get_tree().create_timer(.65).timeout
	save_pending = false
	save()


## Starts the periodic revalidation timer. Polling is paused implicitly
## while offline or inactive; sync() is also callable on demand.
func _ready():
	add_child(api)
	var poll := Timer.new()
	poll.wait_time = 2
	poll.timeout.connect(sync)
	add_child(poll)
	poll.start()


## Unlocks the platform-backed key and loads the encrypted session, if
## any. `persistent` tells the UI whether writes are actually durable.
func restore():
	vault.unlock()
	var saved = vault.read()
	if saved is Dictionary:
		data = saved
		api.token = data.token
		api.server = data.server
		persistent = true


## Encrypts and atomically replaces the session file. Tokens are never
## written without an unlocked key.
func save():
	if data.has("token"):
		persistent = vault.write(data)


## Initializes a brand new session from pairing credentials. Existing
## history is intentionally reset because this is a new pairing.
func start(credentials: Dictionary, role: String):
	api.token = credentials.get("access_token", credentials.get(role + "_token", ""))
	api.revoked = false
	data = {
		"role": role,
		"server": api.server,
		"token": api.token,
		"pair_id": credentials.get("pair_id", ""),
		"invite": credentials.get("invite_url", ""),
		"recovery": credentials.get("recovery_code", ""),
		"history": [],
		"outbox": [],
		"draft": "",
		"cursor": 0,
		"unread": 0,
		"read_id": 0,
		"partner_read_id": 0,
		"older": false,
		"me_facing": PI / 4.0,
		"partner_facing": PI / 4.0
	}
	save()


## Revalidates the session, pulls new messages and flushes the outbox.
## The initial call also fills pair/profile metadata because restored
## sessions may predate those fields being cached locally.
func sync():
	if busy or not active or api.token.is_empty() or api.revoked:
		return
	busy = true
	var was_online := online
	if not online or data.pair_id.is_empty() or not data.has("profile"):
		var info = await api.request("pairing/session")
		online = info is Dictionary
		if not online or info.status != "paired":
			busy = false
			connection.emit()
			return
		data.pair_id = info.pair_id
		data.profile = info.get("profile", {})
		data.partner_profile = info.get("partner", {})
		data.invite = ""
		save()
	var page = await api.request("chat/messages?limit=50&after_id=" + str(int(data.cursor)))
	online = page is Dictionary
	if online:
		var dirty: bool = (
			not page.messages.is_empty()
			or data.unread != page.unread_count
			or data.partner_read_id != page.partner_read_id
		)
		if data.cursor == 0:
			data.older = page.has_more
		for message in page.messages:
			merge(message)
			data.cursor = int(message.id)
		data.unread = int(page.unread_count)
		data.partner_read_id = int(page.partner_read_id)
		data.read_id = maxi(data.read_id, int(page.read_id))
		if dirty:
			save()
			changed.emit()
		if not was_online:
			for item in data.outbox:
				item.failed = false
		flush()
	if was_online != online or api.revoked:
		connection.emit()
	busy = false


## Inserts a server message once, ordered by numeric id. Duplicate
## delivery is expected from polling and retries.
func merge(message: Dictionary):
	for entry in data.history:
		if entry.id == message.id:
			return
	data.history.append(message)
	data.history.sort_custom(func(a, b): return a.id < b.id)


## Loads one page of messages older than the current oldest entry.
func older():
	if busy or data.history.is_empty():
		return
	busy = true
	var page = await api.request("chat/messages?limit=50&before_id=" + str(int(data.history[0].id)))
	if page is Dictionary:
		for item in page.messages:
			merge(item)
		data.older = page.has_more
		save()
		changed.emit()
	busy = false


## Adds an outgoing message (text or attachment) to the durable outbox
## with a random client id for server-side idempotency, then flushes.
func enqueue(item: Dictionary):
	item.client_id = Crypto.new().generate_random_bytes(16).hex_encode()
	item.failed = false
	item.sender = data.role
	item.created_at = Time.get_datetime_string_from_system(true)
	data.outbox.append(item)
	save()
	changed.emit()
	flush()


## Sends queued outbox items in order. On transport failure the head
## item is marked failed and kept for the user to retry; processed
## items are removed immediately so offline drafts survive restarts.
func flush():
	if sending or not online or api.revoked:
		return
	sending = true
	while not data.outbox.is_empty():
		var item = data.outbox.front()
		if item.failed:
			break
		var message
		if item.has("data"):
			message = await api.upload(item)
		else:
			message = await api.request(
				"chat/messages", {"client_id": item.client_id, "text": item.text}
			)
		if not message is Dictionary:
			item.failed = true
			if api.last_status == 0:
				online = false
				connection.emit()
		else:
			merge(message)
			data.outbox.pop_front()
		save()
		changed.emit()
		if item.failed:
			break
	sending = false


## Publishes our position only when it changed since the last accepted
## update, while still polling for the partner and world digest.
func room_tick():
	if room_busy or not active or not online or api.revoked or not data.has("me"):
		return
	room_busy = true
	var pos: Array = data.me
	var facing := float(data.get("me_facing", 0.0))
	var payload := {"world": data.get("world", "")}
	var current_state := [pos[0], pos[1], facing]
	if published != current_state:
		payload.position = {"x": pos[0], "y": pos[1], "facing": facing}
	var result = await api.request("room", payload)
	if result is Dictionary:
		if result.get("world", "") != payload.world:
			layout_requested.emit(result.get("world", ""))
		else:
			published = current_state
		if result.has("partner"):
			var partner_pos := [result.partner.x, result.partner.y]
			var partner_facing := float(result.partner.get("facing", 0.0))
			if (
				data.get("partner", []) != partner_pos
				or not is_equal_approx(float(data.get("partner_facing", 0.0)), partner_facing)
			):
				data.partner = partner_pos
				data.partner_facing = partner_facing
				partner_changed = true
				schedule_save()
	room_busy = false
