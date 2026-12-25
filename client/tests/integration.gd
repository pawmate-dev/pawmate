# End-to-end integration test against a temporary Go server.
#
# Exercises pairing, room sync, chat with offline outbox, attachment
# round-trip, read receipts, device revocation and recovery using the
# real Api/Session/Assets/Room scripts. Requires a loopback server URL.
extends SceneTree
const Play = preload("res://core/play.gd")

const API = preload("res://core/api.gd")
const Session = preload("res://core/session.gd")
const Assets = preload("res://world/assets.gd")
const Room = preload("res://world/room.gd")


## Drive offline changes through the same API as periodic synchronization.
func verify_countdowns(alice, bob):
	for session in [alice, bob]:
		session.active = false
		while session.days_busy:
			await process_frame
	assert(alice.countdowns().size() == 1 and alice.countdowns()[0].event == "Trip")
	await poll_days(alice)
	await poll_days(bob)
	assert(bob.countdowns()[0].event == "Trip")
	bob.change_day(bob.countdowns()[0], "Holiday", "2028-03-01")
	await poll_days(bob)
	alice.change_day(alice.countdowns()[0], "", "")
	await poll_days(alice)
	assert(alice.countdowns()[0].event == "Holiday")
	alice.change_day(alice.countdowns()[0], "", "")
	await poll_days(alice)
	await poll_days(bob)
	assert(bob.countdowns().is_empty())
	alice.active = true
	bob.active = true


## Keep the background poller from racing deterministic assertions.
func poll_days(session):
	session.active = true
	await session.sync_days()
	session.active = false
	assert(not session.days_failed and session.data.day_queue.is_empty())


## Drive both devices manually, including simultaneous marks and a stale retry.
func verify_periods(alice, bob):
	for session in [alice, bob]:
		session.active = false
		while session.periods_busy:
			await process_frame
	var date := "2028-02-29"
	alice.period_starts = {"2027-12-01": true}
	assert(alice.visible_periods().is_empty())
	alice.toggle_period(date)
	bob.toggle_period(date)
	var stale = alice.data.period_queue.duplicate(true)
	await poll_periods(alice)
	await poll_periods(bob)
	assert(bob.visible_periods() == {date: true})
	bob.toggle_period(date)
	await poll_periods(bob)
	alice.data.period_queue = stale
	await poll_periods(alice)
	assert(alice.visible_periods().is_empty() and alice.data.period_conflict)
	alice.toggle_period(date)
	await poll_periods(alice)
	await poll_periods(bob)
	assert(bob.visible_periods().has(date))
	alice.share_local_periods()
	await poll_periods(alice)
	await poll_periods(bob)
	assert(bob.visible_periods().has("2027-12-01") and bob.countdowns().is_empty())
	alice.active = true
	bob.active = true


## Retry until a background poll releases the busy guard and state arrives.
func sync_until(session, condition: Callable, timeout := 5000):
	var deadline := Time.get_ticks_msec() + timeout
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await session.sync()
		await process_frame
	assert(condition.call())


## One queued operation is acknowledged in each request.
func poll_periods(session):
	session.active = true
	await session.sync_periods()
	session.active = false
	assert(not session.periods_failed and session.data.period_queue.is_empty())


## Deferred entry point; reads the server address from user args.
func _initialize():
	check.call_deferred()


