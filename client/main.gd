## Island lifecycle, guest entry and native clay modals for the Godot client.
extends Node

const Room = preload("res://world/room.gd")
const API = preload("res://core/api.gd")
const Session = preload("res://core/session.gd")
const Assets = preload("res://world/assets.gd")
const Joystick = preload("res://world/joystick.gd")
const CountdownPage = preload("res://ui/countdowns.gd")

var l10n: AppLocalizations
var state := Session.new()
var play := preload("res://core/play.gd").new()
var canvas := CanvasLayer.new()
var screen := MarginContainer.new()
var paper_background := ColorRect.new()
var page_root := Control.new()
var room: Room
var chat: ChatPage
var modal: ClayPopup
var modal_card: ClayCard
var modal_kind := ""
var modal_builder: Callable
var modal_stack: Array[Dictionary] = []
var dialog: ClayPopup
var image_preview: ChatImagePreviewPage
var toast_panel: PanelContainer
var toast_label: Label
var toast_left := 0.0
var demo := false
var bundled_world := OS.is_debug_build()
var mode := ""
var busy := false
var loading_layout := false
var next_attempt := 0
var next_sync := 0.0
## Both peers poll faster during movement, then fall back to idle polling.
var motion_window := 0.0
var last_keyboard := -1
var badge: PanelContainer
var badge_label: Label
var trigger := Vector2(.5, .5)
var reduced_motion := FileAccess.file_exists("user://reduced_motion")
var retiring: ClayPopup
var keyboard_inset := 0
var last_notice := ""
var interactions
var builder_panel
var show_recovery_note := false


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _ready():
	var locale := OS.get_locale_language()
	if FileAccess.file_exists("user://language"):
		locale = FileAccess.get_file_as_string("user://language")
	l10n = AppLocalizations.load_locale(locale)
	add_child(canvas)
	canvas.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.theme = PawmateTheme.build_theme()
	page_root.theme = screen.theme
	page_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page_root)
	paper_background.color = PawmateColors.PAPER
	paper_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_root.add_child(paper_background)
	paper_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_toast()
	add_child(state)
	add_child(play)
	play.mount(state)
	play.offered.connect(receive_offer)
	play.gesture.connect(receive_pose)
	state.connection.connect(refresh)
	state.changed.connect(refresh)
	state.layout_requested.connect(fetch_layout)
	state.plan_changed.connect(apply_shared_plan)
	state.day_conflict.connect(func(): notify(l10n.t("dayConflict")))
	state.plan_pending.connect(func(): notify(l10n.t("build_pending")))
	state.plan_conflict.connect(func(): notify(l10n.t("build_conflict")))
	if OS.is_debug_build() and "--demo" in OS.get_cmdline_user_args():
		preview()
		return
	state.restore()
	home()
	state.sync()


## Creates the bottom-centered ink snackbar layer used by app.notify().
func _build_toast():
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.z_index = 50
	layer.theme = screen.theme
	canvas.add_child(layer)
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bottom)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	bottom.add_child(margin)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)
	toast_panel = PanelContainer.new()
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := PawmateColors.surface(PawmateColors.INK, 19, 3)
	box.set_content_margin_all(12)
	box.content_margin_left = 16
	box.content_margin_right = 16
	toast_panel.add_theme_stylebox_override("panel", box)
	center.add_child(toast_panel)
	toast_label = Label.new()
	toast_label.add_theme_font_size_override("font_size", 14)
	toast_label.add_theme_color_override("font_color", PawmateColors.PAPER)
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_label)
	toast_panel.visible = false


## Shows a transient ink-on-paper snackbar-style toast using the current localization.
func notify(message: String):
	if message.is_empty():
		return
	toast_label.text = message
	toast_panel.visible = true
	toast_left = 2.6


## Maps Godot pause/resume/back notifications to session save, release and sync behavior.
func _notification(what):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		state.active = false
		state.realtime.close()
		state.save()
		if room:
			room.release()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		state.active = true
		if state.active and is_inside_tree():
			state.sync()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		state.save()


## Routes cancel/back key input through the same back stack as Android back.
func _input(event):
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		remember_trigger(event.position)
	elif event is InputEventKey and event.pressed:
		var focus := get_viewport().gui_get_focus_owner()
		if focus:
			remember_trigger(focus.get_global_rect().get_center())
	if event.is_action_pressed("ui_cancel"):
		back()
		get_viewport().set_input_as_handled()


## Use world projection for object actions and the tap or focus point for UI.
func remember_trigger(point: Vector2):
	trigger = (point / get_viewport().get_visible_rect().size).clamp(Vector2.ZERO, Vector2.ONE)


## This device preference is independent of the private session.
func toggle_motion():
	reduced_motion = not reduced_motion
	if room:
		room.reduced_motion = reduced_motion
	if reduced_motion:
		var file := FileAccess.open("user://reduced_motion", FileAccess.WRITE)
		if file:
			file.close()
	else:
		DirAccess.remove_absolute("user://reduced_motion")
	if is_instance_valid(modal):
		modal.still = reduced_motion or DisplayServer.get_name() == "headless"


