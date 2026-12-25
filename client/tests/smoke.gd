# Headless/graphical smoke runner for the main UI flows.
#
# Drives the real main scene through login, invite form, demo room,
# joystick and pinch gestures, chat draft persistence and the local
# interaction menu. In graphical mode it also saves reference screenshots
# to /tmp (never into the repository).
extends SceneTree
const Play = preload("res://core/play.gd")
const Climate = preload("res://world/climate.gd")
const Countdown = preload("res://ui/countdowns.gd")


## Deferred entry point so SceneTree is ready before nodes are added.
func _initialize():
	check.call_deferred()


## Waits several frames plus a rendered frame, then snapshots the root
## viewport when running with a display server.
func capture(name: String):
	for n in 5:
		await process_frame
	if DisplayServer.get_name() != "headless":
		await create_timer(.32).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/pawmate-godot-" + name + ".png")


## Assertion-driven flow test. Fails fast on broken input, persistence
## or layout behavior when run via `tools/client test`.
func check():
	verify_puzzles()
	var app = preload("res://main.tscn").instantiate()
	app.bundled_world = false
	root.add_child(app)
	assert(not app.room.player and not app.room.layout and app.room.mailbox)
	app.login()
	assert(app.modal_kind == "mailbox")
	app.back()
	app.bundled_world = true
	app.apply_locale("zh")
	# Chinese text uses the bundled LXGW WenKai fallback, not a system font.
	var themed: FontVariation = PawmateTheme.font(400)
	var latin := themed.base_font as FontFile
	assert(latin != null and latin.fallbacks.size() == 1)
	var chinese := latin.fallbacks[0] as FontVariation
	assert(chinese != null)
	var wenkai := chinese.base_font as FontFile
	assert(wenkai != null and wenkai.resource_path.ends_with("LXGWWenKai-Regular.ttf"))
	assert(app.demo and app.state.data.is_empty())
	var room = app.room
	var seen := {}
	for month in [1, 6]:
		for day in range(1, 29):
			for hour in 24:
				var forecast = Climate.predict(
					{"year": 2026, "month": month, "day": day, "hour": hour}
				)
				assert(
					(
						forecast
						in (
							["snow", "clear"]
							if month == 1
							else ["rain", "storm", "clear", "sunshower"]
						)
					)
				)
				seen[forecast] = true
	assert(seen.size() == 5)
	await check_snow(room)
	await check_daylight(room, app)
	await capture("entry")
	await check_periods(app)
	await check_countdowns(app)
	tap_at(room.camera.unproject_position(room.mailbox.global_position + Vector3.UP * .8))
	assert(app.modal_kind == "mailbox" and not room.active)
	if DisplayServer.get_name() != "headless":
		await process_frame
		if app.modal.motion:
			app.modal.motion.pause()
		for i in 13:
			app.modal.set_fraction(i / 12.0)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/pawmate-unfold-%02d.png" % i)
	await capture("login")
	assert(app.modal_card.size.y > 400 and app.modal_card.size.x > 300)
	assert(app.modal_card.get_global_rect().end.x <= root.get_visible_rect().end.x)
	var invite := (
		app.modal_card.find_children("*", "ClayActionCard", true, false)[0] as ClayActionCard
	)
	await check_scroll(app, invite.find_children("*", "ClayIcon", true, false)[0])
	var shell: ClayPopup = app.modal
	shell.still = false
	click_button(invite.hit)
	assert(app.modal == shell and shell.composite.material == null)
	shell.pages.motion.custom_step(.1)
	assert(shell.margin.position.x > 0 and shell.pages.previous.position.x < 0)
	shell.pages.motion.custom_step(.3)
	assert(app.modal_kind == "inviter")
	var form = app.modal_card.get_child(0)
	form.editor.nickname_field.text = "小花"
	await capture("form")
	await check_scroll(app, form.editor.nickname_field.edit)
	app.back()
	assert(app.modal == shell and shell.fraction == 1.)
	shell.pages.motion.custom_step(.1)
	assert(shell.margin.position.x < 0 and shell.pages.previous.position.x > 0)
	shell.pages.motion.custom_step(.3)
	shell.still = true
	assert(app.modal_kind == "mailbox")
	app.back()
	assert(room == app.room and room.active)
	tap_at(room.camera.unproject_position(room.partner.position + Vector3.UP * .9))
	assert(app.interactions.choices.visible)
	assert(app.interactions.actions == ["games", "kiss", "hug", "holdHands"])
	await capture("actions")
	var initial_scale: float = app.interactions.choices.scale.x
	room.zoom = 3
	room.yaw += .3
	room.adjust_camera()
	app.interactions.position_menu()
	assert(app.interactions.choices.scale.x > initial_scale)
	assert(app.interactions.global_basis.is_equal_approx(room.camera.global_basis))
	var choice: Button = app.interactions.choices.get_child(0)
	click_button(choice)
	assert(app.modal_kind == "games" and root.disable_3d)
	assert(app.modal.frozen.texture != null and app.modal.frozen.material == null)
	assert(app.modal.find_children("*", "BackBufferCopy", true, false).is_empty())
	assert(app.modal.backdrop.color.is_equal_approx(PawmateColors.GAME_SCRIM))
	var page_skin := app.modal_card.get_theme_stylebox("panel") as StyleBoxFlat
	assert(page_skin and page_skin.bg_color.is_equal_approx(PawmateColors.PAPER))
	var games = app.modal_card.get_child(0)
	assert(games.actions.size() == 1 and games.actions[0] == games.calendar_action)
	assert(games.calendar_action.visible)
	assert(games.calendar_action.accessibility_name == app.l10n.t("calendar"))
	assert(games.calendar_action.get_parent().get_parent() == games.get_child(0))
	check_game_unfold(app.modal)
	await check_game_grid(app)
	var library = games.library
	var tile: Button = library.get_child(3)
	var origin: Vector2 = app.modal.origin
	var was_still: bool = app.modal.still
	app.modal.still = false
	games.reduced = false
	tile.pressed.emit()
	assert(app.modal.warp.get_shader_parameter("origin").is_equal_approx(origin))
	assert(app.modal.composite.material == null)
	games.pages.motion.custom_step(.1)
	assert(games.body.position.x > 0 and games.pages.previous.position.x < 0)
	games.pages.motion.custom_step(.3)
	assert(games.body.scale == Vector2.ONE)
	app.modal.settle()
	app.modal.still = was_still
	await process_frame
	await process_frame
	page_skin = app.modal_card.get_theme_stylebox("panel") as StyleBoxFlat
	assert(page_skin and page_skin.bg_color.is_equal_approx(PawmateColors.PAPER))
	assert(app.modal.frozen.texture != null and app.modal.frozen.material == null)
	assert(games.tutorial.cards[2].get_child_count() == 1)
	var example = games.tutorial.cards[0].get_child(0)
	assert(Rect2(Vector2.ZERO, example.size).encloses(example.board_rect().grow(8.)))
	games.tutorial.jump(2)
	games.tutorial.transition.custom_step(.1)
	assert(games.tutorial.offset > 0. and games.tutorial.offset < 2.)
	games.tutorial.transition.custom_step(.3)
	assert(is_equal_approx(games.tutorial.offset, 2.))
	await process_frame
	assert(games.tutorial.cards[2].get_child_count() == 2)
	check_difficulty_drag()
	var slider: HSlider = games.setup.find_children("*", "HSlider", true, false)[0]
	slider.value = .72
	assert(slider.value == 1. and games.difficulty == 1)
	for stop in [0., .49, .51, 1.49, 1.51, 2.]:
		slider.value = stop
		assert(slider.value == roundf(stop) and games.difficulty == roundi(stop))
	slider.value = 1
	assert(games.title == app.l10n.t("pipes"))
	assert(not games.calendar_action.visible)
	app.play.start("pipes", "solo")
	assert(games.board_view.puzzle.cell_count == 25)
	assert(games.board_view.get_parent() == games.column)
	assert(not games.calendar_action.visible)
	games.menu()
	assert(games.library == library and library.visible)
	assert(games.calendar_action.visible)
	app.play.start("shikaku", "solo")
	await process_frame
	var board = games.board_view
	var pair = app.play.board.solution[0]
	var gesture := InputEventMouseButton.new()
	gesture.button_index = MOUSE_BUTTON_LEFT
	gesture.pressed = true
	gesture.position = board.center(pair[0])
	board._gui_input(gesture)
	var drag := InputEventMouseMotion.new()
	drag.position = board.center(pair[1])
	board._gui_input(drag)
	gesture.pressed = false
	gesture.position = board.center(pair[1])
	board._gui_input(gesture)
	if pair[0] == pair[1]:
		board.keyboard_pick(pair[1])
	assert(app.play.board.values[pair[0]] != 0)
	# A one-clue rectangle with the wrong area stays on the board, marked
	# invalid until the player removes or replaces it.
	var shikaku = app.play.board
	var clue_cell := -1
	var wrong_end := -1
	for candidate_clue in shikaku.clues:
		if shikaku.clues[candidate_clue] == 2 or shikaku.values[candidate_clue]:
			continue
		for d in 4:
			var j: int = shikaku.neighbor(candidate_clue, d)
			if j >= 0 and not shikaku.values[j] and not shikaku.clues.has(j):
				clue_cell = candidate_clue
				wrong_end = j
				break
		if clue_cell >= 0:
			break
	assert(clue_cell >= 0)
	shikaku.play(clue_cell, wrong_end)
	assert(shikaku.values[clue_cell] != 0)
	assert(shikaku.invalid.has(shikaku.values[clue_cell]))
	assert(not shikaku.solved())
	shikaku.play(clue_cell, clue_cell)
	assert(shikaku.values[clue_cell] == 0 and shikaku.invalid.is_empty())
	games.menu()
	app.play.start("pipes", "solo")
	await capture("puzzle")
	games.menu()
	app.play.start("arrows", "solo")
	await process_frame
	var arrows_board = games.board_view
	var arrows_puzzle = arrows_board.puzzle
	arrows_board.reduced = false
	var blocked_tip := -1
	for i in arrows_puzzle.cell_count:
		if arrows_puzzle.values[i] and not arrows_puzzle.can_clear(i):
			blocked_tip = arrows_puzzle.heads.get(i, i)
			break
	assert(blocked_tip >= 0)
	assert(arrows_puzzle.blocked_distance(blocked_tip) >= 1)
	var stamp: float = arrows_board.timer
	arrows_board.block_arrow(blocked_tip)
	assert(arrows_board.arrow_animating())
	arrows_board.timer = stamp + .1
	var mid: float = arrows_board.blocked_travel(stamp)
	assert(mid > 0. and mid < 1.)
	arrows_board.timer = stamp + arrows_board.BLOCKED_DURATION * arrows_board.BLOCKED_HOLD - .01
	assert(arrows_board.blocked_travel(stamp) > .99)
	arrows_board.timer = stamp + arrows_board.BLOCKED_DURATION
	assert(is_zero_approx(arrows_board.blocked_travel(stamp)))
	assert(not arrows_board.arrow_animating())
	arrows_board.reduced = true
	assert(is_zero_approx(arrows_board.blocked_travel(stamp - .1)))
	games.menu()
	# Swiping from one atom to a visible partner creates the bond on release.
	app.play.start("atoms", "solo")
	await process_frame
	var atoms_board = games.board_view
	var atom_edge = atoms_board.puzzle.solution.keys()[0]
	var atom_press := InputEventMouseButton.new()
	atom_press.button_index = MOUSE_BUTTON_LEFT
	atom_press.pressed = true
	atom_press.position = atoms_board.center(atom_edge.x)
	atoms_board._gui_input(atom_press)
	var atom_slide := InputEventMouseMotion.new()
	atom_slide.position = atoms_board.center(atom_edge.y)
	atoms_board._gui_input(atom_slide)
	assert(atoms_board.pressed and atoms_board.end == atom_edge.y)
	var atom_drag: Dictionary = atoms_board.atom_preview()
	assert(atom_drag.key == atom_edge and atom_drag.grow > .9)
	var atom_beyond: Vector2 = (
		atoms_board.center(atom_edge.y)
		+ (atoms_board.center(atom_edge.y) - atoms_board.center(atom_edge.x)) * 1.
	)
	atom_press.pressed = false
	atom_press.position = atom_beyond
	atoms_board._gui_input(atom_press)
	assert(app.play.board.bonds.get(atom_edge, 0) == 1)
	assert(is_equal_approx(atoms_board.bond_growth_from.get(atom_edge, -1.), 1.))
	# Dragging the same pair previews the second bond while the first slides out.
	atom_press.pressed = true
	atom_press.position = atoms_board.center(atom_edge.x)
	atoms_board._gui_input(atom_press)
	atom_slide.position = atoms_board.center(atom_edge.y)
	atoms_board._gui_input(atom_slide)
	assert(atoms_board.atom_preview().amount == 1)
	atom_press.pressed = false
	atom_press.position = atoms_board.center(atom_edge.y)
	atoms_board._gui_input(atom_press)
	assert(app.play.board.bonds.get(atom_edge, 0) == 2)
	assert(atoms_board.bond_previous.get(atom_edge, 0) == 1)
	# Tutorial previews with pre-placed bonds render them settled, not as a
	# zero-progress construction that could stay invisible without redraws.
	var example_model = preload("res://games/atoms.gd").new(
		71, 0, preload("res://games/catalog.gd").level("atoms", 0, 1)
	)
	var example_edge: Vector2i = example_model.solution.keys()[0]
	var example_amount: int = example_model.solution[example_edge]
	for n in example_amount:
		example_model.play(example_edge.x, example_edge.y)
	var example_board = preload("res://ui/puzzle_board.gd").new(
		example_model, "atoms", false, true, app.l10n
	)
	root.add_child(example_board)
	await process_frame
	assert(example_board.bond_growth.is_empty())
	assert(example_board.bond_previous.get(example_edge, 0) == example_amount)
	assert(not example_board.bond_animating())
	example_board.queue_free()
	games.menu()
	# Winning every game pauses the board behind a blurred English "Win" and
	# confetti, regardless of the active locale, then opens the result page.
	app.play.start("kings", "solo")
	await process_frame
	var kings_board = games.board_view
	for row in kings_board.puzzle.solution.size():
		var cell: int = row * kings_board.puzzle.width + kings_board.puzzle.solution[row]
		app.play.move(cell, cell)
	assert(games.stage == "playing" and games.celebrating)
	assert(kings_board.process_mode == Node.PROCESS_MODE_DISABLED)
	await process_frame
	var win_overlay = app.modal_card.find_child("WinOverlay", true, false)
	assert(win_overlay != null)
	assert(win_overlay.find_children("*", "BackBufferCopy", true, false).size() == 1)
	assert(win_overlay.title.text == "Win")
	assert(win_overlay.get_global_rect().is_equal_approx(games.get_global_rect()))
	win_overlay.dismiss()
	await process_frame
	await process_frame
	assert(not games.celebrating and games.stage == "done")
	assert(app.modal_card.find_child("WinOverlay", true, false) == null)
	games.menu()
	games.calendar()
	var picker = games.find_child("MonthPicker", true, false)
	assert(picker.find_children("*", "ScrollContainer", true, false).is_empty())
	var previous_month = picker.find_child("PreviousMonth", true, false)
	assert(previous_month.get_theme_stylebox("normal") is StyleBoxEmpty)
	assert(games.rounds_label(1) == app.l10n.t("calendarRoundOne"))
	assert(games.rounds_label(3) == app.l10n.format("calendarRounds", {"n": 3}))
	games.pages.motion.custom_step(.3)
	await capture("calendar")
	app.back()
	assert(games.stage == "idle" and root.disable_3d)
	games.pages.motion.custom_step(.1)
	assert(games.body.position.x < 0 and games.pages.previous.position.x > 0)
	app.back()
	await process_frame
	assert(not root.disable_3d)
	await check_partial_dismissal()
	app.toast_panel.hide()
	for action in ["kiss", "hug", "holdHands"]:
		app.interact(action)
		assert(room.gesture == action)
		room._physics_process(.1)
		assert(room.local_pose.model.transform.is_finite())
	app.interact("holdHands")
	assert(room.gesture == "")
	room.player.position = Vector3(0, 0, -12)
	app.interactions.activate(room.partner)
	assert(not app.interactions.choices.visible)
	app.builder_panel.open()
	assert(room.editing)
	app.builder_panel.finish(false)
	app.toast_panel.hide()
	room.player.position = Vector3(.55, 0, -1.15)
	room.partner.position = Vector3(1.7, 0, -1.15)
	room.partner_target = room.partner.position
	room.zoom = 1
	room.yaw = PI / 6
	room.focus = room.center
	room.adjust_camera()
	await capture("home")
	assert(room.player and room.partner)
	if FileAccess.file_exists(
		ProjectSettings.globalize_path("res://").path_join("../build/clay.zip").simplify_path()
	):
		assert(
			room.kit and room.local_pose.joints.size() == 5 and room.remote_pose.joints.size() == 5
		)
		assert(room.layout.find_children("*", "MultiMeshInstance3D", true, false).size() >= 8)
		assert(room.player.has_node("FootShadow"))
	check_partner_motion(room)
	await check_tide(room)
	check_dock(room)
	await check_outdoor(app)
	await check_cutaway(room)
	check_furniture(app)

	app.builder_panel.open()
	assert(not room.roof.visible)
	await capture("build")
	# Extending one corner should grow the exterior without covering its
	# adjacent missing tile. Undo must return to the original roof extent.
	var width: float = room.roof.get_aabb().size.x
	app.builder_panel.choose("floor")
	app.builder_panel.place(Vector3(-15, 0, -5))
	assert(
		(
			app.builder_panel.history.is_empty()
			and app.builder_panel.hint.text == app.l10n.t("buildCloser")
		)
	)
	app.builder_panel.place(Vector3(-1, 0, 7))
	assert(app.builder_panel.hint.text == app.l10n.t("outsidePlot"))
	app.builder_panel.place(Vector3(5, 0, -1))
	assert(room.roof.get_aabb().size.x > width and not room.roof.visible)
	app.builder_panel.undo()
	assert(is_equal_approx(room.roof.get_aabb().size.x, width))
	app.builder_panel.choose("pot")
	for down in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = room.camera.unproject_position(Vector3(3, 0, -1))
		root.push_input(tap, true)
	assert(room.plan["1,-1,f"] == "pot0")
	app.builder_panel.undo()
	assert(room.plan["1,-1,f"] == "floor")
	app.builder_panel.finish(false)
	room.zoom = .35
	room.adjust_camera()
	await capture("island")
	await check_highlands(room)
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
		not room.player.test_move(Transform3D(Basis.IDENTITY, Vector3(1, 0, -1)), Vector3(0, 0, 2))
	)
	assert(room.player.test_move(Transform3D(Basis.IDENTITY, Vector3(-1, 0, -1)), Vector3(0, 0, 2)))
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
	app.state.start({"access_token": "", "pair_id": ""}, "inviter")
	app.state.data.history = [
		{"sender": "invitee", "id": 1, "text": "晚上一起做饭吗", "created_at": "2026-12-17T18:09"},
		{"sender": "inviter", "id": 2, "text": "好呀，我来准备食材", "created_at": "2026-12-17T18:10"}
	]
	app.state.data.partner_read_id = 2
	app.state.online = true
	app.state.data.read_id = 1
	app.conversation()
	await capture("chat")
	await check_chat(app)
	app.chat.composer.input.insert_text_at_caret("draft")
	await process_frame
	app.close_panel()
	app.conversation()
	assert(app.chat.composer.text == "draft")
	app.close_panel()
	app.open_details_modal()
	await capture("details")
	app.open_settings_modal()
	assert(app.modal.surface.theme == app.screen.theme)
	var settings_label = app.modal_card.find_children("*", "Label", true, false).filter(func(label): return label.text == app.l10n.t("chooseLanguage"))[0]
	assert(settings_label.get_theme_font("font") == PawmateTheme.font(400))
	await capture("settings")
	var options: Control = app.modal_card.get_child(0).body
	await check_scroll(app, options.find_children("*", "Button", true, false)[0])
	check_world_preview(app.room, options)
	await check_settings_width(app)
	app.close_modal()
	app.close_modal()
	app.show_language_dialog()
	assert(app.dialog.surface.theme == app.screen.theme)
	var language_label = app.dialog.find_children("*", "Label", true, false).filter(func(label): return label.text == app.l10n.t("chooseLanguage"))[0]
	assert(language_label.get_theme_font("font") == PawmateTheme.font(400))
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
	app.back()
	app.state.data = {
		"role": "inviter",
		"invite":
		"pawmate://pair?server=https%3A%2F%2Fhome.example.test&code=" + "Example1".repeat(6),
		"recovery": "EXAMPLE1".repeat(4),
		"pair_id": "",
		"invite_expires_at": "2026-12-20",
	}
	# Headless uses a square window. Exercise the portrait design width here.
	var aspect := root.content_scale_aspect
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	app.open_inviter_setup()
	await capture("invite_result")
	# The nested recovery card used to force a 422px modal on a 390px screen.
	var bounds: Rect2 = app.modal_card.get_global_rect()
	assert(
		(
			bounds.position.x > 0
			and absf(bounds.get_center().x - root.get_visible_rect().get_center().x) <= 1
		)
	)
	var values: Array = app.modal_card.find_children("*", "RichTextLabel", true, false)
	assert(values.size() == 2)
	for value in values:
		assert(value.selection_enabled and value.get_line_count() > 1)
		assert(value.get_global_rect().end.x <= bounds.end.x)
	assert(values[0].text == app.state.data.invite and values[1].text == app.state.data.recovery)
	root.content_scale_aspect = aspect
	var waiting: Dictionary = app.state.data.duplicate(true)
	app.back()
	app.back()
	assert(app.mode == "room" and room.active and app.state.data == waiting)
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
		"recovery": "EXAMPLE1".repeat(4),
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
	room.player.position = Vector3(1, 0, 1.35)
	room.adjust_camera()
	assert(room.roof.visible)
	room.focus = Vector3(0, .6, -4)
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


