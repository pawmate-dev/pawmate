# Headless/graphical smoke runner for the main UI flows.
#
# Drives the real main scene through login, invite form, demo room,
# joystick and pinch gestures, chat draft persistence and the local
# matching game. In graphical mode it also saves reference screenshots
# to /tmp (never into the repository).
extends SceneTree


## Deferred entry point so SceneTree is ready before nodes are added.
func _initialize():
	check.call_deferred()


## Waits several frames plus a rendered frame, then snapshots the root
## viewport when running with a display server.
func capture(name: String):
	for n in 5:
		await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/pawmate-godot-" + name + ".png")


## Assertion-driven flow test. Fails fast on broken input, persistence
## or layout behavior when run via `tools/client test`.
func check():
	var app = preload("res://main.tscn").instantiate()
	root.add_child(app)
	app.apply_locale("zh")
	app.login()
	await capture("login")
	app.form("createInvitation")
	await capture("form")
	app.preview()
	await capture("home")
	var room = app.room
	assert(room.player and room.partner)
	room.touch(0, Vector2(70, 700), true)
	room.drag(0, Vector2(120, 700))
	var start: Vector3 = room.player.position
	for i in 15:
		await physics_frame
	assert(start.distance_to(room.player.position) > .1)
	room.touch(1, Vector2(230, 600), true)
	room.drag(1, Vector2(350, 470))
	assert(room.zoom > 1 and room.stick == -1)
	room.release()
	app.state.start({"access_token": "", "pair_id": "preview"}, "inviter")
	app.state.data.history = [
		{"sender": "invitee", "id": 1, "text": "晚上一起做饭吗", "created_at": "2026-12-17T18:09"},
		{"sender": "inviter", "id": 2, "text": "好呀，我来准备食材", "created_at": "2026-12-17T18:10"}
	]
	app.state.data.partner_read_id = 2
	app.state.online = true
	app.state.data.read_id = 1
	app.conversation()
	await capture("chat")
	app.chat.composer.text = "draft"
	app.chat.edited()
	app.close_panel()
	app.conversation()
	assert(app.chat.composer.text == "draft")
	app.close_panel()
	app.pairs()
	await capture("game")
	app.close_modal()
	app.open_details_modal()
	await capture("details")
	app.open_settings_modal()
	await capture("settings")
	app.close_modal()
	app.close_modal()
	app.show_language_dialog()
	await capture("language")
	app.close_dialog()
	app.login()
	app.open_invite_link()
	await capture("accept_link")
	app.back()
	app.open_recovery()
	await capture("recovery")
	app.back()
	app.open_device_login()
	await capture("device")
	app.login()
	app.state.data = {
		"role": "inviter",
		"invite": "pawmate://pair?server=https%3A%2F%2Fhome.example.test&code=ABCD1234",
		"recovery": "RECOVERY-CODE",
		"pair_id": "",
		"invite_expires_at": "2026-12-20",
	}
	app.open_inviter_setup()
	await capture("invite_result")
	app.login()
	app.open_invitee_accept({"server": "https://home.example.test", "code": "ABCD1234"})
	await capture("accept_review")
	app.demo = false
	app.state.api.server = "http://10.98.67.152:8080"
	app.state.data = {
		"role": "inviter",
		"pair_id": "preview",
		"server": app.state.api.server,
		"profile": {"nickname": "Cat", "avatar_base64": ""},
		"partner_profile": {"nickname": "Rabbit", "avatar_base64": ""},
		"recovery": "RECOVERY-CODE",
		"unread": 0,
		"me": [0, 0],
		"partner": [2, 0],
	}
	app.state.online = true
	app.state.persistent = true
	app.home()
	await capture("home_real")
	app.open_details_modal()
	await capture("details_real")
	quit()
