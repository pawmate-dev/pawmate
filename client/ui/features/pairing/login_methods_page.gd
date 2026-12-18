## Port of Flutter `LoginMethodsPage`.
class_name LoginMethodsPage
extends HanddrawnScaffold

var app
var page: VBoxContainer


## Composes the Flutter LoginMethodsPage: headline, intro, 2x2 HanddrawnActionCard grid and already-paired footer inside a 680px scroll column.
func _init(owner_app):
	app = owner_app
	var l10n: AppLocalizations = app.l10n
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var headline := Label.new()
	headline.text = l10n.t("homeHeadline")
	headline.add_theme_font_override("font", PawmateTheme.font(700))
	headline.add_theme_font_size_override("font_size", 28)
	headline.add_theme_color_override("font_color", PawmateColors.INK)
	page.add_child(headline)
	_gap(page, PawmateSpace.MEDIUM)
	var intro := Label.new()
	intro.text = l10n.t("homeIntro")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 14)
	intro.add_theme_color_override("font_color", PawmateColors.INK)
	intro.add_theme_constant_override("line_spacing", 2)
	page.add_child(intro)
	if OS.is_debug_build():
		_gap(page, PawmateSpace.LARGE)
		page.add_child(offline_button(app))
	_gap(page, PawmateSpace.PAGE)
	page.add_child(
		_row(
			[
				_action(
					l10n.t("createInvitation"),
					l10n.t("createInvitationDescription"),
					AccessDoodleIcon.new("createInvitation", 80.0, PawmateColors.ROSE),
					PawmateColors.ROSE_PAPER,
					func(): app.open_inviter_setup()
				),
				_action(
					l10n.t("acceptInvitation"),
					l10n.t("acceptInvitationDescription"),
					AccessDoodleIcon.new("acceptInvitation", 80.0, PawmateColors.ROSE),
					PawmateColors.ROSE_PAPER,
					func(): app.open_invite_link()
				),
			]
		)
	)
	_gap(page, PawmateSpace.LARGE)
	page.add_child(
		_row(
			[
				_action(
					l10n.t("restoreData"),
					l10n.t("restoreDataDescription"),
					AccessDoodleIcon.new("restoreHome", 80.0, PawmateColors.LAVENDER),
					PawmateColors.LAVENDER_PAPER,
					func(): app.open_recovery()
				),
				_action(
					l10n.t("addDevice"),
					l10n.t("addDeviceDescription"),
					AccessDoodleIcon.new("addDevice", 80.0, PawmateColors.LAVENDER),
					PawmateColors.LAVENDER_PAPER,
					func(): app.open_device_login()
				),
			]
		)
	)
	_gap(page, PawmateSpace.PAGE)
	var already := Label.new()
	already.text = l10n.t("alreadyPaired")
	already.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	already.add_theme_font_size_override("font_size", 14)
	already.add_theme_color_override("font_color", PawmateColors.INK)
	already.add_theme_constant_override("line_spacing", 3)
	page.add_child(already)
	var centered := CenterContainer.new()
	centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centered.add_child(page)
	var body := HanddrawnScaffold.scroll_body(centered, [24, 24, 24, 24])
	var language_button := CrayonIconButton.new(
		l10n.t("changeLanguage"), MaterialIcon.create("language", 24.0), app.show_language_dialog
	)
	super("", body, [language_button], Callable())
	call_deferred("_constrain_page")


## Constrains the onboarding column to Flutter's 680px max content width.
func _constrain_page():
	if not is_inside_tree():
		return
	page.custom_minimum_size.x = minf(PawmateSpace.CONTENT_WIDTH, get_viewport_rect().size.x - 48.0)


## Creates one Flutter-style whole-card action with its crayon illustration.
static func _action(
	label: String, description: String, illustration: Control, color: Color, action: Callable
) -> HanddrawnActionCard:
	return HanddrawnActionCard.new(label, description, illustration, color, action)


## Builds a stretch-height two-column action-card row with 16px spacing.
static func _row(cards: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(PawmateSpace.LARGE))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for card in cards:
		row.add_child(card)
	return row


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	parent.add_child(node)


## Debug builds can enter the temporary island from either unpaired start page.
static func offline_button(owner_app) -> HanddrawnButton:
	var label: String = owner_app.l10n.t("enterOfflineWorld")
	var button := HanddrawnButton.new(label, owner_app.preview, false)
	button.name = "OfflineWorld"
	button.tooltip_text = label
	return button