## Exercise a wall tap and leap day without touching the device's private file.
func check_periods(app):
	var room = app.room
	var anchor = room.building.find_child("BedCalendar", true, false)
	assert(anchor and not app.interactions.reachable(anchor))
	var origin = room.player.position
	var focus = room.focus
	var yaw = room.yaw
	room.player.position = Vector3(-3, 0, -5)
	room.focus = Vector3(-3, 0, -6)
	room.yaw = .8
	room.adjust_camera()
	var saved = app.state.period_starts
	var locked = app.state.period_locked
	var persistent = app.state.period_persistent
	app.state.period_starts = {}
	app.state.period_locked = true
	app.interactions.select(
		room.camera.unproject_position(anchor.global_position + Vector3.UP * 1.43)
	)
	assert(app.modal_kind == "periodCalendar" and not room.active)
	var page = app.modal_card.get_child(0)
	page.month = 2024 * 12 + 1
	page.show_month(0)
	var button = page.grid.get_child(-1)
	assert(button.accessibility_name == "2024-02-29")
	button.pressed.emit()
	assert(page.covered.size() == 7 and button.primary)
	page.show_month(1)
	assert(page.cells["2024-03-06"].primary and not page.cells["2024-03-07"].primary)
	page.cells["2024-03-06"].pressed.emit()
	assert(page.covered.is_empty() and app.state.period_starts.is_empty())
	page.show_month(-1)
	page.grid.get_child(-1).pressed.emit()
	assert(page.grid.get_child(-1).primary)
	await capture("period-calendar")
	page.grid.get_child(-1).pressed.emit()
	assert(app.state.period_starts.is_empty())
	app.close_modal()
	app.state.period_starts = saved
	app.state.period_locked = locked
	app.state.period_persistent = persistent
	room.player.position = origin
	room.focus = focus
	room.yaw = yaw
	room.adjust_camera()


