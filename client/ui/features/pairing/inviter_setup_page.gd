## Port of Flutter `InviterSetupPage` + `ServerSetupCard` + `InviteResultCard`.
class_name InviterSetupPage
extends HanddrawnScaffold

var app
var server_card: ServerSetupCard
var editor: MemberProfileEditor
var result_card: InviteResultCard
var error_wrap: MarginContainer
var error_note: PairingErrorNote
var _loading := false


## Shows ServerSetupCard with MemberProfileEditor or InviteResultCard when an unpaired invitation already exists.
func _init(owner_app):
	app = owner_app
	var l10n: AppLocalizations = app.l10n
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gap(column, 6)
	var data: Dictionary = app.state.data
	var has_invite := (
		not str(data.get("invite", "")).is_empty() and str(data.get("pair_id", "")).is_empty()
	)
	error_wrap = MarginContainer.new()
	error_wrap.visible = false
	error_wrap.add_theme_constant_override("margin_top", 18)
	column.add_child(error_wrap)
	if has_invite:
		if OS.is_debug_build():
			column.add_child(LoginMethodsPage.offline_button(app))
			_gap(column, PawmateSpace.LARGE)
		result_card = InviteResultCard.new(app, func(): app.refresh_pairing(self))
		column.add_child(result_card)
	else:
		editor = MemberProfileEditor.new(app)
		server_card = ServerSetupCard.new(app, editor, func(): app.submit_invite(self))
		column.add_child(server_card)
		error_wrap.add_theme_constant_override("margin_top", 18)
		column.move_child(error_wrap, 2)
	var body := HanddrawnScaffold.scroll_body(column, [20, 12, 20, 32])
	super(l10n.t("invitePartner"), body, [], app.back)
	editor = editor if has_invite == false else null


## Updates waiting/saving labels and disables form controls while busy.
func set_loading(value: bool):
	_loading = value
	if server_card:
		server_card.set_loading(value)
	if result_card:
		result_card.set_loading(value)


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