## Full two-session flow. Prints 'Integration passed' on success.
func check():
	var address := OS.get_cmdline_user_args()[0]
	assert(address.begins_with("http://127.0.0.1:"))
	assert(API.normalize(address) == address)
	var alice := Session.new()
	var bob := Session.new()
	for session in [alice, bob]:
		root.add_child(session)
		session.api.server = address
		session.active = false
	alice.vault.key = Crypto.new().generate_random_bytes(32)
	var avatar := Image.create(16, 16, false, Image.FORMAT_RGB8).save_png_to_buffer()
	var profile := {"nickname": "Cat", "avatar_base64": Marshalls.raw_to_base64(avatar)}
	var invite = await alice.api.request(
		"pairing/invites", {"server_url": address, "profile": profile}
	)
	assert(invite is Dictionary)
	# A guest date must survive creating an invitation and waiting for acceptance.
	alice.guest_days = [{"event": "Private", "date": "2027-01-01"}]
	alice.change_day({}, "Trip", "2028-02-29")
	var pending_id: String = alice.guest_days.front().pending_id
	alice.start(invite, "inviter")
	assert(alice.guest_days.size() == 1 and alice.guest_days.front().event == "Private")
	assert(alice.data.day_queue.front().id == pending_id)
	var link := API.invitation(invite.invite_url)
	assert(link.server == address)
	profile.nickname = "Rabbit"
	var accepted = await bob.api.request(
		"pairing/invites/redeem", {"profile": profile, "code": link.code}
	)
	assert(accepted is Dictionary)
	bob.start(accepted, "invitee")
	for session in [alice, bob]:
		session.active = true
		await session.sync()
		assert(session.online)
	assert(alice.data.pair_id == bob.data.pair_id)
	await verify_countdowns(alice, bob)
	await verify_periods(alice, bob)
	var model = await alice.download_world()
	var digest := API.digest(model)
	var manifest := Assets.catalog(model)
	if not manifest.is_empty():
		assert(manifest.has("pot") and manifest.has("world"))
		await verify_bootstrap(alice, digest)
		var pieces := await alice.download_parts(manifest)
		assert(pieces.has(manifest.pot))
		var restored := Assets.cached(model, digest, alice.vault)
		assert(restored and restored.has_node("pot"))
		restored.free()
		# Poison the address to prove the second read is entirely local.
		alice.api.server = "http://127.0.0.1:1"
		assert(await alice.download_parts(manifest) == pieces)
		alice.api.server = address
		model = pieces[manifest.pot]
	var layout := (
		Assets.decode(model, API.digest(model))
		if manifest.is_empty()
		else Assets.cached(await alice.download_world(), digest, alice.vault)
	)
	var room := Room.new()
	root.add_child(room)
	assert(room.install(layout, "inviter", {}))
	assert(room.player and room.partner)
	# Read the actual authenticated fixture back from encrypted storage.
	assert(alice.vault.write(model, "user://home.paw"))
	var cached: PackedByteArray = alice.vault.read("user://home.paw")
	assert(Assets.decode(cached, "wrong") == null)
	var malformed := cached.duplicate()
	malformed.encode_u32(20 + malformed.decode_u32(12), 0)
	assert(Assets.decode(malformed, API.digest(malformed)) == null)
	var kit := Assets.bundled()
	assert(kit and room.install(kit, "inviter", {}))
	assert(room.building.find_child("pot", true, false))
	alice.data.world = digest
	bob.data.world = digest
	alice.data.me = [3, 4]
	alice.data.me_facing = 1.25
	bob.data.me = [7, 5]
	bob.data.me_facing = -0.75
	await alice.room_tick()
	await bob.room_tick()
	await alice.room_tick()
	assert(bob.data.partner == [3.0, 4.0])
	assert(is_equal_approx(float(bob.data.partner_facing), 1.25))
	await verify_realtime(alice, bob)
	assert(alice.data.partner == [7.0, 5.0])
	var edited := preload("res://world/plan.gd").initial()
	edited.erase("0,3,f")
	edited.erase("1,3,f")
	edited.erase("0,10,f")
	edited["town"] = "4123"
	edited["town:0:3"] = "table1"
	edited["groceries"] = "101100"
	alice.stage_plan(edited, 0)
	await alice.room_tick()
	assert(alice.data.revision == 1)
	await bob.room_tick()
	assert(bob.data.plan == alice.data.plan)
	bob.stage_plan({"0,0,f": "floor"}, 0)
	await bob.room_tick()
	assert(bob.data.has("conflict"))
	bob.resolve_plan(false)
	assert(bob.data.plan == alice.data.plan)
	assert(is_equal_approx(float(alice.data.partner_facing), -0.75))
	alice.online = false
	alice.stage_plan({"1,1,f": "bed1"}, 1)
	await alice.room_tick()
	assert(alice.vault.read().pending_plan)
	alice.online = true
	await alice.room_tick()
	assert(alice.data.revision == 2 and not alice.data.has("pending_plan"))
	await bob.room_tick()
	assert(bob.data.plan == alice.data.plan)
	alice.online = false
	alice.enqueue({"text": "你好"})
	assert(alice.vault.read().outbox.size() == 1)
	await sync_until(alice, func(): return alice.data.outbox.is_empty())
	while alice.sending:
		await process_frame
	assert(alice.data.outbox.is_empty())
	await sync_until(bob, func(): return bob.data.history.size() >= 1)
	assert(bob.data.history.size() == 1 and bob.data.unread == 1)
	var read = await bob.api.request("chat/read", {"message_id": int(bob.data.history[0].id)})
	assert(read.read_id == 1)
	# Use the real queue, then render the partner's history via the
	# authenticated attachment endpoint even for legacy Android IDs.
	alice.enqueue({"kind": "image", "name": "image%3A24648", "data": avatar})
	alice.enqueue({"text": "after photo"})
	while alice.sending:
		await process_frame
	assert(alice.data.outbox.is_empty())
	await sync_until(bob, func(): return bob.data.history.size() >= 3)
	assert(bob.data.history.size() == 3 and bob.data.history[2].text == "after photo")
	var photo: Dictionary = bob.data.history[1]
	var view := ChatAttachmentView.new(
		{"l10n": AppLocalizations.load_locale("zh")}, bob, photo.attachment
	)
	root.add_child(view)
	while not view.image_loaded and not view.image_failed:
		await process_frame
	assert(view.image_loaded and view.image_bytes == avatar)
	view.queue_free()
	var code = await alice.api.request("pairing/devices/login-codes", {})
	var other := API.new()
	root.add_child(other)
	other.server = address
	var login = await other.request(
		"pairing/devices/login-codes/redeem", {"code": code.code, "device_name": "tablet"}
	)
	other.token = login.access_token
	var devices = await alice.api.request("pairing/devices")
	for device in devices.devices:
		if not device.current:
			await alice.api.request("pairing/devices/" + device.id, null, HTTPClient.METHOD_DELETE)
	await other.request("pairing/session")
	assert(other.revoked)
	var recovered = await bob.api.request("pairing/recover", {"recovery_code": bob.data.recovery})
	assert(recovered is Dictionary and recovered.role == "invitee")
	print("Integration passed")
	quit()