## Route screen taps through the real GUI and world gesture recognizers.
func tap_at(point: Vector2):
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = down
		root.push_input(event, true)


## A table has a single action. Opening its editor must not leave a menu
## attached to the furnishing that was destroyed by the rebuild.
func check_furniture(app):
	var room = app.room
	var origin: Vector3 = room.player.position
	room.player.position = Vector3(2.5, 0, -3.6)
	room.adjust_camera()
	for entry in app.interactions.targets:
		if entry.node.get_meta("furnishing", "") == "table":
			app.interactions.activate(entry.node)
			break
	assert(room.editing and not app.interactions.choices.visible)
	app.builder_panel.finish(false)
	room.player.position = origin
	room.adjust_camera()


## Native buttons under a CanvasGroup must still receive pointer events.
func click_button(button: Button):
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = button.get_global_rect().get_center()
		root.push_input(click, true)


## Keep walking sideways against each rail and across the end corners.
## Repeated clamping at a float32 boundary used to teleport to the beach.
func check_dock(room):
	for side in [-1, 1]:
		var foot := Vector3(1, 0, 16)
		for i in 120:
			var next: Vector3 = room.constrain_walk(foot + Vector3(side * .05, 0, .03))
			assert(next.distance_to(foot) < .061 and room.on_land(next))
			foot = next
		assert(foot.z > 18.5 and (foot.x - 1) * side > .9)
		assert(room.constrain_walk(foot - Vector3.BACK * .05).z < foot.z)