## Resolves the back gesture top-down: preview, dialog, modal, room exit, page stack, then login.
func back():
	if is_instance_valid(image_preview):
		close_preview()
	elif is_instance_valid(dialog):
		close_dialog()
	elif is_instance_valid(modal):
		if modal_kind == "games":
			modal_card.get_child(0).go_back()
		else:
			close_modal()
	elif mode == "room" and room and room.editing:
		builder_panel.finish(false)
	elif is_instance_valid(interactions) and interactions.target:
		interactions.dismiss()
	elif OS.has_feature("android"):
		state.save()
		get_tree().quit()


## Only a debug export may bootstrap from the local archive.
func default_home_scene() -> Node3D:
	return Assets.bundled() if bundled_world else null


## Keep the camera and native pairing stack alive without creating actors or terrain.
func mailbox_only():
	room.active = false
	room.camera.size = 4
	room.camera.rotation_degrees = Vector3(-14, 0, 0)
	room.camera.position = room.camera.basis.z * 6 + Vector3.UP
	room.camera.environment = Environment.new()
	room.camera.environment.background_mode = Environment.BG_COLOR
	room.camera.environment.background_color = Color("#100f16")
	room.camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	room.camera.environment.ambient_light_color = Color("#fff1dd")
	room.mailbox = preload("res://world/mailbox.gd").build(room)
	room.mailbox.position = Vector3.ZERO
	var bubble := ClayIconButton.new(l10n.t("mailbox"), ClayIcon.new("mail", true, 44), login)
	bubble.flat = false
	bubble.add_theme_stylebox_override("normal", PawmateColors.surface(PawmateColors.PAPER, 22, 3))
	page_root.add_child(bubble)
	bubble.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	bubble.position.y -= get_viewport().get_visible_rect().size.x * .36
	if not demo and not state.data.has("me"):
		state.data.me = [.55, -1.15] if state.data.role == "inviter" else [1.7, -1.15]


## Handles Android keyboard insets, snackbar expiry and periodic room ticks/partner interpolation.
func _process(delta):
	var keyboard := (
		DisplayServer.virtual_keyboard_get_height()
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)
		else 0
	)
	if keyboard != last_keyboard:
		last_keyboard = keyboard
		var factor := (
			get_viewport().get_visible_rect().size.y / maxf(1, DisplayServer.window_get_size().y)
		)
		keyboard_inset = int(maxi(0, keyboard) * factor)
		screen.add_theme_constant_override("margin_bottom", keyboard_inset)
		if is_instance_valid(modal):
			modal.update_keyboard(keyboard_inset)
	if toast_panel and toast_panel.visible:
		toast_left -= delta
		if toast_left <= 0:
			toast_panel.visible = false
	if demo or not room or not state.active:
		return
	motion_window = maxf(0., motion_window - delta)
	if state.partner_changed:
		motion_window = 1.
	next_sync -= delta
	if next_sync <= 0:
		next_sync = 1. if state.realtime.ready else (.1 if motion_window > 0 else .5)
		state.room_tick()
	if state.partner_changed and room.player:
		state.partner_changed = false
		var partner_value: Array = state.data.get("partner", [])
		if partner_value.size() == 2:
			room.fast_motion = state.realtime.ready
			room.receive_partner(
				Vector3(partner_value[0], 0, partner_value[1]),
				float(state.data.get("partner_facing", PI / 4.0))
			)


## Tears down pages, room and modal references before mounting or replacing a screen.
func _clear_root():
	for child in page_root.get_children():
		if child == paper_background:
			continue
		page_root.remove_child(child)
		child.queue_free()
	if room:
		room.process_mode = Node.PROCESS_MODE_DISABLED
		room.queue_free()
		room = null
	modal = null
	modal_card = null
	chat = null
	badge = null
	badge_label = null
	last_notice = ""
	interactions = null


## The mailbox keeps onboarding in the same modal stack as chat and settings.
## Closing it leaves the current pose, layout, camera and session untouched.
func login():
	_open_modal_page(func(): return LoginMethodsPage.new(self), "mailbox")


## Compatibility entry point mapping the four pairing actions to their ported pages.
func form(action: String):
	match action:
		"createInvitation":
			open_inviter_setup()
		"acceptInvitation":
			open_invite_link()
		"restoreData":
			open_recovery()
		"addDevice":
			open_device_login()


## Navigates to the ported InviterSetupPage.
func open_inviter_setup():
	_open_modal_page(func(): return InviterSetupPage.new(self), "inviter")


## Navigates to the ported InviteLinkEntryPage.
func open_invite_link():
	_open_modal_page(func(): return InviteLinkEntryPage.new(self), "accept_link")


## Navigates to the ported InviteeAcceptPage with a parsed invite link.
func open_invitee_accept(invite_link: Dictionary):
	_open_modal_page(func(): return InviteeAcceptPage.new(self, invite_link), "invitee")


## Navigates to the ported DeviceLoginPage.
func open_device_login():
	_open_modal_page(func(): return DeviceLoginPage.new(self), "addDevice")


## Navigates to the ported PairingRecoveryPage with an optional prefilled server URL.
func open_recovery(initial_server := ""):
	_open_modal_page(func(): return PairingRecoveryPage.new(self, initial_server), "restoreData")


