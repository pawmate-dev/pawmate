## Port of Flutter `DeviceLoginPage`.
class_name DeviceLoginPage
extends HanddrawnScaffold

var app
var server_field: HanddrawnTextField
var code_field: HanddrawnTextField
var name_field: HanddrawnTextField
var sign_in_button: HanddrawnButton
var error_wrap: MarginContainer
var error_note: PairingErrorNote


## Builds the blue-paper device sign-in card with three fields, primary sign-in button and centered back text button.
func _init(owner_app):
	app = owner_app
	var l10n: AppLocalizations = app.l10n
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card := HanddrawnCard.new(PawmateColors.CARD)
	column.add_child(card)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 0)
	card.add_child(inner)
	var icon_center := CenterContainer.new()
	icon_center.add_child(AccessDoodleIcon.new("addDevice", 80.0, PawmateColors.LAVENDER))
	inner.add_child(icon_center)
	_gap(inner, PawmateSpace.LARGE)
	var title := Label.new()
	title.text = l10n.t("signInAnotherDevice")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	inner.add_child(title)
	_gap(inner, 12)
	var help := Label.new()
	help.text = l10n.t("deviceSignInHelp")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	help.add_theme_constant_override("line_spacing", 2)
	inner.add_child(help)
	_gap(inner, 20)
	server_field = HanddrawnTextField.new(l10n.t("serverUrl"), l10n.t("serverUrlHint"))
	inner.add_child(server_field)
	_gap(inner, 12)
	code_field = HanddrawnTextField.new(l10n.t("deviceLoginCode"))
	inner.add_child(code_field)
	_gap(inner, 12)
	name_field = HanddrawnTextField.new(l10n.t("deviceName"))
	name_field.text = l10n.t("myDeviceName")
	inner.add_child(name_field)
	_gap(inner, 20)
	sign_in_button = HanddrawnButton.new(
		l10n.t("signIn"), func(): app.submit_device(self), true, "devices"
	)
	inner.add_child(sign_in_button)
	var back_row := HBoxContainer.new()
	back_row.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(back_row)
	back_row.add_child(PawmateTextButton.new(l10n.t("back"), func(): app.back()))
	error_wrap = MarginContainer.new()
	error_wrap.visible = false
	error_wrap.add_theme_constant_override("margin_top", 16)
	column.add_child(error_wrap)
	var body := HanddrawnScaffold.scroll_body(column, [20, 20, 20, 20])
	super(l10n.t("bringHome"), body, [], app.back)


## Updates waiting/saving labels and disables form controls while busy.
func set_loading(value: bool):
	sign_in_button.set_label(app.l10n.t("signingIn" if value else "signIn"))
	sign_in_button.set_enabled(not value)
	for field in [server_field, code_field, name_field]:
		field.set_enabled(not value)


## Validates fields and writes Flutter-equivalent field errors before submission.
func validate() -> bool:
	var l10n: AppLocalizations = app.l10n
	var ok := true
	if server_field.text.strip_edges().is_empty():
		server_field.set_error(l10n.t("enterServerAddress"))
		ok = false
	else:
		server_field.set_error("")
	if code_field.text.strip_edges().is_empty():
		code_field.set_error(l10n.t("enterLoginCode"))
		ok = false
	else:
		code_field.set_error("")
	var device_name := name_field.text.strip_edges()
	if device_name.is_empty() or device_name.length() > 80:
		name_field.set_error(l10n.t("deviceNameLength"))
		ok = false
	else:
		name_field.set_error("")
	return ok


## Shows or clears the composer's red validation line below the input row.
func set_error(message: String):
	if message.is_empty():
		error_wrap.visible = false
		return
	if is_instance_valid(error_note):
		error_note.queue_free()
	error_note = PairingErrorNote.new(message)
	error_wrap.add_child(error_note)
	error_wrap.visible = true


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	parent.add_child(node)