## Force a short viewport and drag from an interactive child.
## A drag must scroll without triggering the invitation action.
func check_scroll(app, control: Control):
	var kind: String = app.modal_kind
	var scroll := app.modal_card.get_child(0).body as ScrollContainer
	app.modal.update_keyboard(455)
	var emulation := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	for frame in 4:
		await process_frame
	var point := control.get_global_rect().get_center()
	for down in [true, false]:
		var touch := InputEventMouseButton.new()
		touch.button_index = MOUSE_BUTTON_LEFT
		touch.pressed = down
		touch.position = point
		root.push_input(touch, true)
		if down:
			for i in 4:
				var drag := InputEventMouseMotion.new()
				drag.button_mask = MOUSE_BUTTON_MASK_LEFT
				drag.relative = Vector2(0, -14)
				point += drag.relative
				drag.position = point
				root.push_input(drag, true)
	Input.emulate_touch_from_mouse = emulation
	assert(app.modal_kind == kind and scroll.scroll_vertical > 0)
	app.modal.update_keyboard(0)
	scroll.scroll_vertical = 0
	for frame in 4:
		await process_frame


## Check direct picking, undo, reach and the same rebuild path used by
## remote saves. A shortened landing must keep both players on the deck.
func check_outdoor(app):
	var room = app.room
	var panel = app.builder_panel
	var origin: Vector3 = room.player.position
	var partner: Vector3 = room.partner.position
	var initial: Dictionary = room.plan
	room.player.position = Vector3(.1, 0, 6)
	room.focus = room.player.position
	room.adjust_camera()
	var road := Vector3(.7, 0, 7)
	app.interactions.select(room.camera.unproject_position(road))
	assert(room.editing and panel.tool == "road")
	panel.choose("erase")
	panel.place(road)
	assert(not room.plan.has("0,3,f"))
	var rail := Vector3(2.9, 0, 6.8)
	panel.place(rail)
	assert(not room.plan.has("1,3,f"))
	panel.choose("road")
	panel.place(road)
	assert(room.plan["0,3,f"] == "road")
	panel.choose("fence")
	panel.place(rail)
	assert(room.plan == initial)
	panel.undo()
	assert(not room.plan.has("1,3,f"))
	await capture("yard")
	panel.finish(false)
	assert(room.plan == initial)
	room.player.position = Vector3(1.85, 0, 21)
	room.partner.position = Vector3(.15, 0, 21)
	room.partner_target = room.partner.position
	panel.open("dock")
	assert(room.editing and panel.tool == "dock")
	await capture("dock")
	panel.choose("erase")
	panel.place(road)
	assert(panel.history.is_empty() and panel.hint.text == app.l10n.t("buildCloser"))
	panel.place(Vector3(0, 0, 15.4))
	assert(panel.history.is_empty())
	panel.place(Vector3(1, 0, 21))
	assert(not room.plan.has("0,10,f"))
	var shortened: Dictionary = room.plan
	panel.choose("dock")
	panel.place(Vector3(1, 0, 21))
	assert(room.plan == initial)
	panel.finish(true)
	room.rebuild(shortened)
	room.relocate()
	for foot in [room.player.position, room.partner.position, room.partner_target]:
		assert(room.on_land(foot) and foot.z >= 19 and foot.z <= 20)
	room.rebuild(initial)
	room.player.position = origin
	room.partner.position = partner
	room.partner_target = partner
	room.focus = room.center
	room.adjust_camera()


