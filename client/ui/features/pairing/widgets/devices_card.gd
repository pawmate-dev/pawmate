## Port of Flutter `DevicesCard`: paired devices and one-time login codes.
class_name DevicesCard
extends HanddrawnCard

var app
var devices: Array = []
var code: Dictionary = {}
var error_message := ""
var busy := false
var list_column: VBoxContainer
var footer: VBoxContainer


## Builds the my-devices card with help copy, device list column and footer rebuild slot.
func _init(owner_app):
	super(PawmateColors.CARD)
	app = owner_app
	var l10n: AppLocalizations = app.l10n
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	var title := Label.new()
	title.text = l10n.t("myDevices")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(title)
	_gap(column, 8)
	var help := Label.new()
	help.text = l10n.t("devicesHelp")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", PawmateColors.INK)
	help.add_theme_constant_override("line_spacing", 2)
	column.add_child(help)
	list_column = VBoxContainer.new()
	list_column.add_theme_constant_override("separation", 0)
	column.add_child(list_column)
	footer = VBoxContainer.new()
	footer.add_theme_constant_override("separation", 0)
	column.add_child(footer)
	refresh.call_deferred()


## Resets device error/busy state before a rebuild.
func _call_error():
	error_message = ""
	busy = false
	_rebuild_footer()


## Runs a device operation with shared busy/error handling.
func _perform(operation: Callable):
	busy = true
	error_message = ""
	_rebuild_footer()
	var ok: bool = await operation.call()
	busy = false
	if not ok and error_message.is_empty():
		error_message = app.l10n.t("couldNotReachRetry")
	_rebuild_footer()


## Reloads the paired device list from the server and reports unauthorized/network failures.
func refresh():
	busy = true
	_rebuild_footer()
	var reply = await app.state.api.request("pairing/devices")
	if reply is Dictionary:
		devices = reply.get("devices", [])
		error_message = ""
	else:
		error_message = app.l10n.t(
			"connectionUnauthorized" if app.state.api.last_status == 401 else "couldNotReachRetry"
		)
	busy = false
	_rebuild_list()
	_rebuild_footer()


## Requests a single-use device login code and shows it in the card footer.
func add_device():
	busy = true
	_rebuild_footer()
	var reply = await app.state.api.request("pairing/devices/login-codes", {})
	if reply is Dictionary:
		code = reply
		error_message = ""
	else:
		error_message = app.l10n.t(
			"connectionUnauthorized" if app.state.api.last_status == 401 else "couldNotReachRetry"
		)
	busy = false
	_rebuild_footer()


## Confirms and revokes a remote device, then refreshes the list.
func remove_device(device: Dictionary):
	var l10n: AppLocalizations = app.l10n
	var dialog := ConfirmationDialog.new()
	dialog.title = l10n.format("signOutDeviceTitle", {"name": device.get("name", "")})
	dialog.dialog_text = l10n.t("signOutDeviceHelp")
	dialog.ok_button_text = l10n.t("signOutDevice")
	dialog.cancel_button_text = l10n.t("cancel")
	add_child(dialog)
	dialog.confirmed.connect(
		func():
			busy = true
			_rebuild_footer()
			await app.state.api.request(
				"pairing/devices/" + str(device.get("id", "")), null, HTTPClient.METHOD_DELETE
			)
			var reply = await app.state.api.request("pairing/devices")
			if reply is Dictionary:
				devices = reply.get("devices", [])
			busy = false
			_rebuild_list()
			_rebuild_footer()
	)
	dialog.popup_centered()


## Rebuilds device rows with names, dates and sign-out buttons matching Flutter's DevicesCard.
func _rebuild_list():
	_clear(list_column)
	for device in devices:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var top := MarginContainer.new()
		top.add_theme_constant_override("margin_top", 8)
		top.add_theme_constant_override("margin_bottom", 8)
		row.add_child(top)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 0)
		top.add_child(inner)
		var name_label := Label.new()
		name_label.text = str(device.get("name", ""))
		name_label.add_theme_font_override("font", PawmateTheme.font(500))
		name_label.add_theme_font_size_override("font_size", 14)
		name_label.add_theme_color_override("font_color", PawmateColors.INK)
		inner.add_child(name_label)
		var sub := Label.new()
		if device.get("current", false):
			sub.text = app.l10n.t("thisDevice")
		else:
			sub.text = app.l10n.format(
				"addedDate", {"date": str(device.get("created_at", "")).substr(0, 10)}
			)
		sub.add_theme_font_size_override("font_size", 14)
		sub.add_theme_color_override("font_color", PawmateColors.INK)
		inner.add_child(sub)
		if not device.get("current", false):
			inner.add_child(
				PawmateTextButton.new(
					app.l10n.t("signOutDevice"), remove_device.bind(device), "logout"
				)
			)
		list_column.add_child(row)


## Rebuilds busy indicator, actions, generated login code and error note below the device list.
func _rebuild_footer():
	_clear(footer)
	var l10n: AppLocalizations = app.l10n
	if busy:
		var progress := ProgressBar.new()
		progress.indeterminate = true
		progress.custom_minimum_size.y = 4
		var progress_wrap := MarginContainer.new()
		for edge in ["left", "right", "top", "bottom"]:
			progress_wrap.add_theme_constant_override("margin_" + edge, 12)
		progress_wrap.add_child(progress)
		footer.add_child(progress_wrap)
	var refresh_button := PawmateTextButton.new(l10n.t("refreshDevices"), refresh, "refresh")
	refresh_button.set_enabled(not busy)
	footer.add_child(refresh_button)
	var add_button := HanddrawnButton.new(
		l10n.t("addDeviceAction"), add_device, true, "add_to_queue"
	)
	add_button.set_enabled(not busy)
	footer.add_child(add_button)
	if not code.is_empty():
		_gap(footer, 16)
		var help := Label.new()
		help.text = l10n.t("newDeviceCodeHelp")
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.add_theme_font_size_override("font_size", 14)
		help.add_theme_color_override("font_color", PawmateColors.INK)
		footer.add_child(help)
		_gap(footer, 8)
		var code_label := Label.new()
		code_label.text = str(code.get("code", ""))
		code_label.add_theme_font_override("font", _mono())
		code_label.add_theme_font_size_override("font_size", 14)
		code_label.add_theme_color_override("font_color", PawmateColors.INK)
		footer.add_child(code_label)
		var expires := Label.new()
		expires.text = l10n.format(
			"singleUseExpires", {"date": str(code.get("expires_at", "")).substr(0, 10)}
		)
		expires.add_theme_font_size_override("font_size", 14)
		expires.add_theme_color_override("font_color", PawmateColors.INK)
		footer.add_child(expires)
		footer.add_child(
			PawmateTextButton.new(
				l10n.t("copyLoginCode"),
				func():
					DisplayServer.clipboard_set(str(code.get("code", "")))
					app.notify(l10n.t("deviceCodeCopied")),
				"copy"
			)
		)
	if not error_message.is_empty():
		_gap(footer, 12)
		footer.add_child(PairingErrorNote.new(error_message))


## Creates the monospace font used for server URLs and technical values.
static func _mono() -> SystemFont:
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["monospace", "DejaVu Sans Mono", "Noto Sans Mono"])
	return mono


## Removes and frees every child of the container before a rebuild.
static func _clear(parent: Node):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	parent.add_child(node)
