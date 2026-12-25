## Capture the offline demo through the real GL renderer. Run with -- --demo
## and an isolated XDG_DATA_HOME so personal layouts never enter the images.
extends SceneTree

const Climate = preload("res://world/climate.gd")


func _initialize():
	call_deferred("capture")


## Freeze civil time and season independently of the device running the review.
func capture():
	if not OS.is_debug_build() or "--demo" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.reduced_motion = true
	var room = app.room
	room.daylight.timer.stop()
	room.daylight.set_time(10, 30)
	room.active = false
	var weather: Climate
	for child in room.layout.get_children():
		if child is Climate:
			weather = child
			child.set_process(false)
			forecast(child, "clear")
		if child.name == "Ocean":
			child.position.y = -.66
			for timer in child.get_children():
				timer.stop()
	weather.publish(room, 0.)
	await shot("home")
	# Capture at logical phone resolution even on a tiling window manager.
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	await shot("phone")
	app.l10n = AppLocalizations.load_locale("zh")
	app.builder_panel.locale = app.l10n

	app.open_settings_modal()
	await process_frame
	var picker = app.modal.find_child("previewTime", true, false)
	var sky = app.modal.find_child("previewWeather", true, false)
	picker.select(11)
	picker.item_selected.emit(11)
	sky.select(1)
	sky.item_selected.emit(1)
	assert(room.daylight.display == "10:00" and weather.forecast == "clear")
	await shot("settings")
	app.close_modal()
	await process_frame
	room.daylight.set_time(10, 30)
	room.active = false
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	app.canvas.hide()
	room.focus = Vector3(0, 1, -2)
	room.camera.size = 15
	room.camera.position = room.focus + room.camera.basis.z * 40
	await shot("garden")
	await district(room)
	room.camera.size = 15
	room.camera.position = room.focus + room.camera.basis.z * 40
	weather.preview_weather = "sunshower"
	weather.refresh(Time.get_datetime_dict_from_system())
	weather.publish(room, 0.)
	weather.drops.preprocess = .9
	weather.drops.restart()
	await shot("rain")
	weather.preview_weather = "clear"
	weather.refresh(Time.get_datetime_dict_from_system())
	weather.publish(room, 0.)
	weather.drops.visible = false
	room.camera.size = 5
	room.camera.position = Vector3(1, .85, 1.3) + room.camera.basis.z * 40
	await shot("pair")
	room.camera.size = 13
	room.camera.position = Vector3(1, 0, 18) + room.camera.basis.z * 40
	await shot("coast")
	room.camera.size = 19
	room.camera.rotation_degrees = Vector3(-29, 24, 0)
	room.camera.position = Vector3(0, .3, 18) + room.camera.basis.z * 40
	await shot("port")
	room.daylight.set_time(17, 45)
	weather.publish(room, 0.)
	await shot("dusk")
	room.daylight.set_time(22, 15)
	weather.publish(room, 0.)
	await shot("harbor_night")
	room.daylight.set_time(10, 30)
	room.camera.rotation_degrees = Vector3(-31, 11, 0)
	room.camera.size = 12
	room.camera.position = Vector3(0, 1.45, -1.9) + room.camera.basis.z * 40
	weather.publish(room, 0.)
	await shot("house")
	room.daylight.set_time(21, 0)
	weather.publish(room, 0.)
	await shot("night")
	room.daylight.set_time(10, 30)
	weather.publish(room, 0.)
	room.camera.rotation_degrees = Vector3(-44, 30, 0)
	room.player.position = Vector3(1.35, 0, -2.4)
	room.update_cutaway()
	room.camera.size = 10
	room.camera.position = Vector3(0, 0, -4) + room.camera.basis.z * 40
	await shot("inside")
	room.camera.size = 6
	room.camera.position = Vector3(2, .6, -4) + room.camera.basis.z * 40
	await shot("living")
	room.player.position = Vector3(.18, 0, 1.46)
	room.update_cutaway()
	room.camera.rotation_degrees = Vector3(-58, 0, 0)
	room.zoom = room.terrain.MIN_ZOOM
	weather.publish(room, 0.)
	room.camera.size = 965
	room.camera.far = 3200
	room.camera.position = room.terrain.CENTER + room.camera.basis.z * 1380
	await shot("island")
	room.camera.size = 96
	room.camera.position = room.terrain.ISLET + room.camera.basis.z * 240
	await shot("lake")
	room.camera.size = 115
	room.camera.rotation_degrees = Vector3(-32, 111, 0)
	room.camera.position = (
		room.terrain.vertices[room.terrain.SLICES * 96 + 4] + room.camera.basis.z * 235
	)
	await shot("cliff")
	room.camera.size = 210
	room.camera.rotation_degrees = Vector3(-27, 17, 0)
	room.camera.position = Vector3(0, 14, -35) + room.camera.basis.z * 300
	await shot("bay")
	room.focus = Vector3(0, 1, -1)
	room.zoom = 1.
	weather.publish(room, 0.)
	room.adjust_camera()
	weather.preview_weather = "snow"
	weather.refresh(Time.get_datetime_dict_from_system())
	weather.publish(room, 0.)
	await shot("winter")
	weather.preview_weather = "clear"
	weather.refresh(Time.get_datetime_dict_from_system())
	weather.publish(room, 0.)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	app.canvas.show()
	app.builder_panel.open()
	await shot("build")
	app.builder_panel.finish(false)
	app.login()
	await shot("pairing")
	app.close_modal()
	app.conversation()
	await shot("chat")
	# Synthetic text stays in the isolated screenshot session. No outbox writes.
	app.state.data.history = [
		{"sender": "guest", "text": "下午去港口散步吗"},
		{"text": "好呀，我在灯塔旁边等你"},
		{"sender": "guest", "text": "雨刚停，山那边的云已经散开了。从家门口沿着海边慢慢走，正好能赶上傍晚第一盏灯亮起来"},
	]
	await app.chat.render()
	await shot("messages")
	app.close_modal()
	await visit_shops(app)
	app.open_games()
	await shot("games")
	var page = app.modal_card.get_child(0)
	page.select_game("kings")
	await shot("tutorial")
	seed(39812)
	app.play.start("kings", "solo")
	var board = app.play.board
	for i in board.solution.size():
		var cell: int = i * board.solution.size() + board.solution[i]
		app.play.move(cell, cell)
		if i == 1:
			await shot("board")
	await shot("result")
	for id in ["shikaku", "arrows", "atoms", "pipes", "snap", "mambo", "mosaic"]:
		page.menu()
		page.select_game(id)
		app.play.start(id, "solo")
		var puzzle = app.play.board
		if id == "arrows":
			page.board_view.show_hint()
		if id == "snap":
			for i in puzzle.solution.size() / 2:
				app.play.move(puzzle.solution[i], puzzle.solution[i])
		if id == "shikaku":
			for pair in puzzle.solution.slice(0, mini(3, puzzle.solution.size() - 1)):
				app.play.move(pair[0], pair[1])
		if id == "atoms":
			for edge in puzzle.solution.keys().slice(0, mini(3, puzzle.solution.size() - 1)):
				for j in puzzle.solution[edge]:
					app.play.move(edge.x, edge.y)
		await shot(id)
	page.menu()
	app.close_modal()
	var fields := PackedStringArray(["p1", "728", "invite", "kings", "coop"])
	if "difficulty" in app.play:
		fields.append("0")
	app.play.dispatch(728, "invite", fields)
	page = app.modal_card.get_child(0)
	assert(page.stage == "offer")
	await shot("invitation")
	# Demo transport never sends. Exercise the host view locally.
	app.play.phase = "waiting"
	app.play.host = true
	page.refresh()
	await shot("waiting")
	app.play.disconnected()
	page.menu()
	page.select_game("kings")
	app.play.start("kings", "coop")
	await shot("unavailable")
	quit()