## Builds the Material SimpleDialog equivalent with English/简体中文 choices.
func show_language_dialog():
	if is_instance_valid(dialog):
		return
	dialog = ClayPopup.new(trigger, reduced_motion, false, is_instance_valid(modal))
	dialog.theme = screen.theme
	dialog.z_index = 40
	canvas.add_child(dialog)
	var scrim := dialog.backdrop
	scrim.gui_input.connect(
		func(event):
			if (
				event is InputEventMouseButton
				and event.pressed
				and event.button_index == MOUSE_BUTTON_LEFT
			):
				close_dialog()
	)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog.surface.add_child(center)
	var card := PanelContainer.new()
	var box := PawmateColors.surface(PawmateColors.CARD, 28, 3)
	box.set_content_margin_all(24)
	card.add_theme_stylebox_override("panel", box)
	card.custom_minimum_size.x = minf(320, get_viewport().get_visible_rect().size.x - 80)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	var title := Label.new()
	title.text = l10n.t("chooseLanguage")
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(title)
	_gap(column, 12)
	column.add_child(_dialog_option(l10n.t("english"), "en"))
	column.add_child(_dialog_option(l10n.t("chinese"), "zh"))


## Creates one full-width dialog option that closes and switches the locale.
func _dialog_option(text: String, code: String) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 48)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", PawmateColors.INK)
	for state_name in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
	button.pressed.connect(
		func():
			close_dialog()
			set_language(code)
	)
	return button


## Frees the currently open lightweight dialog overlay.
func close_dialog():
	if is_instance_valid(dialog):
		dialog.dismiss()
	dialog = null


## Persists the selected locale under user://language and rebuilds visible UI.
func set_language(code: String):
	var file := FileAccess.open("user://language", FileAccess.WRITE)
	if file:
		file.store_string("zh" if code == "zh" else "en")
	apply_locale(code)


## Rebuild localized chrome in place. Keep the world and its camera mounted
## while a language picker belongs to the mailbox or settings.
func apply_locale(code: String):
	l10n = AppLocalizations.load_locale(code)
	if is_instance_valid(room):
		var builder := modal_builder
		var kind := modal_kind
		var previous_stack := modal_stack.duplicate()
		if is_instance_valid(modal):
			trigger = modal.origin
			modal.still = true
		var snapshot := snapshot_view() if room.player else {}
		home(snapshot)
		if builder.is_valid():
			modal_stack.assign(previous_stack)
			_open_modal_page(builder, kind, false)
			modal.settle()


## Temporary guest state survives locale changes without entering the vault.
func snapshot_view() -> Dictionary:
	return {
		"me": [room.player.position.x, room.player.position.z],
		"me_facing": room.player.rotation.y,
		"partner": [room.partner.position.x, room.partner.position.z],
		"plan": room.plan,
		"focus": room.focus,
		"zoom": room.zoom,
		"yaw": room.yaw
	}


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
func _gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)


## Maps HTTP status codes to the Flutter pairing error strings.
func _pairing_error(status: int, fallback: String) -> String:
	if status == 0:
		return l10n.t("serverUnreachable")
	if status == 401:
		return l10n.t("connectionUnauthorized")
	return l10n.t(fallback)


## Validates the member profile and server, calls POST /pairing/invites and transitions to InviteResultCard or home.
func submit_invite(page_node: InviterSetupPage):
	if busy:
		return
	if not page_node.editor.validate():
		return
	var server_error: String = page_node.server_card.validate_server()
	if not server_error.is_empty():
		return
	var base := API.normalize(page_node.server_card.server_field.text)
	if base.is_empty():
		page_node.set_error(l10n.t("invalidServerAddress"))
		return
	busy = true
	page_node.set_loading(true)
	page_node.set_error("")
	var api := API.new()
	add_child(api)
	api.server = base
	var response = await (
		api
		. request(
			"pairing/invites",
			{
				"device_name": OS.get_name(),
				"server_url": base,
				"profile": page_node.editor.profile(),
			}
		)
	)
	var status := api.last_status
	api.queue_free()
	busy = false
	if not is_instance_valid(page_node):
		return
	page_node.set_loading(false)
	if not response is Dictionary:
		if status == 409:
			page_node.set_error(l10n.t("inviteConflict"))
		elif status == 400:
			page_node.set_error(l10n.t("profileRejected"))
		else:
			page_node.set_error(_pairing_error(status, "requestFailed"))
		return
	state.api.server = base
	state.active = true
	state.start(response, str(response.get("role", "inviter")))
	state.data["invite_expires_at"] = str(response.get("expires_at", ""))
	state.save()
	if str(state.data.get("pair_id", "")).is_empty():
		if not demo:
			# Stop publishing the old home's pose under new, unpaired credentials.
			home()
			login()
		_open_modal_page(func(): return InviterSetupPage.new(self), "inviter", false)
		state.sync()
	else:
		home()
		state.sync()


