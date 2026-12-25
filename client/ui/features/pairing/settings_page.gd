## Port of Flutter `SettingsPage`.
class_name SettingsPage
extends ClayScaffold

const Climate = preload("res://world/climate.gd")

var app
var server_url := ""


class RadioDot:
	extends Control
	var selected := false

	## Builds the three SettingsPage cards: language radio group, server connection status and access/recovery actions.
	func _init(is_selected: bool):
		selected = is_selected
		custom_minimum_size = Vector2(24, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Paints the selection dot and an outline that remains visible on light backgrounds.
	func _draw():
		var center := size / 2.0
		draw_arc(
			center,
			9,
			0,
			TAU,
			32,
			PawmateColors.INK if selected else PawmateColors.SOFT_BROWN,
			2,
			true
		)
		if selected:
			draw_circle(center, 5, PawmateColors.INK)


class RadioListTile:
	extends Button
	var title := ""
	var selected := false
	var dot: RadioDot
	var _label: Label

	## Builds the three SettingsPage cards: language radio group, server connection status and access/recovery actions.
	func _init(title_value: String, is_selected: bool, action: Callable):
		title = title_value
		selected = is_selected
		flat = true
		custom_minimum_size.y = 48
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_ALL
		accessibility_name = title
		for state in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var focus := StyleBoxFlat.new()
		focus.bg_color = Color.TRANSPARENT
		focus.border_color = PawmateColors.INK
		focus.set_border_width_all(2)
		focus.set_corner_radius_all(8)
		add_theme_stylebox_override("focus", focus)
		if action.is_valid():
			pressed.connect(action)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 12
		dot = RadioDot.new(is_selected)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		_label = Label.new()
		_label.text = title
		_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_label.add_theme_font_size_override("font_size", 16)
		_label.add_theme_color_override("font_color", PawmateColors.INK)
		row.add_child(_label)


## Builds the three SettingsPage cards: language radio group, server connection status and access/recovery actions.
func _init(owner_app, server_url_value := ""):
	app = owner_app
	server_url = server_url_value
	var l10n: AppLocalizations = app.l10n
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Language card.
	var language_card := ClayCard.new(PawmateColors.CARD)
	column.add_child(language_card)
	var language_body := VBoxContainer.new()
	language_body.add_theme_constant_override("separation", 0)
	language_card.add_child(language_body)
	language_body.add_child(_card_title(l10n.t("chooseLanguage")))
	_gap(language_body, PawmateSpace.MEDIUM)
	language_body.add_child(_language_tile("en", l10n.t("english")))
	language_body.add_child(_language_tile("zh", l10n.t("chinese")))
	_gap(column, PawmateSpace.LARGE)
	if OS.is_debug_build() and is_instance_valid(app.room) and app.room.layout:
		for child in app.room.layout.get_children():
			if child is Climate:
				_add_preview(column, child)
				break
	var accessibility := ClayCard.new(PawmateColors.CARD)
	column.add_child(accessibility)
	var options := VBoxContainer.new()
	accessibility.add_child(options)
	options.add_child(_card_title(l10n.t("accessibility")))
	_gap(options, PawmateSpace.SMALL)
	var motion := ClayButton.new("", Callable(), false)
	var label_motion := func():
		motion.set_label(("✓ " if app.reduced_motion else "") + l10n.t("reduceMotion"))
	motion.pressed.connect(
		func():
			app.toggle_motion()
			label_motion.call()
	)
	label_motion.call()
	options.add_child(motion)
	_gap(column, PawmateSpace.LARGE)
	# Server connection card.
	var server_card := ClayCard.new(PawmateColors.CARD)
	column.add_child(server_card)
	server_card.visible = not app.demo
	var server_body := VBoxContainer.new()
	server_body.add_theme_constant_override("separation", 0)
	server_card.add_child(server_body)
	server_body.add_child(_card_title(l10n.t("serverConnection")))
	_gap(server_body, PawmateSpace.SMALL)
	var url_label := Label.new()
	url_label.text = server_url
	url_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	url_label.add_theme_font_override("font", _mono())
	url_label.add_theme_font_size_override("font_size", 14)
	url_label.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	server_body.add_child(url_label)
	_gap(server_body, PawmateSpace.SMALL)
	var status_label := Label.new()
	status_label.text = _connection_label()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", PawmateColors.INK)
	server_body.add_child(status_label)
	var retry := PawmateTextButton.new(
		l10n.t("revalidateConnection"), func(): app.state.sync(), "", PawmateColors.INK, true
	)

	server_body.add_child(retry)
	_gap(column, PawmateSpace.LARGE)
	# Access and recovery card.
	var access_card := ClayCard.new(PawmateColors.CARD)
	column.add_child(access_card)
	var access_body := VBoxContainer.new()
	access_body.add_theme_constant_override("separation", 0)
	access_card.add_child(access_body)
	access_body.add_child(_card_title(l10n.t("accessAndRecovery")))
	_gap(access_body, PawmateSpace.SMALL)
	var recovery_help := Label.new()
	recovery_help.text = l10n.t("recoverySettingsHelp")
	recovery_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recovery_help.add_theme_font_size_override("font_size", 14)
	recovery_help.add_theme_color_override("font_color", PawmateColors.INK)
	recovery_help.add_theme_constant_override("line_spacing", 2)
	access_body.add_child(recovery_help)
	access_body.add_child(
		PawmateTextButton.new(
			l10n.t("restoreAccess"),
			func(): app.open_recovery_from_modal(),
			"",
			PawmateColors.INK,
			true
		)
	)
	access_body.add_child(ClayButton.new(l10n.t("openMailbox"), app.login))
	var body := ClayScaffold.scroll_body(column, [24, 24, 24, 24])
	super(l10n.t("settings"), body, [], app.close_modal)


## Builds a Material RadioListTile-equivalent row for choosing English or Chinese.
func _language_tile(code: String, title: String) -> Control:
	var selected: bool = app.l10n.language_code == code
	return RadioListTile.new(title, selected, func(): app.set_language(code))


## Resolves the localized current connection status for the settings card.
func _connection_label() -> String:
	var l10n: AppLocalizations = app.l10n
	if app.state.api.revoked:
		return l10n.t("connectionUnauthorized")
	if app.state.online:
		return l10n.t("connectionOnline")
	return l10n.t("connectionOffline")


## Creates the 22px SettingsPage card title label.
static func _card_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", PawmateColors.INK)
	return label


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


## Keep overrides on the mounted world so reopening settings preserves
## selections. Restoring either source leaves the other choice intact.
func _add_preview(column: VBoxContainer, climate):
	var card := ClayCard.new(PawmateColors.CARD)
	column.add_child(card)
	var body := VBoxContainer.new()
	card.add_child(body)
	body.add_child(_card_title(app.l10n.t("previewWorld")))
	var light = app.room.daylight
	var clock := _picker(body, "previewTime")
	for hour in 24:
		clock.add_item("%02d:00" % hour)
	clock.select(light.preview_hour + 1)
	clock.item_selected.connect(
		func(index):
			light.preview_hour = index - 1
			light.sync()
	)
	var weather := _picker(body, "previewWeather")
	var modes := ["", "clear", "rain", "storm", "snow", "sunshower"]
	for key in ["previewClear", "previewRain", "previewStorm", "previewSnow", "previewSunshower"]:
		weather.add_item(app.l10n.t(key))
	weather.select(modes.find(climate.preview_weather))
	weather.item_selected.connect(
		func(index):
			climate.preview_weather = modes[index]
			climate.refresh(light.civil())
	)
	_gap(column, PawmateSpace.LARGE)


## Native keyboard and touch selection with the same focus ring as fields.
func _picker(body: VBoxContainer, key: String) -> OptionButton:
	var title := Label.new()
	title.text = app.l10n.t(key)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	body.add_child(title)
	var picker := OptionButton.new()
	picker.name = key
	picker.accessibility_name = title.text
	picker.tooltip_text = title.text
	picker.custom_minimum_size.y = 48
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var well := PawmateColors.surface(PawmateColors.WELL, 12, 2, true)
		well.content_margin_left = 12
		well.content_margin_right = 12
		picker.add_theme_stylebox_override(state, well)
		picker.add_theme_color_override(
			"font_" + state + "_color" if state != "normal" else "font_color", PawmateColors.INK
		)
	picker.add_theme_stylebox_override("focus", PawmateColors.focus_ring(12))
	picker.add_item(app.l10n.t("previewAuto"))
	body.add_child(picker)
	return picker
