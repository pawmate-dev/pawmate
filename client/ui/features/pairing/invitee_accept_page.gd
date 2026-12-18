## Port of Flutter `InviteeAcceptPage`.
class_name InviteeAcceptPage
extends HanddrawnScaffold

var app
var link: Dictionary
var editor: MemberProfileEditor
var accept_button: HanddrawnButton
var error_wrap: MarginContainer
var error_note: PairingErrorNote


## Composes the lavender invite card: profile editor, invited title/help, private server URL and accept button.
func _init(owner_app, invite_link: Dictionary):
	app = owner_app
	link = invite_link
	var l10n: AppLocalizations = app.l10n
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card := HanddrawnCard.new(PawmateColors.INVITE_PAPER)
	column.add_child(card)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 0)
	card.add_child(inner)
	editor = MemberProfileEditor.new(app)
	inner.add_child(editor)
	_gap(inner, 12)
	var title := Label.new()
	title.text = l10n.t("invited")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	inner.add_child(title)
	_gap(inner, 8)
	var help := Label.new()
	help.text = l10n.t("acceptOneTimeHelp")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	help.add_theme_constant_override("line_spacing", 2)
	inner.add_child(help)
	_gap(inner, 16)
	var server_caption := Label.new()
	server_caption.text = l10n.t("privateServer")
	server_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	server_caption.add_theme_font_size_override("font_size", 12)
	server_caption.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	inner.add_child(server_caption)
	_gap(inner, 4)
	var server_label := RichTextLabel.new()
	server_label.bbcode_enabled = false
	server_label.text = str(link.get("server", ""))
	server_label.fit_content = true
	server_label.scroll_active = false
	server_label.selection_enabled = true
	server_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	server_label.add_theme_font_override("normal_font", _mono())
	server_label.add_theme_font_size_override("normal_font_size", 14)
	server_label.add_theme_color_override("default_color", PawmateColors.INK)
	inner.add_child(server_label)
	_gap(inner, 20)
	accept_button = HanddrawnButton.new(
		l10n.t("acceptInvitation"), func(): app.submit_accept(self), true, "favorite_border"
	)
	inner.add_child(accept_button)
	error_wrap = MarginContainer.new()
	error_wrap.visible = false
	error_wrap.add_theme_constant_override("margin_top", 18)
	column.add_child(error_wrap)
	var body := HanddrawnScaffold.scroll_body(column, [20, 16, 20, 32])
	super(l10n.t("joinHome"), body, [], app.back)


## Updates waiting/saving labels and disables form controls while busy.
func set_loading(value: bool):
	accept_button.set_label(app.l10n.t("joining" if value else "acceptInvitation"))
	accept_button.set_enabled(not value)
	editor.set_enabled(not value)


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


## Creates the monospace font used for server URLs and technical values.
static func _mono() -> SystemFont:
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["monospace", "DejaVu Sans Mono", "Noto Sans Mono"])
	return mono


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	parent.add_child(node)