## Calls POST /pairing/invites/redeem with the invite code and profile, then saves credentials and enters home.
func submit_accept(page_node: InviteeAcceptPage):
	if busy:
		return
	if not page_node.editor.validate():
		return
	busy = true
	page_node.set_loading(true)
	page_node.set_error("")
	var base := str(page_node.link.get("server", ""))
	var api := API.new()
	add_child(api)
	api.server = base
	var response = await (
		api
		. request(
			"pairing/invites/redeem",
			{
				"device_name": OS.get_name(),
				"code": str(page_node.link.get("code", "")),
				"profile": page_node.editor.profile(),
			}
		)
	)
	var status := api.last_status
	api.queue_free()
	busy = false
	if not is_instance_valid(page_node):
		return
	page_node.set_loading(false)
	if not response is Dictionary:
		page_node.set_error(
			l10n.t("profileRejected") if status == 400 else _pairing_error(status, "requestFailed")
		)
		return
	state.api.server = base
	state.active = true
	state.start(response, str(response.get("role", "invitee")))
	show_recovery_note = true
	home()
	state.sync()


## Calls POST /pairing/recover with the recovery code, saves the new session and opens home.
func submit_recovery(page_node: PairingRecoveryPage):
	if busy:
		return
	if not page_node.recovery_card.validate():
		return
	var base := API.normalize(page_node.recovery_card.server_field.text)
	if base.is_empty():
		page_node.recovery_card.server_field.set_error(l10n.t("invalidServerAddress"))
		return
	busy = true
	page_node.set_loading(true)
	page_node.set_error("")
	var api := API.new()
	add_child(api)
	api.server = base
	var response = await (
		api
		. request(
			"pairing/recover",
			{
				"recovery_code": page_node.recovery_card.code_field.text.strip_edges(),
			}
		)
	)
	var status := api.last_status
	api.queue_free()
	busy = false
	if not is_instance_valid(page_node):
		return
	page_node.set_loading(false)
	if not response is Dictionary:
		if status == 400:
			page_node.set_error(l10n.t("invalidRecoveryCode"))
		else:
			page_node.set_error(l10n.t("couldNotRestore"))
		return
	state.api.server = base
	state.active = true
	state.start(response, str(response.get("role", "inviter")))
	show_recovery_note = true
	home()
	state.sync()


## Calls POST /pairing/devices/login-codes/redeem with device name and code, then enters home.
func submit_device(page_node: DeviceLoginPage):
	if busy:
		return
	if not page_node.validate():
		return
	var base := API.normalize(page_node.server_field.text)
	if base.is_empty():
		page_node.server_field.set_error(l10n.t("invalidServerAddress"))
		return
	busy = true
	page_node.set_loading(true)
	page_node.set_error("")
	var api := API.new()
	add_child(api)
	api.server = base
	var response = await (
		api
		. request(
			"pairing/devices/login-codes/redeem",
			{
				"device_name": page_node.name_field.text.strip_edges(),
				"code": page_node.code_field.text.strip_edges(),
			}
		)
	)
	var status := api.last_status
	api.queue_free()
	busy = false
	if not is_instance_valid(page_node):
		return
	page_node.set_loading(false)
	if not response is Dictionary:
		page_node.set_error(
			l10n.t("invalidDeviceCode") if status == 400 else l10n.t("couldNotSignIn")
		)
		return
	state.api.server = base
	state.active = true
	state.start(response, str(response.get("role", "inviter")))
	home()
	state.sync()


## Revalidates the pending invitation status and navigates home once paired.
func refresh_pairing(page_node: InviterSetupPage):
	if busy:
		return
	page_node.set_loading(true)
	await state.sync()
	if not is_instance_valid(page_node):
		return
	page_node.set_loading(false)
	if demo and not str(state.data.get("pair_id", "")).is_empty():
		home()


## A pending invitation can complete even after leaving the mailbox.
func refresh():
	if mode != "room":
		return
	if demo:
		if not str(state.data.get("pair_id", "")).is_empty() and state.active:
			home()
		return
	var unread := int(state.data.get("unread", 0))
	if is_instance_valid(badge) and is_instance_valid(badge_label):
		badge.visible = unread > 0
		badge_label.text = "99+" if unread > 99 else str(unread)
	if is_instance_valid(badge):
		badge.reset_size()
	var notice := ""
	if state.api.revoked:
		notice = "connectionUnauthorized"
	elif not state.online:
		notice = "connectionOffline"
	elif not state.persistent:
		notice = "localChatStorageError"
	elif show_recovery_note:
		notice = "saveRecoveryCodeDetails"
	if notice != last_notice:
		last_notice = notice
		if not notice.is_empty():
			notify(l10n.t(notice))


## Enters the offline demo room without touching stored credentials or the network.
func preview():
	# Suspend session polling even when an invitation is waiting for a partner.
	state.active = false
	home()


## Every start lands on the island. Guests can play and build locally while
## a pending invitation continues polling independently of room position.
func home(snapshot: Dictionary = {}):
	if is_instance_valid(modal):
		modal_stack.clear()
		close_modal()
	play.leave()
	mode = "room"
	demo = not state.active or str(state.data.get("pair_id", "")).is_empty()
	_clear_root()
	paper_background.visible = false
	play.demo = demo
	room = Room.new()
	room.preview = demo
	room.released_hands.connect(func(): play.pose("release"))
	room.reduced_motion = reduced_motion
	add_child(room)
	var data: Dictionary = state.data
	if demo:
		data = {
			"me": [.18, 5.46], "partner": [1.98, 5.13], "me_facing": .42, "partner_facing": -.45
		}
		data.merge(snapshot, true)
	var custom = state.vault.read("user://home.paw") if str(data.get("world", "")) != "" else null
	var scene = (
		Assets.cached(custom, str(data.world), state.vault) if custom is PackedByteArray else null
	)
	if not scene or not room.install(scene, str(data.get("role", "inviter")), data):
		if str(data.get("world", "")) != "":
			data.erase("world")

		var bundled = default_home_scene()
		if not bundled or not room.install(bundled, str(data.get("role", "inviter")), data):
			mailbox_only()
			return
	show_world(data, snapshot)


