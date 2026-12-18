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
	app.back()
	var offline := app.page.find_child("OfflineWorld", true, false) as Button
	assert(
		(
			offline
			and offline.visible
			and offline.accessibility_name == app.l10n.t("enterOfflineWorld")
		)
	)
	offline.pressed.emit()
	assert(app.demo and not app.state.active and app.state.data.is_empty())
	await capture("home")
	var room = app.room
	assert(room.player and room.partner)
	if FileAccess.file_exists(
		ProjectSettings.globalize_path("res://").path_join("../build/clay.zip").simplify_path()
	):
		assert(
			room.kit and room.local_pose.joints.size() == 5 and room.remote_pose.joints.size() == 5
		)
		assert(room.layout.find_children("*", "MultiMeshInstance3D", true, false).size() >= 8)
		assert(room.player.has_node("FootShadow"))
	await check_cutaway(room)
	app.builder_panel.open()
	assert(not room.roof.visible)
	await capture("build")
	# Extending one corner should grow the exterior without covering its
	# adjacent missing tile. Undo must return to the original roof extent.
	var width: float = room.roof.get_aabb().size.x
	app.builder_panel.choose("floor")
	app.builder_panel.place(Vector3(5, 0, 3))
	assert(room.roof.get_aabb().size.x > width and not room.roof.visible)
	app.builder_panel.undo()
	assert(is_equal_approx(room.roof.get_aabb().size.x, width))
	app.builder_panel.choose("pot")
	for down in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = room.camera.unproject_position(Vector3(3, 0, 3))
		root.push_input(tap, true)
	assert(room.plan["1,1,f"] == "pot0")
	app.builder_panel.undo()
	assert(room.plan["1,1,f"] == "floor")
	app.builder_panel.finish(false)
	room.zoom = .35
	room.adjust_camera()
	await capture("island")
	# Close and wide zoom must both track small, continuous motion without
	# waiting for the avatar to reach the old camera threshold.
	for factor in [.35, 1., 3.5]:
		room.zoom = factor
		room.adjust_camera()
		room.following = true
		room.last_position = room.player.position
		room.focus = room.player.position + Vector3.UP * .65 - Vector3.RIGHT * .2
		for i in 20:
			var before: float = room.focus.x
			room._process(1. / 60.)
			assert(room.focus.x > before and room.focus.x < room.player.position.x)
		room.following = false
	room.focus = room.center
	room.zoom = 1
	room.adjust_camera()
	await physics_frame
	assert(
		not room.player.test_move(Transform3D(Basis.IDENTITY, Vector3(1, 0, 3)), Vector3(0, 0, 2))
	)
	assert(room.player.test_move(Transform3D(Basis.IDENTITY, Vector3(-1, 0, 3)), Vector3(0, 0, 2)))
	room.touch(0, Vector2(70, 700), true)
	room.drag(0, Vector2(120, 700))
	var start: Vector3 = room.player.position
	for i in 15:
		await physics_frame
	assert(start.distance_to(room.player.position) > .1)
	if room.kit:
		assert(room.local_pose.amount > .1)
		assert(
			(
				(
					room.local_pose.joints.LegL[0].rotation.x
					* room.local_pose.joints.ArmL[0].rotation.x
				)
				< 0
			)
		)
	room.touch(1, Vector2(230, 600), true)
	room.drag(1, Vector2(350, 470))
	assert(room.zoom > 1 and room.stick == -1)
	assert(not is_equal_approx(room.yaw, PI / 6))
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
	var waiting: Dictionary = app.state.data.duplicate(true)
	app.page.find_child("OfflineWorld", true, false).pressed.emit()
	assert(app.demo and app.room.player and not app.state.active)
	app.back()
	assert(app.mode == "login" and app.state.active and app.state.data == waiting)
	app.login()
	app.open_invitee_accept({"server": "https://home.example.test", "code": "ABCD1234"})
	await capture("accept_review")
	app.demo = false
	app.state.api.server = "http://127.0.0.1:1"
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


## Walk the front threshold in both directions. The full wall shadow meshes
## and their world transforms must remain unchanged in either view.
func check_cutaway(room):
	var origin: Vector3 = room.player.position
	assert(not room.roof.visible)
	var shadows := {}
	for node in room.building.get_children():
		if node.is_in_group("wall_shadow"):
			for mesh in node.get_children():
				assert(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
				shadows[mesh] = mesh.global_transform
	assert(shadows.size() >= room.walls.size() and not shadows.is_empty())
	room.player.position = Vector3(1, 0, 5.35)
	room.adjust_camera()
	assert(room.roof.visible)
	room.focus = Vector3(0, .6, -1)
	room.adjust_camera()
	assert(room.roof.visible)
	room.focus = room.center
	room.adjust_camera()
	for wall in room.walls:
		assert(is_equal_approx(wall.scale.y, 1.0))
	await capture("exterior")
	room.zoom = .56
	room.adjust_camera()
	await capture("grove")
	room.zoom = 1
	room.player.position = origin
	room.adjust_camera()
	assert(not room.roof.visible)
	assert(room.walls.any(func(wall): return wall.scale.y < .3))
	for mesh in shadows:
		assert(mesh.is_visible_in_tree() and mesh.global_transform == shadows[mesh])
