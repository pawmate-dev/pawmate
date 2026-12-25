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
signal plan_changed
signal plan_conflict
signal scores_changed
signal days_changed
signal periods_changed
signal day_conflict
signal plan_pending
signal changed
const Plan = preload("res://world/plan.gd")
signal connection
const API = preload("res://core/api.gd")
# Collaborators and data snapshot. Keys in `data`: role, server, token,
# pair_id, profile, partner_profile, history, outbox, draft, cursor,
# read_id, partner_read_id, unread, older, me, partner, world.
var api := API.new()
var realtime := preload("res://core/realtime.gd").new()
var vault := preload("res://core/vault.gd").new()
## Guest records stay separate until explicitly copied into this pairing.
const PERIOD_FILE := "user://periods.paw"
var period_starts := {}
var period_persistent := false
var period_locked := false
var periods_busy := false
var periods_failed := false
var data := {}
# Concurrency and lifecycle flags. Requests are serialized per pipeline
# to keep cursor/read-id updates ordered.
var online := false
var next_scores := 0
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

## Guest events live separately so signing out never reveals a pair's dates.
const GUEST_DAYS := "user://guest_days.paw"
var guest_days := []

## Serialize requests independently of chat. A slow server must not block chat delivery.
var days_busy := false
var days_failed := false


## Only a completed pairing can exchange queued edits with the server.
func paired_days() -> bool:
	return data.has("token") and not str(data.get("pair_id", "")).is_empty()


## Overlay the durable queue on the last server snapshot, including offline edits.
func countdowns() -> Array:
	if not data.has("token"):
		return guest_days
	var events: Array = data.get("shared_days", []).duplicate()
	for change in data.get("day_queue", []):
		var index := events.find_custom(func(item): return item.id == change.id)
		if change.get("deleted", false):
			if index >= 0:
				events.remove_at(index)
			continue
		var item: Dictionary = change.duplicate()
		item.version = int(change.version) + 1
		if index < 0:
			events.push_front(item)
		else:
			events[index] = item
	return events + data.get("countdowns", [])


## Match a private record by reference, so identical names and dates remain distinct.
## Shared updates carry the version displayed when the edit form was opened.
func change_day(original: Dictionary, event: String, date: String, share := false) -> bool:
	var local: Array = data.get("countdowns", []) if data.has("token") else guest_days
	var shared := data.has("token") and (original.is_empty() or original.has("id") or share)
	if not original.is_empty() and not original.has("id"):
		var index := local.find_custom(func(item): return is_same(item, original))
		if index < 0:
			day_conflict.emit()
			return true
		local.remove_at(index)
	if shared:
		var change := {
			"id": original.get("id", Crypto.new().generate_random_bytes(16).hex_encode()),
			"version": int(original.get("version", 0)),
			"event": event,
			"date": date,
			"deleted": event.is_empty(),
		}
		data.get_or_add("day_queue", []).append(change)
	elif not event.is_empty():
		var entry := {"event": event, "date": date}
		if original.is_empty() or original.has("pending_id") or share:
			entry.pending_id = original.get(
				"pending_id", Crypto.new().generate_random_bytes(16).hex_encode()
			)
		local.push_front(entry)
	if not data.has("token"):
		return vault.write(local, GUEST_DAYS)
	data.countdowns = local
	save()
	if shared:
		sync_days()
	return persistent


## Only dates created with the pairing notice or explicitly marked for sharing
## leave guest storage. Stable IDs keep a repeated transfer idempotent.
func adopt_guest_days():
	var private_days := []
	var queue := []
	for entry in guest_days:
		if entry.has("pending_id"):
			queue.push_front(
				{"id": entry.pending_id, "version": 0, "event": entry.event, "date": entry.date}
			)
		else:
			private_days.append(entry)
	if queue.is_empty():
		save()
		return
	data.day_queue = queue
	save()
	if persistent:
		vault.write(private_days, GUEST_DAYS)
	guest_days = private_days