## Only expose controls once the complete world has been validated.
func show_world(data: Dictionary, snapshot: Dictionary):
	if demo:
		room.focus = Vector3(0, .85, 4.2)
		room.zoom = 1.17
	if snapshot.has("focus"):
		room.zoom = snapshot.zoom
		room.focus = snapshot.focus
		room.yaw = snapshot.yaw
	room.adjust_camera()
	var hud := VBoxContainer.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_theme_constant_override("separation", 0)
	page_root.add_child(hud)
	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 12)
	top_margin.add_theme_constant_override("margin_right", 12)
	top_margin.add_theme_constant_override("margin_top", 12)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top_margin)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 4)
	top_margin.add_child(top)
	var profile: Dictionary = data.get("profile", {})
	var partner_profile: Dictionary = data.get("partner_profile", {})
	var avatars := CoupleHeaderAvatars.new(
		str(profile.get("avatar_base64", "")),
		str(partner_profile.get("avatar_base64", "")),
		str(profile.get("nickname", "")),
		str(partner_profile.get("nickname", "")),
		l10n.t("yourProfile"),
		l10n.t("partnerProfile"),
		44.0
	)
	var portraits := CoupleHeaderAvatars.button(
		l10n.t("openCoupleDetails"), open_details_modal, avatars
	)
	portraits.mouse_filter = Control.MOUSE_FILTER_STOP
	var identity := VBoxContainer.new()
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(identity)
	identity.add_child(portraits)
	var clock := Label.new()
	clock.name = "IslandClock"
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_theme_font_override("font", PawmateTheme.font(700))
	clock.add_theme_font_size_override("font_size", 15)
	clock.add_theme_color_override("font_color", PawmateColors.ISLAND_INK)
	clock.add_theme_stylebox_override(
		"normal", PawmateColors.surface(PawmateColors.ISLAND_PAPER, 10, 1)
	)
	clock.custom_minimum_size.y = 25
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	identity.add_child(clock)
	clock.text = room.daylight.display
	room.daylight.minute_changed.connect(func(value): clock.text = value)
	_gap_horizontal(top)
	if not demo:
		room.moved.connect(
			func(point: Vector2, facing: float):
				if motion_window <= 0 and not state.realtime.ready:
					next_sync = 0.
				motion_window = 1.
				state.data.me = [point.x, point.y]
				state.data.me_facing = facing
				state.schedule_save()
		)
		data.me = [room.player.position.x, room.player.position.z]
		if not data.has("me_facing"):
			data.me_facing = wrapf(room.player.rotation.y, -PI, PI)
		var chat_icon := ClayIcon.new("chat", true, 40.0)
		var chat_button := ClayIconButton.new(l10n.t("chat"), chat_icon, conversation)
		top.add_child(chat_button)
		badge = PanelContainer.new()
		badge.add_theme_stylebox_override("panel", _badge_style())
		badge.position = Vector2(26, 0)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.visible = false
		chat_button.add_child(badge)
		badge_label = Label.new()
		badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_label.add_theme_font_override("font", PawmateTheme.font(500))
		badge_label.add_theme_font_size_override("font_size", 10)
		badge_label.add_theme_color_override("font_color", PawmateColors.PAPER)
		badge_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(badge_label)
	builder_panel = preload("res://ui/build_panel.gd").new()
	page_root.add_child(builder_panel)
	builder_panel.mount(room, hud, l10n, state, demo)
	builder_panel.notice.connect(func(key): notify(l10n.t(key)))
	var edit_button := ClayIconButton.new(
		l10n.t("build_open"), ClayIcon.new("build", true, 44), builder_panel.open
	)
	edit_button.visible = room.building != null
	room.installed.connect(func(): edit_button.visible = room.building != null)
	top.add_child(
		ClayIconButton.new(
			l10n.t("countdowns"), ClayIcon.new("countdowns", true, 40), open_countdowns
		)
	)
	top.add_child(ClayIconButton.new(l10n.t("games"), ClayIcon.new("game", true, 38), open_games))
	top.add_child(edit_button)
	if not demo and data.has("conflict"):
		notify(l10n.t("build_conflict"))
	var settings_icon := ClayIcon.new("life", true, 40.0)
	top.add_child(ClayIconButton.new(l10n.t("settings"), settings_icon, open_settings_modal))
	# Keep icon silhouettes readable on both dark trees and bright snow.
	for button in top.get_children():
		if button is ClayIconButton:
			button.flat = false
			button.custom_minimum_size = Vector2(48, 48)
			for style in ["normal", "hover", "pressed"]:
				var fill := (
					PawmateColors.ISLAND_PAPER if style == "normal" else PawmateColors.ISLAND_ACCENT
				)
				button.add_theme_stylebox_override(
					style, PawmateColors.surface(fill, 15, 1 if style == "pressed" else 2)
				)
	interactions = preload("res://world/interactions.gd").new()
	room.add_child(interactions)
	var actions := {"mailbox": login, "build_open": builder_panel.open}
	for id in room.Plan.Town.IDS.size():
		actions[room.Plan.Town.IDS[id]] = open_shop.bind(id)
	actions.periodCalendar = open_period_calendar
	for key in interactions.STANDING:
		actions[key] = open_games if key == "games" else interact.bind(key)
	interactions.mount(room, page_root, l10n, actions)
	interactions.triggered.connect(remember_trigger)
	var stick := Joystick.new()
	stick.room = room
	page_root.add_child(stick)
	stick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	refresh()


