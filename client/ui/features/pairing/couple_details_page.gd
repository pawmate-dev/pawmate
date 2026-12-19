## Port of Flutter `CoupleDetailsPage`.
class_name CoupleDetailsPage
extends ClayScaffold

var app


## Builds the lavender identity card, recovery note, DevicesCard and settings entry mirroring Flutter CoupleDetailsPage.
func _init(owner_app):
	app = owner_app
	var l10n: AppLocalizations = app.l10n
	var data: Dictionary = app.state.data
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Identity card.
	var card := ClayCard.new(PawmateColors.LAVENDER_PAPER)
	column.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	card.add_child(body)
	var profile_center := CenterContainer.new()
	var profile: Dictionary = data.get("profile", {})
	var partner: Dictionary = data.get("partner_profile", {})
	profile_center.add_child(
		CoupleHeaderAvatars.new(
			str(profile.get("avatar_base64", "")),
			str(partner.get("avatar_base64", "")),
			str(profile.get("nickname", "")),
			str(partner.get("nickname", "")),
			l10n.t("yourProfile"),
			l10n.t("partnerProfile"),
			80.0
		)
	)
	body.add_child(profile_center)
	_gap(body, 16)
	var title := Label.new()
	title.text = l10n.t("coupleDetails")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	body.add_child(title)
	_gap(body, 8)
	var role := Label.new()
	role.visible = not app.demo
	role.text = l10n.format("connectedAsRole", {"role": str(data.get("role", ""))})
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	role.add_theme_font_size_override("font_size", 14)
	role.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	role.add_theme_constant_override("line_spacing", 2)
	body.add_child(role)
	_gap(body, 16)
	var caption := Label.new()
	caption.visible = not app.demo
	caption.text = l10n.t("privateServer")
	caption.add_theme_font_size_override("font_size", 12)
	caption.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	body.add_child(caption)
	_gap(body, 4)
	var url_label := Label.new()
	url_label.visible = not app.demo
	url_label.text = app.state.api.server
	url_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	url_label.add_theme_font_override("font", _mono())
	url_label.add_theme_font_size_override("font_size", 14)
	url_label.add_theme_color_override("font_color", PawmateColors.INK)
	body.add_child(url_label)
	var pair_id := str(data.get("pair_id", ""))
	if not pair_id.is_empty():
		_gap(body, 12)
		var home_id := Label.new()
		home_id.text = l10n.format("homeId", {"id": pair_id})
		home_id.add_theme_font_size_override("font_size", 12)
		home_id.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
		body.add_child(home_id)
	if app.demo:
		_gap(column, 18)
		var demo_label := Label.new()
		demo_label.text = l10n.t("demo")
		demo_label.add_theme_font_size_override("font_size", 14)
		demo_label.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
		column.add_child(demo_label)
	else:
		if app.show_recovery_note and not str(data.get("recovery", "")).is_empty():
			_gap(column, 18)
			column.add_child(
				RecoveryCodeNote.new(
					str(data.get("recovery", "")),
					func(): app.notify(l10n.t("recoveryCodeCopied")),
					l10n
				)
			)
		_gap(column, 18)
		column.add_child(DevicesCard.new(app))
		_gap(column, 18)
		var settings_card := ClayCard.new(PawmateColors.CARD)
		column.add_child(settings_card)
		var settings_row := CenterContainer.new()
		settings_card.add_child(settings_row)
		var settings_button := PawmateTextButton.new(
			l10n.t("settings"), func(): app.open_settings_modal(), "settings_outlined"
		)
		settings_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		settings_row.add_child(settings_button)
	var body_scroll := ClayScaffold.scroll_body(column, [20, 16, 20, 32])
	super(l10n.t("coupleDetails"), body_scroll, [], app.close_modal)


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