## Sample deterministic times without changing the operating system clock.
func check_daylight(room, app):
	var light = room.daylight
	light.timer.stop()
	light.set_time(0, 4)
	var label := app.page_root.find_child("IslandClock", true, false) as Label
	assert(label.text == "00:04")
	var night: float = light.sun.light_energy
	await capture("midnight")
	light.set_time(6, 10)
	await capture("dawn")
	light.set_time(12, 30)
	assert(label.text == "12:30" and light.sun.light_energy > night)
	light.sync()
	light.timer.start()


## Tide phases move the surface without moving the dock or changing collision.
func check_tide(room):
	var sea = room.layout.get_node("Ocean")
	var high: float = sea.tide(sea.EPOCH)
	var low: float = sea.tide(sea.EPOCH + 6 * 3600)
	assert(high - low > .46 and high < -.22)
	var previous: Vector3 = room.focus
	var zoom: float = room.zoom
	room.focus = Vector3(1, 0, 16)
	room.zoom = 1.38
	sea.position.y = low
	room.adjust_camera()
	await capture("low-tide")
	sea.position.y = high
	await capture("high-tide")
	sea.refresh()
	room.focus = previous
	room.zoom = zoom
	room.adjust_camera()


## Explore the new shore limits and confirm the two water bodies are separate.
func check_highlands(room):
	var terrain = room.terrain
	assert(room.layout.has_node("Lake") and room.layout.has_node("Ocean"))
	# Both triangles and the wrap seam must agree with actor height.
	for i in range(0, terrain.SLICES, 7):
		for row in [2, 47, 89, 94]:
			var a: int = row * terrain.SLICES + i
			var b: int = row * terrain.SLICES + (i + 1) % terrain.SLICES
			for k in [b, a + terrain.SLICES]:
				var v = terrain.vertices
				var sample: Vector3 = (v[a] + v[b + terrain.SLICES] + v[k]) / 3.
				assert(absf(terrain.ground(sample).y - sample.y - .08) < .005)
		assert(
			is_equal_approx(
				terrain.seabed(i, 0., false), terrain.vertices[terrain.BANDS * terrain.SLICES + i].y
			)
		)
		assert(terrain.seabed(i, 18., false) < -1.)
	var highest := Vector3.ZERO
	for p in terrain.vertices:
		if p.y > highest.y:
			highest = p
	assert(highest.y > 95 and not room.on_land(terrain.CENTER) and room.on_land(terrain.ISLET))
	var knoll: Vector3 = terrain.ground(terrain.ISLET + Vector3(-12, 0, 12))
	assert(knoll.y > 2. and room.on_land(knoll))
	var recovered: Vector3 = room.safe_point(Vector3(highest.x, 0, highest.z))
	assert(absf(recovered.y - highest.y) < .15)
	for i in 64:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 64.)
		for radius in [1., 95.]:
			var point: Vector3 = room.constrain_walk(terrain.CENTER + ray * radius)
			assert(point.is_finite() and room.on_land(point))
	var original: Vector3 = room.focus
	var yaw: float = room.yaw
	room.yaw = 0
	room.focus = terrain.CENTER
	room.zoom = terrain.MIN_ZOOM
	room.adjust_camera()
	await capture("map")
	room.zoom = .32
	room.focus = highest
	room.adjust_camera()
	await capture("ridge")
	room.focus = original
	room.yaw = yaw
	room.zoom = .35
	room.adjust_camera()