## The entrance interaction has already checked range and visibility.
func open_shop(id: int):
	_open_modal_page(func(): return preload("res://ui/shop_page.gd").new(self, id), "town")


## Period dates use their own paired calendar, separate from countdowns and chat.
func open_period_calendar():
	_open_modal_page(
		func(): return preload("res://ui/period_calendar.gd").new(self), "periodCalendar"
	)


## Keep the list on the modal stack while the user chooses a date.
func open_countdowns():
	_open_modal_page(func(): return CountdownPage.new(self), "countdowns")


## Back cancels the form without modifying saved events.
func add_countdown(original: Dictionary = {}):
	_open_modal_page(func(): return CountdownPage.new(self, true, original), "newDay")


## Open the puzzle selector over the paused island.
func open_games():
	_open_modal_page(func(): return preload("res://ui/play_page.gd").new(self), "games")


## Never displace a chat draft, login or edit session for a game invitation.
func receive_offer():
	if not room or not room.player or room.editing or is_instance_valid(modal):
		play.leave()
	else:
		open_games()


func interact(key: String):
	if key == "holdHands" and room.gesture == key:
		key = "release"
	if play.pose(key):
		room.emote(key, true)
	else:
		notify(l10n.t("unavailable"))


func receive_pose(key: String):
	if not room or not room.player:
		return
	if key == "release" or (room.active and interactions and interactions.reachable(room.partner)):
		room.emote(key, false)
	elif key == "holdHands":
		play.pose("release")


func _badge_style() -> StyleBoxFlat:
	var box := PawmateColors.surface(PawmateColors.INK, 9, 3)
	box.content_margin_left = 5
	box.content_margin_right = 5
	box.content_margin_top = 1
	box.content_margin_bottom = 1
	return box


## Adds a flexible horizontal spacer matching Flutter `Spacer()`.
func _gap_horizontal(parent: Node):
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)


## Preserve the trigger when returning from nested mailbox or settings pages.
func _modal_canvas(kind: String, builder: Callable, remember := true, backwards := false):
	if is_instance_valid(modal):
		if remember and modal_builder.is_valid() and kind != modal_kind:
			modal_stack.append({"builder": modal_builder, "kind": modal_kind})
		modal.settle()
		chat = null
	else:
		room.active = false
		room.release()
		if interactions:
			interactions.dismiss()
		if is_instance_valid(retiring):
			retiring.hide()
			retiring.queue_free()
		modal = ClayPopup.new(trigger, reduced_motion, kind == "games")
		modal.theme = screen.theme
		modal.z_index = 20
		canvas.add_child(modal)
	modal_kind = kind
	modal_builder = builder
	modal_card = ClayCard.new(PawmateColors.PAPER, 6)
	modal.fit_card(
		modal_card,
		"guest_details" if demo and kind == "details" else kind,
		keyboard_inset,
		backwards
	)


## Mount a localized page inside the compact modal.
func _open_modal_page(builder: Callable, kind: String, remember := true, backwards := false):
	_modal_canvas(kind, builder, remember, backwards)
	var page_node: ClayScaffold = builder.call()
	modal_card.add_child(page_node)
	page_node.label_back(l10n.t("back"))
	page_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_node.size_flags_vertical = Control.SIZE_EXPAND_FILL


## Closes the current modal page or restores the previous modal page from the modal stack.
func close_modal():
	if modal_kind == "games":
		play.leave()
	if is_instance_valid(dialog):
		close_dialog()
	if not modal_stack.is_empty():
		var entry: Dictionary = modal_stack.pop_back()
		_open_modal_page(entry.builder, entry.kind, false, true)
		return
	if is_instance_valid(retiring):
		retiring.hide()
		retiring.queue_free()
	if is_instance_valid(modal):
		retiring = modal
		retiring.dismiss()
	modal = null
	modal_card = null
	chat = null
	modal_kind = ""
	modal_builder = Callable()
	modal_stack.clear()
	if is_instance_valid(room):
		room.active = room.player != null
	state.save()


## Legacy alias closing the modal and resuming the room.
func close_panel():
	close_modal()


## Opens CoupleDetailsPage as a modal and clears the recovery reminder banner.
func open_details_modal():
	show_recovery_note = false
	_open_modal_page(func(): return CoupleDetailsPage.new(self), "details")
	refresh()


## Opens SettingsPage as a modal, pushing the previous modal onto the modal stack.
func open_settings_modal():
	_open_modal_page(func(): return SettingsPage.new(self, state.api.server), "settings")


