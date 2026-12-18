## Port of Flutter `PairingRecoveryCard`.
class_name PairingRecoveryCard
extends HanddrawnCard

var app
var server_field: HanddrawnTextField
var code_field: HanddrawnTextField
var recover_button: HanddrawnButton


## Builds the mint recovery card with server URL/recovery fields and outlined restore button.
func _init(owner_app, on_recover: Callable = Callable()):
	super(PawmateColors.MINT_PAPER)
	app = owner_app
	var l10n: AppLocalizations = app.l10n
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	var title := Label.new()
	title.text = l10n.t("restoreExistingHome")
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(title)
	_add_gap(column, 8)
	var help := Label.new()
	help.text = l10n.t("recoveryHelp")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	help.add_theme_constant_override("line_spacing", 2)
	column.add_child(help)
	_add_gap(column, 14)
	server_field = HanddrawnTextField.new(
		l10n.t("serverUrlExisting"), l10n.t("serverUrlHint"), "link"
	)
	column.add_child(server_field)
	_add_gap(column, 12)
	code_field = HanddrawnTextField.new(l10n.t("recoveryCode"), "", "key_outlined")
	column.add_child(code_field)
	_add_gap(column, 14)
	recover_button = HanddrawnButton.new(
		l10n.t("restoreAccess"), on_recover, false, "settings_backup_restore"
	)
	column.add_child(recover_button)


## Updates waiting/saving labels and disables form controls while busy.
func set_loading(value: bool):
	var l10n: AppLocalizations = app.l10n
	recover_button.set_label(l10n.t("restoringAccess" if value else "restoreAccess"))
	recover_button.set_enabled(not value)


## Validates fields and writes Flutter-equivalent field errors before submission.
func validate() -> bool:
	var l10n: AppLocalizations = app.l10n
	var ok := true
	if server_field.text.strip_edges().is_empty():
		server_field.set_error(l10n.t("enterServerUrl"))
		ok = false
	else:
		server_field.set_error("")
	if code_field.text.strip_edges().is_empty():
		code_field.set_error(l10n.t("invalidRecoveryCode"))
		ok = false
	else:
		code_field.set_error("")
	return ok


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _add_gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	parent.add_child(node)