## Exercise the TextEdit signal and actual button hit area without calling
## page internals. A second enqueue during layout must also become visible.
func check_chat(app):
	app.state.online = false
	var composer: ChatComposer = app.chat.composer
	composer.input.insert_text_at_caret("你好")
	await process_frame
	assert(not composer.send_button.disabled and app.state.data.draft == "你好")
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = composer.send_button.get_global_rect().get_center()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		root.push_input(click, true)
	assert(composer.text.is_empty() and app.state.data.outbox[0].text == "你好")
	var photo := Image.create(320, 240, false, Image.FORMAT_RGB8)
	photo.fill(PawmateColors.SKY)
	var icon := ClayIcon.new("Invitee")
	if icon.texture:
		var face := icon.texture.get_image()
		face.resize(220, 220)
		face.convert(Image.FORMAT_RGBA8)
		photo.convert(face.get_format())
		photo.blend_rect(face, Rect2i(0, 0, 220, 220), Vector2i(50, 10))
	icon.free()
	var path := "user://image%3A24648"
	assert(photo.save_jpg(path) == OK)
	app.chat.accept_file(path, true)
	assert(app.state.data.outbox[1].name == "photo.jpg")
	DirAccess.remove_absolute(path)
	for frame in 10:
		await process_frame
	var bubble: ChatMessageBubble = app.chat.history.get_child(-1)
	var view: ChatAttachmentView = bubble.content_widget
	assert(view and view.image_loaded)
	bubble._rebuild()
	await capture("chat-photo")
	assert(is_instance_valid(view) and view.is_visible_in_tree())
	var button: Button = view.image_slot.get_child(0)
	assert(button.size.y >= 160 and bubble.size.y >= button.size.y)
	button.pressed.emit()
	assert(app.image_preview.photo.texture != null)
	app.close_preview()


## Uneven packet arrival must not cause full stops between updates.
## With no further packets the partner settles at the last known point.
func check_partner_motion(room):
	var original: Vector3 = room.partner.position
	var facing: float = room.partner.rotation.y
	# These valid front-door contacts used to jump to (-4.5, -4.5).
	for point in [
		Vector3(.67, 0, 0), Vector3(1.33, 0, 0), Vector3(1.6, 0, .435), Vector3(.63, 0, .31)
	]:
		room.receive_partner(point, 0.)
		assert(room.partner_target.is_equal_approx(point))
		assert(room.safe_point(point).is_equal_approx(point))
	var blocked := Vector3(.16, 0, 0)
	var recovered: Vector3 = room.safe_point(blocked)
	assert(recovered != blocked and recovered.distance_to(blocked) <= .51)
	room.partner.position = Vector3(-2, 0, 6)
	room.partner_filtered = room.partner.position
	for frame in 72:
		if frame % 12 in [0, 7]:
			room.receive_partner(Vector3(-2 + (frame + 6) * 3.4 / 60., 0, 6), facing)
		var step: float = room.advance_partner(1. / 60.)
		if frame > 24:
			assert(step > .025 and step < .09)
		assert(room.partner.position.x <= room.partner_target.x)
	for frame in 90:
		room.advance_partner(1. / 60.)
	assert(room.partner.position == room.partner_target)
	room.fast_motion = true
	room.receive_partner(Vector3(-10, 0, 6), facing)
	for frame in 30:
		var before: Vector3 = room.partner.position
		room.advance_partner(1. / 60.)
		if room.partner.visible:
			assert(before.distance_to(room.partner.position) < .1)
	assert(room.partner.visible and room.partner.position == room.partner_target)
	room.fast_motion = false
	room.partner.position = original
	room.partner_filtered = original
	room.partner_target = original
	room.partner.rotation.y = facing