## Select an actual forecast without changing the game's hourly probability.
func forecast(weather, kind: String):
	for day in range(1, 31):
		var date := {"year": 2026, "month": 6, "day": day, "hour": 10}
		if Climate.predict(date) == kind:
			weather.refresh(date)
			return


## Save only after the new camera transform has been drawn.
func shot(label: String):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("PAWMATE_SHOTS")
	if root.get_texture().get_image().save_png(path.path_join(label + ".png")) != OK:
		quit(1)


## Review the same street, wooded valley and beach at both ends of the tide.
func district(room):
	var rotation: Vector3 = room.camera.rotation
	room.camera.far = 900
	room.camera.rotation_degrees = Vector3(-34, 9, 0)
	room.camera.size = 69
	room.camera.position = Vector3(0, 0, -4) + room.camera.basis.z * 100
	await shot("town")
	room.camera.size = 17
	room.camera.position = Vector3(-13, 1, -2) + room.camera.basis.z * 60
	await shot("street")
	room.camera.rotation_degrees = Vector3(-21, 17, 0)
	room.camera.size = 10
	for i in 4:
		var shop = room.shops[i]
		var entry: Vector3 = shop.entry.global_position
		assert(
			(
				shop.roof.get_node("Sign").text
				== AppLocalizations.load_locale("zh").t(
					preload("res://world/storefront.gd").KEYS[i]
				)
			)
		)
		room.camera.position = entry + Vector3(0, 1.72, -1.65) + room.camera.basis.z * 60
		await shot("facade" + str(i))
	room.camera.rotation_degrees = Vector3(-34, 9, 0)
	room.camera.size = 88
	room.camera.position = Vector3(0, 12, -82) + room.camera.basis.z * 230
	await shot("reserve")
	room.camera.rotation_degrees = Vector3(-44, 30, 0)
	room.camera.size = 15
	var trail := preload("res://world/reserve.gd").trail(-68.)
	var old: Vector3 = room.player.position
	room.player.position = room.terrain.ground(Vector3(trail, 0, -68))
	room.camera.position = room.player.position + Vector3.UP * .8 + room.camera.basis.z * 80
	await shot("trail")
	room.player.position = old
	room.camera.rotation_degrees = Vector3(-34, 9, 0)
	var sea = room.layout.get_node("Ocean")
	room.camera.size = 32
	room.camera.position = (
		room.terrain.vertices[room.terrain.BANDS * 512 + 115]
		+ Vector3.BACK * 4
		+ room.camera.basis.z * 80
	)
	sea.refresh(sea.EPOCH)
	await shot("high_water")
	sea.refresh(sea.EPOCH + 21600)
	await shot("low_water")
	sea.position.y = -.66
	room.camera.rotation = rotation