## No HTTP polls between sending and receiving these updates. Test both
## directions, including the ordered stream while poses change.
func verify_realtime(alice, bob):
	var deadline := Time.get_ticks_msec() + 4000
	while not (alice.realtime.ready and bob.realtime.ready) and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(alice.realtime.ready and bob.realtime.ready)
	await verify_games(alice, bob)
	var inputs := []
	var events := []
	bob.realtime.game_input.connect(func(_seq, packet): inputs.append(packet))
	alice.realtime.game_event.connect(func(packet): events.append(packet))
	var started := Time.get_ticks_usec()
	alice.data.me = [3.25, 4.25]
	assert(alice.realtime.send_input(PackedByteArray([1, 0, 2])))
	assert(bob.realtime.send_event(PackedByteArray([3])))
	assert(bob.realtime.send_event(PackedByteArray([4])))
	while Time.get_ticks_usec() - started < 1500000:
		await process_frame
		if bob.data.partner == alice.data.me and inputs.size() > 0 and events.size() == 2:
			break
	assert(bob.data.partner == alice.data.me)
	assert(inputs == [PackedByteArray([1, 0, 2])])
	assert(events == [PackedByteArray([3]), PackedByteArray([4])])
	assert(not alice.realtime.send_input(PackedByteArray()))
	print("QUIC loopback verified in ", (Time.get_ticks_usec() - started) / 1000., " ms")
	# A client that loses UDP must still publish via HTTP. The other end
	# stays on QUIC, including after the first client receives a new ticket.
	alice.realtime.close()
	assert(not alice.realtime.send_event(PackedByteArray([5])))
	alice.data.me = [3.5, 4.5]
	await alice.room_tick()
	assert(not alice.realtime.ready)
	deadline = Time.get_ticks_msec() + 1500
	while bob.data.partner != alice.data.me and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(bob.data.partner == alice.data.me)
	alice.realtime.retry_at = 0
	await alice.room_tick()
	deadline = Time.get_ticks_msec() + 4000
	while not alice.realtime.ready and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(alice.realtime.ready)
	alice.data.me = [3.75, 4.75]
	deadline = Time.get_ticks_msec() + 1500
	while bob.data.partner != alice.data.me and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(bob.data.partner == alice.data.me)