## Pushes PairingRecoveryPage inside the modal stack from settings.
func open_recovery_from_modal():
	_open_modal_page(func(): return PairingRecoveryPage.new(self, state.api.server), "recovery")


## Opens the full-size chat modal composed from the ported ChatPage components.
func conversation():
	_modal_canvas("chat", func(): return null, true)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_card.add_child(column)
	var bar := HBoxContainer.new()
	bar.custom_minimum_size.y = 48
	bar.add_theme_constant_override("separation", 0)
	column.add_child(bar)
	var heading := Label.new()
	heading.text = l10n.t("chat")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", PawmateTheme.font(700))
	heading.add_theme_font_size_override("font_size", 20)
	heading.add_theme_color_override("font_color", PawmateColors.INK)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(heading)
	var close := ClayIconButton.new(l10n.t("back"), ClayIcon.new("close", true, 28), close_modal)
	bar.add_child(close)
	chat = ChatPage.new(self, state)
	column.add_child(chat)


## Legacy alias opening the ported SettingsPage modal.
func settings():
	open_settings_modal()


## Legacy alias opening the ported CoupleDetailsPage modal.
func details():
	open_details_modal()


## Opens a native image picker, validates/decodes/crops to 256px PNG and returns base64.
func pick_image(handler: Callable):
	var dialog_node := FileDialog.new()
	dialog_node.use_native_dialog = true
	dialog_node.access = FileDialog.ACCESS_FILESYSTEM
	dialog_node.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog_node.filters = PackedStringArray(["*.png, *.jpg, *.jpeg ; PNG / JPEG"])
	add_child(dialog_node)
	dialog_node.file_selected.connect(
		func(path: String):
			var source := path
			if source.begins_with("file://"):
				source = source.trim_prefix("file://").uri_decode()
			# Android's native picker returns a content:// SAF URI. FileAccess can
			# read it, but Image.load(path) infers format from a filesystem suffix
			# and fails on URIs, so decode the raw bytes by their magic header.
			var file := FileAccess.open(source, FileAccess.READ)
			if not file:
				handler.call("")
				return
			var bytes := file.get_buffer(10485760 + 1)
			file.close()
			if bytes.is_empty() or bytes.size() > 10485760:
				handler.call("")
				return
			var image := decode_avatar_image(bytes)
			if image == null:
				handler.call("")
				return
			var longest := maxi(image.get_width(), image.get_height())
			var scale := 512.0 / float(longest)
			if scale < 1.0:
				image.resize(
					clampi(int(round(image.get_width() * scale)), 1, 512),
					clampi(int(round(image.get_height() * scale)), 1, 512),
					Image.INTERPOLATE_LANCZOS
				)
			var side := mini(image.get_width(), image.get_height())
			image = image.get_region(
				Rect2i(
					Vector2i((image.get_width() - side) / 2, (image.get_height() - side) / 2),
					Vector2i(side, side)
				)
			)
			image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
			var encoded := image.save_png_to_buffer()
			if encoded.size() > 256 * 1024:
				handler.call("")
				return
			handler.call(Marshalls.raw_to_base64(encoded))
	)
	dialog_node.canceled.connect(func(): dialog_node.queue_free())
	dialog_node.visibility_changed.connect(
		func():
			if not dialog_node.visible:
				dialog_node.queue_free()
	)
	dialog_node.popup_centered_ratio(0.9)


## Decodes PNG/JPEG/WebP avatar bytes without relying on a filesystem extension.
func decode_avatar_image(bytes: PackedByteArray) -> Image:
	if bytes.size() < 12:
		return null
	var image := Image.new()
	var header := bytes.slice(0, 12).hex_encode()
	var result := ERR_FILE_UNRECOGNIZED
	if header.begins_with("89504e470d0a1a0a"):
		result = image.load_png_from_buffer(bytes)
	elif header.begins_with("ffd8ff"):
		result = image.load_jpg_from_buffer(bytes)
	elif header.begins_with("52494646") and header.substr(16, 8) == "57454250":
		result = image.load_webp_from_buffer(bytes)
	if result != OK and image.load_png_from_buffer(bytes) != OK:
		if image.load_jpg_from_buffer(bytes) != OK and image.load_webp_from_buffer(bytes) != OK:
			return null
	if image.get_width() < 1 or image.get_height() < 1:
		return null
	if image.get_width() * image.get_height() > 40000000:
		return null
	return image


## Opens a native file picker (optionally image-filtered) and forwards the chosen path.
func pick_file(handler: Callable, images := false):
	var dialog_node := FileDialog.new()
	dialog_node.use_native_dialog = true
	dialog_node.access = FileDialog.ACCESS_FILESYSTEM
	dialog_node.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	if images:
		dialog_node.filters = PackedStringArray(["*.png,*.jpg,*.jpeg ; PNG / JPEG"])
	add_child(dialog_node)
	dialog_node.file_selected.connect(handler)
	dialog_node.canceled.connect(func(): dialog_node.queue_free())
	dialog_node.visibility_changed.connect(
		func():
			if not dialog_node.visible:
				dialog_node.queue_free()
	)
	dialog_node.popup_centered_ratio(0.9)


