## Port of Flutter `InviteLinkEntryPage`.
class_name InviteLinkEntryPage
extends HanddrawnScaffold

const API = preload("res://core/api.gd")
var app
var link_field: HanddrawnTextField
var error_wrap: MarginContainer
var error_note: PairingErrorNote


## Composes the accept-invitation card with crayon icon, help copy, URL field, paste and review buttons.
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
	icon_center.add_child(AccessDoodleIcon.new("acceptInvitation", 80.0))
	inner.add_child(icon_center)
	_gap(inner, PawmateSpace.LARGE)
	var title := Label.new()
	title.text = l10n.t("anInvitationForTwo")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	inner.add_child(title)
	_gap(inner, PawmateSpace.MEDIUM)
	var help := Label.new()
	help.text = l10n.t("invitationPasteHelp")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", PawmateColors.INK)
	help.add_theme_constant_override("line_spacing", 2)
	inner.add_child(help)
	_gap(inner, PawmateSpace.PAGE)
	link_field = HanddrawnTextField.new(l10n.t("invitationLink"), l10n.t("invitationLinkHint"))
	inner.add_child(link_field)
	_gap(inner, PawmateSpace.MEDIUM)
	inner.add_child(HanddrawnButton.new(l10n.t("pasteLink"), _paste, false, "content_paste"))
	_gap(inner, PawmateSpace.LARGE)
	inner.add_child(HanddrawnButton.new(l10n.t("reviewInvitation"), _review))
	error_wrap = MarginContainer.new()
	error_wrap.visible = false
	error_wrap.add_theme_constant_override("margin_top", int(PawmateSpace.LARGE))
	column.add_child(error_wrap)
	var body := HanddrawnScaffold.scroll_body(column, [24, 24, 24, 24])
	super(l10n.t("acceptInvitation"), body, [], app.back)


## Reads the clipboard and fills the invite link field or shows the clipboard error note.
func _paste():
	var text := DisplayServer.clipboard_get().strip_edges()
	if text.is_empty():
		_set_error(app.l10n.t("pasteInvitationLinkFirst"))
		return
	link_field.text = text
	link_field.set_error("")
	_set_error_visible(false)


## Shows or hides the invite-link error note.
func _set_error_visible(visible_value: bool):
	error_wrap.visible = visible_value


## Replaces the page's error note with a fresh PairingErrorNote.
func _set_error(message: String):
	if is_instance_valid(error_note):
		error_note.queue_free()
	error_note = PairingErrorNote.new(message)
	error_wrap.add_child(error_note)
	error_wrap.visible = true


## Parses the pasted invite link and pushes the InviteeAcceptPage review.
func _review():
	var parsed: Dictionary = API.invitation(link_field.text)
	if parsed.is_empty():
		link_field.set_error(app.l10n.t("invalidInvitationLink"))
		return
	link_field.set_error("")
	app.open_invitee_accept(parsed)


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	parent.add_child(node)