## One acknowledged operation at a time makes retries after a lost response safe.
## Never apply a previous account's response after sign-out or recovery.
func sync_days():
	if days_busy or not paired_days() or not active or not online or api.revoked:
		return
	days_busy = true
	var snapshot := data
	var queue: Array = data.get_or_add("day_queue", [])
	var payload := {"revision": int(data.get("day_revision", 0))}
	if not queue.is_empty():
		payload.change = queue.front()
	var result = await api.request("countdowns/sync", payload)
	days_busy = false
	if not is_same(snapshot, data):
		return
	var failed := days_failed
	days_failed = not (
		result is Dictionary
		and result.has("revision")
		and (
			result.get("events") is Array
			or (not payload.has("change") and result.revision == payload.revision)
		)
	)
	if not days_failed and result.get("events") is Array:
		data.shared_days = result.events
		data.day_revision = int(result.revision)
		if payload.has("change"):
			queue.pop_front()
			if result.get("conflict", false):
				# Later edits based on the rejected version must not overwrite the partner.
				data.day_queue = queue.filter(func(op): return op.id != payload.change.id)
				day_conflict.emit()
		save()
		days_changed.emit()
	elif failed != days_failed:
		days_changed.emit()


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
	realtime.pose.connect(_partner_pose)
	realtime.disconnected.connect(func(): published.clear())
	var poll := Timer.new()
	poll.wait_time = 2
	poll.timeout.connect(sync)
	add_child(poll)
	poll.start()


## Never overwrite a previously saved file when its key is unavailable.
func load_periods():
	var saved = vault.read(PERIOD_FILE)
	period_locked = FileAccess.file_exists(PERIOD_FILE) and not saved is Dictionary
	period_persistent = not period_locked and vault.key.size() == 32
	if saved is Dictionary:
		period_starts = saved


## Pending toggles build on the last acknowledged version of each civil date.
func period_versions() -> Dictionary:
	var versions: Dictionary = data.get("period_versions", {}).duplicate()
	for change in data.get("period_queue", []):
		versions[change.date] = int(change.version) + 1
	return versions


## Never show another pairing's cached dates in guest mode.
func visible_periods() -> Dictionary:
	if not paired_days():
		return period_starts
	var versions := period_versions()
	var marked := {}
	for date in versions:
		if int(versions[date]) % 2 == 1:
			marked[date] = true
	return marked


## Save before sending so an interrupted request can be replayed safely.
func toggle_period(date: String):
	if paired_days():
		var version := int(period_versions().get(date, 0))
		data.get_or_add("period_queue", []).append({"date": date, "version": version})
		data.period_conflict = false
		save()
		periods_changed.emit()
		sync_periods()
		return
	if not period_starts.erase(date):
		period_starts[date] = true
	period_persistent = not period_locked and vault.write(period_starts, PERIOD_FILE)
	periods_changed.emit()


## Copy legacy dates only on explicit request. Keep the guest file intact.
func share_local_periods():
	if not paired_days():
		return
	var versions := period_versions()
	for date in period_starts:
		var version := int(versions.get(date, 0))
		if version % 2 == 0:
			data.get_or_add("period_queue", []).append({"date": date, "version": version})
	data.period_imported = true
	save()
	periods_changed.emit()
	sync_periods()


## A response belongs to one session only. On conflict discard dependent
## toggles for that date while preserving offline changes to other days.
func sync_periods():
	if periods_busy or not paired_days() or not active or not online or api.revoked:
		return
	periods_busy = true
	var snapshot := data
	var queue: Array = data.get_or_add("period_queue", [])
	var payload := {"revision": int(data.get("period_revision", 0))}
	if not queue.is_empty():
		payload.change = queue.front()
	var result = await api.request("periods/sync", payload)
	periods_busy = false
	if not is_same(snapshot, data):
		return
	var failed := periods_failed
	periods_failed = not (
		result is Dictionary
		and result.has("revision")
		and (
			result.get("versions") is Dictionary
			or (not payload.has("change") and result.revision == payload.revision)
		)
	)
	var first := not data.has("period_checked")
	data.period_checked = true
	if not periods_failed and result.get("versions") is Dictionary:
		data.period_versions = result.versions
		data.period_revision = int(result.revision)
		if payload.has("change"):
			queue.pop_front()
			if result.get("conflict", false):
				data.period_queue = queue.filter(func(op): return op.date != payload.change.date)
				data.period_conflict = true
		save()
		periods_changed.emit()
	elif failed != periods_failed or first:
		periods_changed.emit()