## Opens a native save dialog with a suggested filename and forwards the destination.
func pick_save_file(filename: String, handler: Callable):
	var dialog_node := FileDialog.new()
	dialog_node.use_native_dialog = true
	dialog_node.access = FileDialog.ACCESS_FILESYSTEM
	dialog_node.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog_node.current_file = filename.get_file()
	add_child(dialog_node)
	dialog_node.file_selected.connect(handler)
	dialog_node.canceled.connect(func(): dialog_node.queue_free())
	dialog_node.visibility_changed.connect(
		func():
			if not dialog_node.visible:
				dialog_node.queue_free()
	)
	dialog_node.popup_centered_ratio(0.9)


## Opens the attachment dialog with send-file and send-photo rows.
func show_attachment_sheet(on_file: Callable, on_photo: Callable):
	if is_instance_valid(dialog):
		close_dialog()
	dialog = ClayPopup.new(trigger, reduced_motion, false, is_instance_valid(modal))
	dialog.theme = screen.theme
	dialog.z_index = 45
	canvas.add_child(dialog)
	var scrim := dialog.backdrop
	scrim.gui_input.connect(
		func(event):
			if (
				event is InputEventMouseButton
				and event.pressed
				and event.button_index == MOUSE_BUTTON_LEFT
			):
				close_dialog()
	)
	var align := CenterContainer.new()
	align.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog.surface.add_child(align)
	var sheet := ClayCard.new(PawmateColors.PAPER, 24)
	sheet.custom_minimum_size.x = minf(320, get_viewport().get_visible_rect().size.x - 64)
	align.add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	sheet.add_child(column)
	var title := Label.new()
	title.text = l10n.t("chatAttachments")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(title)
	_gap(column, 8)
	column.add_child(_sheet_option("file", l10n.t("sendFile"), on_file))
	column.add_child(_sheet_option("photo", l10n.t("sendPhoto"), on_photo))


## Builds one attachment-sheet option row with clay icon and localized label.
func _sheet_option(symbol: String, label: String, callback: Callable) -> Button:
	var button := Button.new()
	button.flat = true
	button.custom_minimum_size = Vector2(0, 48)
	button.focus_mode = Control.FOCUS_ALL
	button.accessibility_name = label
	for state_name in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(ClayIcon.new(symbol, true, 28))
	var text := Label.new()
	text.text = label
	text.add_theme_font_override("font", PawmateTheme.font(500))
	text.add_theme_font_size_override("font_size", 14)
	text.add_theme_color_override("font_color", PawmateColors.INK)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	button.pressed.connect(
		func():
			close_dialog()
			if callback.is_valid():
				callback.call()
	)
	return button


## Pushes the full-screen zoomable image preview overlay above dialogs/modals.
func show_image_preview(name: String, bytes: PackedByteArray):
	if is_instance_valid(image_preview):
		return
	image_preview = ChatImagePreviewPage.new(self, name, bytes)
	image_preview.theme = screen.theme
	canvas.add_child(image_preview)
	image_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image_preview.z_index = 45


## Frees the full-screen image preview overlay and returns to the chat modal.
func close_preview():
	if is_instance_valid(image_preview):
		image_preview.queue_free()
	image_preview = null


## Downloads and verifies the server-advertised custom room GLB and swaps it into the live room.
func fetch_layout(digest: String):
	if loading_layout or Time.get_ticks_msec() < next_attempt or demo or not room or room.editing:
		return
	loading_layout = true
	var current_room := room
	var waiting := not room.player
	var session := state.data
	var bytes = await state.download_world() if digest else null
	var models: Dictionary = {}
	var index: Dictionary = {}
	if bytes is PackedByteArray and API.digest(bytes) == digest:
		index = Assets.catalog(bytes)
		if not index.is_empty():
			models = await state.download_parts(index)
	loading_layout = false
	if (
		not is_instance_valid(current_room)
		or room != current_room
		or room.editing
		or not is_same(session, state.data)
	):
		return
	if not digest and not bundled_world:
		state.data.erase("world")
		state.save()
		home()
		return
	var scene = default_home_scene() if digest.is_empty() else null
	if bytes is PackedByteArray:
		if index.is_empty():
			scene = Assets.decode(bytes, digest)
		else:
			scene = Assets.assemble(index, func(_id, sha): return models.get(sha))
	var starter := room.mailbox
	if not scene or not room.install(scene, state.data.role, state.data):
		notify(l10n.t("roomError"))
		next_attempt = Time.get_ticks_msec() + 60000
		return
	if bytes != null:
		state.vault.write(bytes, "user://home.paw")
	if waiting:
		starter.queue_free()
		for child in room.get_children():
			if child is StaticBody3D:
				child.queue_free()
		room.camera.environment = null
		for child in page_root.get_children():
			if child != paper_background:
				child.queue_free()
		room.active = not is_instance_valid(modal)
		show_world(state.data, {})
	state.data.world = digest
	state.data.me = [room.player.position.x, room.player.position.z]
	state.data.me_facing = wrapf(room.player.rotation.y, -PI, PI)
	state.published.clear()
	state.save()


## Rebuild only the house on a remote edit. An open editor keeps its draft.
func apply_shared_plan():
	if not demo and room and room.building and not room.editing:
		room.rebuild(state.data.plan)
		room.relocate()
		state.data.me = [room.player.position.x, room.player.position.z]
		state.schedule_save()
