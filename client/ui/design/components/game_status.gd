## Shared native game header and round receipt. Display only data from the
## active round, including elapsed time from the host at completion.
extends ClayCard
var reading_font: Font


## Compact during play. Invitation, failure and result use the same reading
## order with a larger miniature and an accessible text description.
func _init(play, locale: AppLocalizations, face: Font = null):
	reading_font = face
	var playing: bool = play.phase == "playing"
	super(PawmateColors.CARD, 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var icon := ClayIcon.new(play.game, true, 36 if playing else 60)
	row.add_child(icon)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var level := locale.t(
		["difficultyEasy", "difficultyHard", "difficultyExtreme"][play.difficulty]
	)
	_line(details, locale.t(play.mode) + " · " + level, playing)
	if play.phase == "done":
		_line(details, locale.t(play.result), true)
		_line(
			details,
			(
				"%02d:%02d.%02d"
				% [play.elapsed / 60000, (play.elapsed / 1000) % 60, (play.elapsed / 10) % 100]
			),
			false
		)
	elif not playing:
		_line(details, locale.t(play.phase), true)
	if play.mode != "solo":
		var data: Dictionary = play.session.data
		var me: Dictionary = data.get("profile", {})
		var other: Dictionary = data.get("partner_profile", {})
		row.add_child(
			CoupleHeaderAvatars.new(
				str(me.get("avatar_base64", "")),
				str(other.get("avatar_base64", "")),
				str(me.get("nickname", "")),
				str(other.get("nickname", "")),
				locale.t("yourProfile"),
				locale.t("partnerProfile"),
				32
			)
		)


## Long translated statuses can grow vertically inside the scroll body.
func _line(column: Control, value: String, strong: bool):
	var label := Label.new()
	label.text = value
	label.add_theme_font_override(
		"font", reading_font if reading_font else PawmateTheme.font(700 if strong else 400)
	)
	label.add_theme_font_size_override("font_size", 17 if strong else 14)
	label.add_theme_color_override(
		"font_color", PawmateColors.INK if strong else PawmateColors.SOFT_BROWN
	)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
