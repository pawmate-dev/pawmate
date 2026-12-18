## Port of Flutter `MemberProfileEditor` (avatar picker + nickname field).
class_name MemberProfileEditor
extends VBoxContainer

var app
var enabled := true
var avatar := ""
var avatar_button: CrayonAvatarButton
var avatar_caption: Label
var avatar_error: Label
var nickname_field: HanddrawnTextField
var _picking := false


## Builds the 112px CrayonAvatarButton, upload/change caption, error label, 24px gap and nickname HanddrawnTextField.
func _init(owner_app, is_enabled := true):
	app = owner_app
	enabled = is_enabled
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	avatar_button = CrayonAvatarButton.new("", "", _pick)
	add_child(avatar_button)
	_add_gap(PawmateSpace.SMALL)
	avatar_caption = Label.new()
	avatar_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar_caption.add_theme_font_size_override("font_size", 14)
	avatar_caption.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	add_child(avatar_caption)
	avatar_error = Label.new()
	avatar_error.visible = false
	avatar_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	avatar_error.add_theme_font_size_override("font_size", 14)
	avatar_error.add_theme_color_override("font_color", PawmateColors.ERROR)
	var err_wrap := MarginContainer.new()
	err_wrap.add_theme_constant_override("margin_top", int(PawmateSpace.SMALL))
	err_wrap.add_child(avatar_error)
	add_child(err_wrap)
	_add_gap(PawmateSpace.PAGE)
	nickname_field = HanddrawnTextField.new(
		app.l10n.t("nickname"), app.l10n.t("nicknameHint"), "", enabled
	)
	add_child(nickname_field)
	_refresh_labels()


## Picks and crops an avatar through app.pick_image and displays avatar errors inline.
func _pick():
	if _picking or not enabled:
		return
	_picking = true
	avatar_error.visible = false
	app.pick_image(
		func(encoded: String):
			_picking = false
			if encoded.is_empty():
				avatar_error.text = app.l10n.t("avatarUploadError")
				avatar_error.visible = true
				return
			avatar = encoded
			avatar_button.set_avatar(avatar)
			_refresh_labels()
	)


## Updates upload/change avatar captions, accessibility labels and enabled state.
func _refresh_labels():
	var l10n: AppLocalizations = app.l10n
	var caption_key := "changeAvatar" if not avatar.is_empty() else "uploadAvatar"
	avatar_caption.text = l10n.t(caption_key)
	avatar_button.set_label(l10n.t(caption_key))
	avatar_button.set_enabled(enabled and not _picking)
	nickname_field.set_enabled(enabled)
	avatar_button.accessibility_name = l10n.t(caption_key)


## Re-applies localized field accessibility names after a locale change.
func apply_localization():
	_refresh_labels()
	nickname_field.edit.accessibility_name = app.l10n.t("nickname")
	_set_field_label(nickname_field, app.l10n.t("nickname"))


## Updates the accessible name of a ported text field.
func _set_field_label(field: HanddrawnTextField, value: String):
	# HanddrawnTextField has no runtime label setter; pages rebuild when
	# language changes, so this is intentionally only called at construction.
	field.edit.accessibility_name = value


## Returns the member profile payload once an avatar has been chosen.
func profile():
	if avatar.is_empty():
		return null
	return {"nickname": nickname_field.text.strip_edges(), "avatar_base64": avatar}


## Validates fields and writes Flutter-equivalent field errors before submission.
func validate() -> bool:
	var l10n: AppLocalizations = app.l10n
	var ok := true
	if avatar.is_empty():
		avatar_error.text = l10n.t("avatarRequired")
		avatar_error.visible = true
		ok = false
	else:
		avatar_error.visible = false
	var name := nickname_field.text.strip_edges()
	var control_regex := RegEx.new()
	control_regex.compile("[\\x00-\\x1F\\x7F-\\x9F]")
	var name_ok := (
		not name.is_empty() and name.length() <= 32 and control_regex.search(name) == null
	)
	nickname_field.set_error("" if name_ok else l10n.t("nicknameInvalid"))
	if not name_ok:
		ok = false
	return ok


## Enables or disables interaction and updates visible disabled colors.
func set_enabled(value: bool):
	enabled = value
	_refresh_labels()


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
func _add_gap(height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	add_child(node)
