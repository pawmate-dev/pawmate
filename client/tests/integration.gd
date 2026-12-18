# End-to-end integration test against a temporary Go server.
#
# Exercises pairing, room sync, chat with offline outbox, attachment
# round-trip, read receipts, device revocation and recovery using the
# real Api/Session/Assets/Room scripts. Requires a loopback server URL.
extends SceneTree

const API = preload("res://core/api.gd")
const Session = preload("res://core/session.gd")
const Assets = preload("res://world/assets.gd")
const Room = preload("res://world/room.gd")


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
	alice.start(invite, "inviter")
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
	var model = await alice.api.request("room/model", null, -1, "application/json", true)
	var digest := API.digest(model)
	var layout := Assets.decode(model, digest)
	var room := Room.new()
	root.add_child(room)
	assert(room.install(layout, "inviter", {}))
	assert(room.player and room.partner)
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
	assert(alice.data.partner == [7.0, 5.0])
	assert(is_equal_approx(float(alice.data.partner_facing), -0.75))
	alice.online = false
	alice.enqueue({"text": "你好"})
	assert(alice.vault.read().outbox.size() == 1)
	await alice.sync()
	while alice.sending:
		await process_frame
	assert(alice.data.outbox.is_empty())
	await bob.sync()
	assert(bob.data.history.size() == 1 and bob.data.unread == 1)
	var read = await bob.api.request("chat/read", {"message_id": int(bob.data.history[0].id)})
	assert(read.read_id == 1)
	var photo = await alice.api.upload(
		{"client_id": "test-upload", "kind": "image", "name": "cat.png", "data": avatar}
	)
	assert(photo is Dictionary)
	var downloaded = await bob.api.request(
		"chat/attachments/" + str(int(photo.id)), null, -1, "application/json", true
	)
	assert(downloaded == avatar)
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
