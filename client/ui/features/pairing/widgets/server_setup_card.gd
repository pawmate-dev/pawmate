## Port of Flutter `ServerSetupCard`.
class_name ServerSetupCard
extends HanddrawnCard

var app
var profile_editor: MemberProfileEditor
var server_field: HanddrawnTextField
var create_button: HanddrawnButton
var _loading := false


## Builds the profile editor, 22px title, soft-brown help, server URL field with link prefix and primary create button.
func _init(owner_app, editor: MemberProfileEditor = null, on_create: Callable = Callable()):
	super(PawmateColors.CARD)
	app = owner_app
	profile_editor = editor
	var l10n: AppLocalizations = app.l10n
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	if editor:
		column.add_child(editor)
	else:
		var center := CenterContainer.new()
		center.add_child(AccessDoodleIcon.new("createInvitation", 80.0))
		column.add_child(center)
	_add_gap(column, 12)
	var title := Label.new()
	title.text = l10n.t("chooseHomeAddress")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(title)
	_add_gap(column, 8)
	var help := Label.new()
	help.text = l10n.t("trustedServerHelp")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	help.add_theme_constant_override("line_spacing", 2)
	column.add_child(help)
	_add_gap(column, 18)
	server_field = HanddrawnTextField.new(
		l10n.t("serverUrlDomain"), l10n.t("serverUrlHint"), "link"
	)
	if not app.state.data.is_empty():
		server_field.text = str(app.state.data.get("server", ""))
	column.add_child(server_field)
	_add_gap(column, 18)
	create_button = HanddrawnButton.new(
		l10n.t("createInvitationAction"), on_create, true, "favorite_border"
	)
	column.add_child(create_button)


## Updates waiting/saving labels and disables form controls while busy.
func set_loading(value: bool):
	_loading = value
	var l10n: AppLocalizations = app.l10n
	create_button.set_label(l10n.t("makingRoom" if value else "createInvitationAction"))
	create_button.set_enabled(not value)
	if profile_editor:
		profile_editor.set_enabled(not value)


## Checks that the server URL field is non-empty before requesting an invite.
func validate_server() -> String:
	var l10n: AppLocalizations = app.l10n
	var value := server_field.text.strip_edges()
	if value.is_empty():
		server_field.set_error(l10n.t("enterServerUrl"))
		return l10n.t("enterServerUrl")
	server_field.set_error("")
	return ""


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _add_gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	parent.add_child(node)