## Exercise real venue pages in the isolated demo, including a relocation.
func visit_shops(app):
	var room = app.room
	var original: Vector3 = room.player.position
	for i in 4:
		var shop = room.shops[i]
		room.player.position = shop.entry.global_position + Vector3.FORWARD * 2.
		room.focus = room.player.position
		room.adjust_camera()
		assert(not shop.roof.visible and room.roof.visible)
		await shot("interior" + str(i))
		room.player.position = shop.entry.global_position + Vector3.BACK
		room.focus = room.player.position
		room.adjust_camera()
		room.active = true
		app.interactions.activate(shop.entry)
		assert(app.modal_kind == "town")
		var page = app.modal_card.get_child(0)
		if i == 0:
			page.order(0)
			assert(room.plan.groceries == "111000")
		elif i == 1:
			assert(page.base.groceries == "111000")
		else:
			page.start_timer()
			assert(app.get_meta(room.Plan.Town.IDS[i]) > Time.get_ticks_msec())
		await shot(room.Plan.Town.IDS[i])
		if i == 1:
			page.toggle(0)
			assert(room.plan.groceries == "011000")
			page.destinations()
			await shot("relocate")
			var drag = app.builder_panel.mover
			var start: Vector2 = drag.screen(drag.cell + Vector2i.ONE)
			var touch := InputEventScreenTouch.new()
			touch.position = start + drag.global_position
			touch.pressed = true
			root.push_input(touch, true)
			var motion := InputEventScreenDrag.new()
			motion.position = drag.screen(Vector2i(-5, -2)) + drag.global_position
			root.push_input(motion, true)
			assert(not drag.allowed)
			motion.position = drag.screen(Vector2i(6, -6)) + drag.global_position
			root.push_input(motion, true)
			touch.position = motion.position
			touch.pressed = false
			root.push_input(touch, true)
			await shot("dragged")
			assert(drag.allowed)
			app.builder_panel.finish(true)
			assert(room.plan.town == "-6,-3;5,-7;-10,-3;7,-3")
			assert(room.shops[i].entry.global_position == Vector3(13, 0, -8))
		else:
			app.close_modal()
		await process_frame
	room.player.position = original
	room.focus = original
	room.adjust_camera()
