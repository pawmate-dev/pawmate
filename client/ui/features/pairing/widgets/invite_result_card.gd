## Port of Flutter `InviteResultCard`.
class_name InviteResultCard
extends HanddrawnCard

var app
var invite_url := ""
var recovery_code := ""
var paired := false
var refresh_button: HanddrawnButton
var _loading := false


## Builds the invitation-ready font with mail/favorite icon, selectable link, copy button, expiry, RecoveryCodeNote and refresh button.
func _init(owner_app, on_refresh: Callable = Callable()):
	super(PawmateColors.INVITE_PAPER)
	app = owner_app
	var l10n: AppLocalizations = app.l10n
	var data: Dictionary = app.state.data
	invite_url = str(data.get("invite", ""))
	recovery_code = str(data.get("recovery", ""))
	paired = not str(data.get("pair_id", "")).is_empty()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	column.add_child(header)
	header.add_child(
		MaterialIcon.create(
			"favorite" if paired else "mail_outline",
			28.0,
			PawmateColors.ROSE if paired else PawmateColors.LAVENDER
		)
	)
	var title := Label.new()
	title.text = l10n.t("homeConnected" if paired else "invitationReady")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	header.add_child(title)
	_gap(column, 8)
	var help := Label.new()
	help.text = l10n.t("connectedMemories" if paired else "shareInvitation")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	help.add_theme_constant_override("line_spacing", 2)
	column.add_child(help)
	if not paired:
		_gap(column, 16)
		var link := Label.new()
		link.text = invite_url
		link.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		link.add_theme_font_override("font", _mono())
		link.add_theme_font_size_override("font_size", 13)
		link.add_theme_color_override("font_color", PawmateColors.INK)
		link.add_theme_constant_override("line_spacing", 2)
		column.add_child(link)
		_gap(column, 14)
		column.add_child(
			HanddrawnButton.new(
				l10n.t("copyInvitation"),
				func():
					DisplayServer.clipboard_set(invite_url)
					app.notify(l10n.t("invitationCopied")),
				false,
				"copy_outlined"
			)
		)
		_gap(column, 10)
		var expires := str(data.get("invite_expires_at", ""))
		if expires.is_empty():
			expires = l10n.t("expiresAt").replace("{date}", "")
		else:
			expires = l10n.format("expiresAt", {"date": expires.substr(0, 10)})
		var expiry_label := Label.new()
		expiry_label.text = expires
		expiry_label.add_theme_font_size_override("font_size", 12)
		expiry_label.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
		column.add_child(expiry_label)
	_gap(column, 16)
	var recovery_note := RecoveryCodeNote.new(
		recovery_code, func(): app.notify(l10n.t("recoveryCodeCopied")), l10n
	)
	column.add_child(recovery_note)
	_gap(column, 18)
	refresh_button = HanddrawnButton.new(
		l10n.t("pairingComplete" if paired else "checkPairingStatus"),
		on_refresh,
		paired,
		"check_circle_outline" if paired else "refresh"
	)
	column.add_child(refresh_button)
	if not paired:
		_gap(column, 10)
		var waiting := Label.new()
		waiting.text = l10n.t("waitingForPartner")
		waiting.add_theme_font_size_override("font_size", 14)
		waiting.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
		column.add_child(waiting)


## Creates the monospace font used for server URLs and technical values.
static func _mono() -> SystemFont:
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["monospace", "DejaVu Sans Mono", "Noto Sans Mono"])
	return mono


## Updates waiting/saving labels and disables form controls while busy.
func set_loading(value: bool):
	_loading = value
	refresh_button.set_enabled(not value)


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	parent.add_child(node)
