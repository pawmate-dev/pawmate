## Port of Flutter `PairingRecoveryPage`.
class_name PairingRecoveryPage
extends HanddrawnScaffold

var app
var recovery_card: PairingRecoveryCard
var error_wrap: MarginContainer
var error_note: PairingErrorNote


## Builds the yellow reconnect card, device-code sign-in link, recovery card and error slot.
func _init(owner_app, initial_server := ""):
	app = owner_app
	var l10n: AppLocalizations = app.l10n
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var intro := HanddrawnCard.new(PawmateColors.SUN_PAPER)
	column.add_child(intro)
	var intro_column := VBoxContainer.new()
	intro_column.add_theme_constant_override("separation", 0)
	intro.add_child(intro_column)
	var icon_center := CenterContainer.new()
	icon_center.add_child(AccessDoodleIcon.new("restoreHome", 80.0, PawmateColors.LAVENDER))
	intro_column.add_child(icon_center)
	_gap(intro_column, 10)
	var title := Label.new()
	title.text = l10n.t("reconnectTitle")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	intro_column.add_child(title)
	_gap(intro_column, 6)
	var help := Label.new()
	help.text = l10n.t("reconnectHelp")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	help.add_theme_constant_override("line_spacing", 2)
	intro_column.add_child(help)
	_gap(column, 18)
	var device_row := CenterContainer.new()
	var device_button := PawmateTextButton.new(
		l10n.t("deviceCodeSignIn"), func(): app.open_device_login(), "devices"
	)
	device_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	device_row.add_child(device_button)
	column.add_child(device_row)
	_gap(column, 18)
	recovery_card = PairingRecoveryCard.new(app, func(): app.submit_recovery(self))
	recovery_card.server_field.text = initial_server
	column.add_child(recovery_card)
	error_wrap = MarginContainer.new()
	error_wrap.visible = false
	error_wrap.add_theme_constant_override("margin_top", 18)
	column.add_child(error_wrap)
	var body := HanddrawnScaffold.scroll_body(column, [20, 16, 20, 32])
	super(l10n.t("restoreHome"), body, [], app.back)


## Updates waiting/saving labels and disables form controls while busy.
func set_loading(value: bool):
	recovery_card.set_loading(value)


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