## Replay generated solutions through public moves, including both endpoints.
func verify_puzzles():
	var widths := {"arrows": [5, 6, 7], "mambo": [4, 6, 8]}
	for key in Play.GAMES:
		var plugin = Play.GAMES[key]
		for difficulty in 3:
			for number in range(1, 101):
				var puzzle = plugin.new(number, difficulty)
				assert(
					(
						not puzzle.solved()
						and puzzle.solution == plugin.new(number, difficulty).solution
					)
				)
				assert(puzzle.width == widths.get(key, [5, 7, 9])[difficulty])
				match key:
					"kings":
						var districts := {}
						for region in puzzle.regions:
							districts[region] = districts.get(region, 0) + 1
						assert(districts.size() == puzzle.width)
						assert(not districts.values().has(1))
						for y in puzzle.width:
							var i: int = puzzle.solution[y] + y * puzzle.width
							puzzle.play(i, i)
					"pipes":
						for i in puzzle.cell_count:
							for n in 4:
								if puzzle.values[i] != puzzle.solution[i]:
									puzzle.play(i, i)
					"atoms":
						for edge in puzzle.solution:
							for count in puzzle.solution[edge]:
								puzzle.play(edge.x, edge.y)
					"shikaku":
						assert(1 not in puzzle.clues.values())
						for pair in puzzle.solution:
							puzzle.play(pair[0], pair[1])
					"arrows":
						assert(not puzzle.can_clear(-1))
						for cell in puzzle.solution:
							assert(puzzle.can_clear(cell))
							puzzle.play(cell, cell)
					"snap":
						if number == 1 and difficulty == 0:
							var probe = plugin.new(number, difficulty)
							var a: int = probe.solution[0]
							var b: int = probe.solution[1]
							var c: int = probe.solution[2]
							probe.play(a, a)
							probe.play(a, b)
							probe.play(b, c)
							var before: Array = probe.path.duplicate()
							probe.play(c, a)
							assert(probe.path == before)
							probe.play(c, b)
							assert(probe.path == [a, b])
						for index in puzzle.solution.size():
							var cell: int = puzzle.solution[index]
							puzzle.play(puzzle.solution[index - 1] if index > 0 else cell, cell)
					"mambo":
						for i in puzzle.cell_count:
							if puzzle.fixed.has(i):
								continue
							while puzzle.values[i] != puzzle.solution[i]:
								puzzle.play(i, i)
					"mosaic":
						for move in puzzle.solution:
							puzzle.play(move[0], move[1])
				assert(puzzle.solved())


## Compare both zoom regimes and exercise the same ground mask used in play.
## Rejoining, standing still, paving and thawing must never paint footprints.
func check_snow(room):
	var snow = room.layout.get_node("Snow")
	var previous: bool = snow.winter
	var zoom: float = room.zoom
	var actor = room.player
	var start: Vector3 = actor.position
	var other: Vector3 = room.partner.position
	snow.set_winter(true)
	var cap: Mesh = snow.cap.mesh
	assert(cap != null)
	var deadline := Time.get_ticks_msec() + 4500
	while not snow.patch.visible and Time.get_ticks_msec() < deadline:
		await physics_frame
	assert(snow.patch.visible)
	var road := Vector2i((Vector2(1, 7) - snow.origin) * snow.RES)
	assert(snow.field.get_pixelv(road).g == 0.)
	var low := INF
	var high := 0.
	for i in 30:
		var point := Vector2i((Vector2(-2, 5 + i * .18) - snow.origin) * snow.RES)
		var depth: float = snow.field.get_pixelv(point).g
		low = minf(low, depth)
		high = maxf(high, depth)
	assert(high - low > .04)
	snow.prints.clear()
	actor.position = Vector3(1, 0, 7)
	snow.advance(.016)
	actor.position.z += .7
	snow.advance(.016)
	assert(snow.prints.is_empty())
	actor.position = Vector3(-2, 0, 7)
	snow.advance(.016)
	for i in 2:
		actor.position.z += .7
		snow.advance(.016)
	assert(snow.prints.size() == 2)
	assert((snow.prints[0].point.x + 2) * (snow.prints[1].point.x + 2) < 0)
	var pixel := Vector2i((snow.prints[0].point - snow.track_origin) * snow.TRACK_RES)
	assert(snow.tracks.get_pixelv(pixel).r > .5)
	room.partner.position = Vector3(3, 0, 8)
	snow.advance(.016)
	room.partner.position.z += .7
	snow.advance(.016)
	assert(snow.prints.size() == 3)
	room.zoom = room.terrain.MIN_ZOOM
	snow.advance(.016)
	assert(not snow.patch.visible and not snow.tracks)
	assert(is_same(snow.cap.mesh, cap))
	snow.advance(91.)
	assert(snow.prints.is_empty())
	snow.set_winter(false)
	assert(not room.layout.get_node("Highlands").material_override)
	assert(snow.cap.mesh == null)
	actor.position = start
	room.partner.position = other
	room.zoom = zoom
	snow.set_winter(previous)


## English settings copy wraps inside a 360px phone's modal budget.
func check_settings_width(app):
	var previous_locale = app.l10n
	var previous_demo: bool = app.demo
	var previous_online: bool = app.state.online
	app.l10n = AppLocalizations.load_locale("en")
	app.demo = false
	app.state.online = false
	var page = preload("res://ui/features/pairing/settings_page.gd").new(
		app, "https://home.example.test"
	)
	root.add_child(page)
	await process_frame
	assert(page.get_combined_minimum_size().x <= 360 * .88 - 12)
	page.free()
	app.l10n = previous_locale
	app.demo = previous_demo
	app.state.online = previous_online