## Exchange invitations, co-op echoes, race results and poses over real QUIC.
func verify_games(alice, bob):
	var a = Play.new()
	var b = Play.new()
	for peer in [a, b]:
		root.add_child(peer)
		peer.mount(alice if peer == a else bob)
		peer.demo = false
	var poses := []
	b.gesture.connect(func(id): poses.append(id))
	assert(a.pose("hug"))
	for mode in ["coop", "race"]:
		a.start("kings", mode, 2 if mode == "race" else 1)
		var end := Time.get_ticks_msec() + 4000
		while b.phase != "offer" and Time.get_ticks_msec() < end:
			await process_frame
		assert(b.phase == "offer")
		b.accept()
		while a.phase != "playing" and Time.get_ticks_msec() < end:
			await process_frame
		assert(a.board.solution == b.board.solution)
		assert(a.difficulty == b.difficulty and a.board.width == b.board.width)
		for y in b.board.width:
			var i: int = b.board.solution[y] + y * b.board.width
			var actor = b if mode == "race" or y % 2 else a
			actor.move(i, i)
		while b.phase != "done" and Time.get_ticks_msec() < end:
			await process_frame
		assert(a.phase == "done" and b.phase == "done" and a.elapsed == b.elapsed)
		assert(a.result == ("loss" if mode == "race" else "complete"))
		assert(b.result == ("win" if mode == "race" else "complete"))
		a.leave()
		b.leave()
	assert(poses == ["hug"])
	assert(b.history()[Time.get_date_string_from_system()].kings_race.wins == 1)
	for i in 3:
		alice.next_scores = 0
		bob.next_scores = 0
		await alice.room_tick()
		await bob.room_tick()
	assert(alice.data.unsent_rounds.is_empty() and bob.data.unsent_rounds.is_empty())
	var day := Time.get_date_string_from_system()
	assert(a.history()[day].kings_race_partner.wins == 1)
	assert(a.history()[day].kings_race.losses == 1)
	assert(b.history()[day].kings_race_partner.losses == 1)
	a.free()
	b.free()


## Exercise the release gate with neither an embedded kit nor cached files.
## After the first authenticated fetch a disconnected remount must work.
func verify_bootstrap(alice, digest: String):
	var app = preload("res://main.tscn").instantiate()
	app.bundled_world = false
	app.state.vault.key = alice.vault.key
	app.state.active = false
	root.add_child(app)
	app.state.data = alice.data.duplicate(true)
	app.state.api.server = alice.api.server
	app.state.api.token = alice.api.token
	app.state.active = true
	app.state.set_process(false)
	app.home()
	assert(app.room.mailbox and not app.room.player and not app.room.terrain)
	await app.fetch_layout(digest)
	assert(app.room.terrain and app.room.player and app.room.kit)
	app.state.api.server = "http://127.0.0.1:1"
	app.home()
	assert(app.room.terrain and app.room.partner)
	app.queue_free()
	await process_frame