## The calendar distinguishes a server acknowledgement from an offline edit.
func period_status() -> String:
	if not paired_days():
		return "periodLocal" if period_persistent else "periodTemporary"
	if data.get("period_conflict", false):
		return "periodConflict"
	# A live request can succeed even on devices without a local vault.
	var pending: bool = not data.get("period_queue", []).is_empty()
	if periods_failed or not online or api.revoked:
		return "periodVolatile" if pending and not persistent else "periodOffline"
	if pending:
		return "periodChecking"
	return "periodShared" if data.has("period_checked") else "periodChecking"


## Unlocks the platform-backed key and loads the encrypted session, if
## any. `persistent` tells the UI whether writes are actually durable.
func restore():
	vault.unlock()
	load_periods()
	var events = vault.read(GUEST_DAYS)
	if events is Array:
		guest_days = events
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
	realtime.close()
	published.clear()
	api.token = credentials.get("access_token", credentials.get(role + "_token", ""))
	api.revoked = false
	days_failed = false
	periods_failed = false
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
	adopt_guest_days()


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
		var newly_paired: bool = data.pair_id.is_empty()
		data.pair_id = info.pair_id
		data.profile = info.get("profile", {})
		data.partner_profile = info.get("partner", {})
		data.invite = ""
		save()
		if newly_paired:
			changed.emit()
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
		sync_days()
		sync_periods()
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


## Stop networking on pause or loss of authentication. A datagram updates
## the same durable offline snapshot as a legacy room response.
func _process(_delta):
	if not active or not online or api.revoked:
		realtime.close()
		return
	realtime.poll()
	if realtime.ready:
		realtime.publish(data.get("me", []), float(data.get("me_facing", 0.)))


func _exit_tree():
	realtime.close()


func _partner_pose(point: Vector2, facing: float):
	var pos := [point.x, point.y]
	if (
		data.get("partner", []) != pos
		or not is_equal_approx(float(data.get("partner_facing", 0.)), facing)
	):
		data.partner = pos
		data.partner_facing = facing
		partner_changed = true
		schedule_save()


## Publishes our position only when it changed since the last accepted
## update, while still polling for the partner and world digest.
func room_tick():
	if room_busy or not active or not online or api.revoked or not data.has("me"):
		return
	room_busy = true
	var pos: Array = data.me
	var facing := float(data.get("me_facing", 0.0))
	var snapshot := data
	var payload := {"world": data.get("world", ""), "revision": data.get("revision", 0)}
	var pending: Dictionary = data.get("unsent_rounds", {})
	if pending or Time.get_ticks_msec() >= next_scores:
		payload.round_after = data.get("round_cursor", 0)
		next_scores = Time.get_ticks_msec() + 5000
		if pending:
			payload.round = pending.values().front()
	var current_state := [pos[0], pos[1], facing]
	var requested := Time.get_ticks_usec()
	if realtime.wants_offer():
		payload.realtime = true
	if not realtime.ready and published != current_state:
		payload.position = {"x": pos[0], "y": pos[1], "facing": facing}
	var result = await api.request("room", payload)
	if result is Dictionary and is_same(snapshot, data):
		if result.get("rounds") is Array:
			receive_scores(result.rounds)
		if result.get("world", "") != payload.world:
			realtime.close()
			layout_requested.emit(result.get("world", ""))
		elif active and not api.revoked and data.get("world", "") == payload.world:
			if payload.has("position"):
				published = current_state
			if payload.has("realtime"):
				realtime.open(api.server, result.get("realtime"))
			# Never rewind to an older HTTP snapshot after a datagram arrived.
			if result.has("partner") and realtime.last_received < requested:
				_partner_pose(
					Vector2(result.partner.x, result.partner.y),
					float(result.partner.get("facing", 0.))
				)
		if result.has("plan"):
			receive_plan(result.plan)
		elif data.get("pending_plan", false) and not data.has("conflict"):
			await publish_plan()
	room_busy = false