## Drive both debug controls through their native signals, including a
## timer tick, season restoration and escape from an active storm.
func check_world_preview(room, options):
	var clock = options.find_child("previewTime", true, false)
	var sky = options.find_child("previewWeather", true, false)
	assert(clock.item_count == 25 and sky.item_count == 6)
	clock.item_selected.emit(1)
	room.daylight.sync()
	assert(room.daylight.display == "00:00")
	for node in room.layout.get_children():
		if node is Climate:
			for index in range(1, 5):
				sky.item_selected.emit(index)
				assert(node.forecast == ["", "clear", "rain", "storm", "snow"][index])
			assert(node.season == 0)
			var wintry := {"oak": 0, "maple": 0, "pine": 0, "bare": 0}
			for child in room.layout.get_children():
				if child.has_meta("foliage"):
					var kind: String = child.get_meta("foliage")
					wintry[kind] += 1
					if kind in ["oak", "maple"]:
						assert(not child.visible)
					elif kind == "bare":
						assert(child.visible)
					elif kind == "pine":
						assert(child.visible)
						assert(child.material_override.get_shader_parameter("winter"))
			assert(wintry["pine"] > 0 and wintry["bare"] > 0)
			assert(wintry["oak"] > 0 and wintry["maple"] > 0)
			assert(node.drops.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			sky.item_selected.emit(5)
			assert(node.forecast == "sunshower" and node.rainfall > 0. and node.cover < .3)
			sky.item_selected.emit(1)
			assert(node.season == 2 and not node.drops.emitting)
			var previous = node.economical
			node.economical = true
			sky.item_selected.emit(3)
			node.publish(room, 0.)
			assert(node.drops.amount == 429 and not node.visitors.visible)
			node.economical = previous
			sky.item_selected.emit(0)
			assert(node.preview_weather.is_empty())
			assert(node.forecast == Climate.predict(room.daylight.civil()))
			break
	clock.item_selected.emit(0)
	assert(room.daylight.preview_hour == -1)


## Exercise the overflow boundary independently of the host window. Without
## a stable gutter the layout never returns to the next frame at 346 x 764.
func check_game_grid(app):
	var page := preload("res://ui/play_page.gd").new(app)
	root.add_child(page)
	var grid := page.column.get_child(0)
	assert(grid.get_child_count() == 8)
	var width := 0.
	for height in [820, 766, 764, 762, 680, 764, 820]:
		page.size = Vector2(346, height)
		await process_frame
		await process_frame
		if width == 0:
			width = grid.size.x
		assert(grid.size.x == width)
		if height in [680, 820]:
			assert((page.body as ScrollContainer).get_v_scroll_bar().visible == (height == 680))
	page.free()


## Game pages must use the shared foreground without restoring live blur.
## A partial close must not re-enable pointer input or alter layout.
func check_game_unfold(popup: ClayPopup):
	popup.set_fraction(.28)
	assert(popup.composite.material == popup.warp)
	assert(popup.warp.shader == preload("res://ui/design/effects/unfold.gdshader"))
	assert(is_equal_approx(popup.warp.get_shader_parameter("progress"), .28))
	assert(popup.warp.get_shader_parameter("origin").is_equal_approx(popup.origin))
	assert(popup.surface.scale == Vector2.ONE)
	assert(popup.surface.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED)
	popup.settle()
	assert(popup.composite.material == null)
	assert(popup.surface.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_ENABLED)


## Exercise dismissal before the entry tween has reached the resting
## frame. The shared warp must reverse without a jump or live 3D frame.
func check_partial_dismissal():
	var popup := ClayPopup.new(Vector2(.75, .1), true, true)
	root.add_child(popup)
	assert(popup.fraction == 1. and not popup.motion and root.disable_3d)
	popup.still = false
	popup.set_fraction(.52)
	popup.dismiss()
	assert(is_equal_approx(popup.fraction, .52) and popup.closing)
	popup.motion.custom_step(.04)
	assert(popup.fraction < .52 and popup.fraction > 0.)
	assert(popup.composite.material == popup.warp and root.disable_3d)
	popup.motion.custom_step(.25)
	await process_frame
	assert(not root.disable_3d)


## Exercise native grabber input, including a release between stops.
func check_difficulty_drag():
	var viewport := SubViewport.new()
	viewport.size = Vector2i(218, 233)
	root.add_child(viewport)
	var slider := preload("res://ui/difficulty_slider.gd").new(
		AppLocalizations.load_locale("zh"), 0
	)
	slider.size = viewport.size
	viewport.add_child(slider)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(28, 204)
	viewport.push_input(press, true)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	for x in [60, 85]:
		drag.position = Vector2(x, 204)
		viewport.push_input(drag, true)
		assert(is_equal_approx(slider.value, (x - 28.) / 162. * 2.))
		assert(is_equal_approx(slider.offset, slider.value))
	press.position = drag.position
	press.pressed = false
	viewport.push_input(press, true)
	assert(slider.value == 1. and slider.step == 1.)
	slider.snap.custom_step(.2)
	assert(slider.offset == 1.)
	viewport.queue_free()


## Exercise the guest form without reading or writing any personal dates.
func check_countdowns(app):
	assert(Countdown.valid_date("2028-02-29"))
	assert(not Countdown.valid_date("2027-02-29"))
	assert(not Countdown.valid_date("2027-04-31"))
	assert(not Countdown.valid_date("2027-13-01"))
	assert(not Countdown.valid_date(""))
	assert(Countdown.days_until("2027-01-01", "2026-12-31") == 1)
	assert(Countdown.days_until("2028-02-28", "2028-03-01") == -2)
	assert(Countdown.days_until("2027-05-20", "2027-05-20") == 0)
	var previous = app.state.vault
	var previous_days = app.state.guest_days
	app.state.vault = preload("res://core/vault.gd").new()
	app.state.guest_days = []
	app.open_countdowns()
	app.add_countdown()
	var form = app.modal_card.get_child(0)
	form.event_field.text = "  "
	form.date_field.pressed.emit()
	var picker = app.dialog
	picker.year.select(2028)
	picker.month.select(1)
	picker.day.select(31)
	picker.month.step_by(1)
	assert(picker.day.value == 29)
	picker.year.select(2100)
	assert(picker.day.value == 28)
	picker.year.select(2000)
	assert(picker.day.maximum == 29)
	picker.year.select(2028)
	picker.day.select(29)
	await process_frame
	await process_frame
	assert(picker.year.size.x >= 68 and picker.year.rows[3].size.x >= 68)
	await capture("countdown-wheels")
	picker.confirm()
	assert(form.target == "2028-02-29")
	form.open_picker()
	assert(app.dialog.year.value == 2028 and app.dialog.day.value == 29)
	app.dialog.month.step_by(1)
	app.back()
	assert(form.target == "2028-02-29" and not is_instance_valid(app.dialog))
	form.submit()
	assert(app.state.countdowns().is_empty())
	form.event_field.text = "  Test  "
	form.submit()
	assert(app.modal_kind == "countdowns")
	var entry: Dictionary = app.state.countdowns().front()
	assert(entry.event == "Test" and entry.date == "2028-02-29" and entry.pending_id.length() == 32)
	assert(app.toast_panel.visible)
	app.toast_panel.hide()
	await capture("countdowns")
	app.back()
	app.state.vault = previous
	app.state.guest_days = previous_days