## Commit locally first, including when the network is unavailable. The next
## room poll checks for intervening writes before attempting publication.
func stage_plan(value: Dictionary, base: int):
	data.plan = Plan.Outdoor.migrate(value).duplicate()
	data.pending_plan = true
	data.revision = base
	save()
	plan_pending.emit()


## A lost PUT response is harmless if the acknowledged plan matches ours.
## Preserve divergent versions until the user explicitly resolves them.
func receive_plan(remote):
	if (
		not remote is Dictionary
		or not remote.get("cells") is Dictionary
		or not Plan.valid(Plan.Outdoor.migrate(remote.cells))
	):
		return
	if (
		not (remote.get("revision") is float or remote.get("revision") is int)
		or remote.revision <= data.get("revision", 0)
	):
		return
	remote.cells = Plan.Outdoor.migrate(remote.cells)
	if data.get("pending_plan", false) and data.plan != remote.cells:
		if data.get("conflict") != remote:
			data.conflict = remote
			save()
			plan_conflict.emit()
		return
	data.plan = remote.cells
	data.revision = int(remote.revision)
	data.erase("pending_plan")
	data.erase("conflict")
	save()
	plan_changed.emit()


## Resolve against the newest received revision. Another intervening edit
## still requires an explicit decision.
func resolve_plan(keep_local: bool):
	var remote: Dictionary = data.conflict
	data.erase("conflict")
	if keep_local:
		stage_plan(data.plan, int(remote.revision))
	else:
		data.erase("pending_plan")
		receive_plan(remote)


## One outstanding write per session. Further local edits made in flight
## remain queued against the acknowledged revision.
func publish_plan():
	var snapshot := data
	var cells: Dictionary = data.plan
	var revision := int(data.get("revision", 0))
	var response = await api.request(
		"room/plan", {"cells": cells, "revision": revision}, HTTPClient.METHOD_PUT
	)
	if (
		is_same(snapshot, data)
		and response is Dictionary
		and response.get("revision") == revision + 1
	):
		data.revision = revision + 1
		if data.plan == cells:
			data.erase("pending_plan")
		save()


## Reuse the authenticated transport and its size limit. The world layer
## verifies the GLB and digest before the bytes enter the encrypted cache.
func download_world():
	return await api.request("room/model", null, -1, "application/json", true)


## Fetch only uncached hashes after manifest validation. Failed transfers
## leave the last complete offline manifest intact. A locked vault still
## permits an in-memory preview for the lifetime of the scene.
func download_parts(index: Dictionary) -> Dictionary:
	var result := {}
	var snapshot := data
	var total := 0
	for sha in index.values():
		if result.has(sha):
			continue
		var path: String = "user://model-" + sha + ".paw"
		var raw = vault.read(path)
		if not raw is PackedByteArray or API.digest(raw) != sha:
			raw = await api.request("room/model/" + sha, null, -1, "application/json", true)
			if not is_same(snapshot, data) or not raw is PackedByteArray or API.digest(raw) != sha:
				return {}
			vault.write(raw, path)
		total += raw.size()
		if total > 33554432:
			return {}
		result[sha] = raw
	return result


## A local result stays in the encrypted outbox until its exact nonce comes
## back in the ordered stream. Replayed pages cannot double-count a win.
func receive_scores(rows: Array):
	var Play = preload("res://core/play.gd")
	if not data.has("games"):
		data.games = {}
	for row in rows:
		if (
			not row is Dictionary
			or not row.get("cursor") is float
			or row.cursor <= data.get("round_cursor", 0)
		):
			continue
		data.round_cursor = int(row.cursor)
		if row.get("game") not in Play.GAMES or row.get("mode") not in Play.MODES:
			continue
		if (
			not row.get("day") is String
			or not row.get("millis") is float
			or not row.get("nonce") is String
			or not row.has("outcome")
		):
			continue
		var partner: bool = row.get("role") != data.role
		if partner or not data.get("unsent_rounds", {}).erase(row.nonce):
			Play.accumulate(data.games, row, partner)
	if rows.size() >= 64:
		next_scores = 0
	save()
	scores_changed.emit()
