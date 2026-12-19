## Port of Flutter `ChatAttachmentView`: on-demand preview + explicit save.
class_name ChatAttachmentView
extends VBoxContainer

const API = preload("res://core/api.gd")

var app
var session
var attachment: Dictionary
var local_bytes: Variant = null
var image_bytes: PackedByteArray
var image_loaded := false
var image_failed := false
var saving := false
var content_column: VBoxContainer
var metadata_row: HBoxContainer
var image_slot: HBoxContainer
var save_button: ClayIconButton
var save_icon: ClayIcon


## Builds the attachment content column: optional image thumbnail, wax kind icon, size label and save button.
func _init(owner_app, owner_session, item: Dictionary, bytes_override: Variant = null):
	app = owner_app
	session = owner_session
	attachment = item
	local_bytes = bytes_override
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	var bottom_gap := Control.new()
	bottom_gap.custom_minimum_size.y = PawmateSpace.TINY
	add_child(bottom_gap)
	content_column = VBoxContainer.new()
	content_column.add_theme_constant_override("separation", 0)
	add_child(content_column)
	if str(attachment.get("kind", "file")) == "image":
		image_slot = HBoxContainer.new()
		content_column.add_child(image_slot)
		_show_loading()
	metadata_row = HBoxContainer.new()
	metadata_row.add_theme_constant_override("separation", 0)
	content_column.add_child(metadata_row)
	var kind_icon := ClayIcon.new(
		"photo" if str(attachment.get("kind", "file")) == "image" else "file", true, 28
	)
	metadata_row.add_child(kind_icon)
	var gap := Control.new()
	gap.custom_minimum_size.x = PawmateSpace.SMALL
	metadata_row.add_child(gap)
	var size_label := Label.new()
	var size_bytes := int(attachment.get("size", 0))
	size_label.text = "%d KiB" % ceili(size_bytes / 1024.0)
	size_label.add_theme_font_override("font", PawmateTheme.font(500))
	size_label.add_theme_font_size_override("font_size", 11)
	size_label.add_theme_color_override("font_color", PawmateColors.INK)
	size_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	metadata_row.add_child(size_label)
	save_icon = ClayIcon.new("save", true, 28)
	save_button = ClayIconButton.new(app.l10n.t("saveAttachment"), save_icon, func(): save())
	metadata_row.add_child(save_button)
	if str(attachment.get("kind", "file")) == "image":
		_load_image.call_deferred()


## Removes and frees every child of the container before a rebuild.
func _clear(node: Node):
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _show_loading():
	_clear(image_slot)
	var button := Button.new()
	button.flat = true
	button.disabled = true
	button.custom_minimum_size = Vector2(44, 44)
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(ClayIcon.new("photo", true, 28))
	var label := Label.new()
	label.text = app.l10n.t("loading")
	label.add_theme_font_override("font", PawmateTheme.font(500))
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	image_slot.add_child(button)


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _show_unavailable():
	_clear(image_slot)
	var label := Label.new()
	label.text = app.l10n.t("attachmentUnavailable")
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	image_slot.add_child(label)


## Returns local pending bytes, encrypted cached bytes, or downloads and verifies SHA-256/size before caching.
func _fetch_bytes():
	if local_bytes is PackedByteArray:
		return local_bytes
	var digest := str(attachment.get("sha256", ""))
	if digest.length() != 64 or not digest.is_valid_hex_number(false):
		return null
	var path := "user://" + digest + ".paw"
	var cached = session.vault.read(path)
	if cached is PackedByteArray:
		return cached
	var message_id := int(attachment.get("message_id", attachment.get("id", 0)))
	var bytes = await session.api.request(
		"chat/attachments/" + str(message_id), null, -1, "application/json", true
	)
	if (
		not bytes is PackedByteArray
		or bytes.size() != int(attachment.get("size", -1))
		or API.digest(bytes) != digest
	):
		return null
	session.vault.write(bytes, path)
	return bytes


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _load_image():
	var bytes = await _fetch_bytes()
	if not is_instance_valid(self):
		return
	if not bytes is PackedByteArray:
		image_failed = true
		_show_unavailable()
		return
	image_bytes = bytes
	_show_thumbnail()


## Keep a stable hit area while the preview texture is scaled to fit.
func _show_thumbnail():
	_clear(image_slot)
	if image_bytes.is_empty():
		return
	var image := decode_image(image_bytes)
	if not image:
		image_failed = true
		_show_unavailable()
		return
	image_loaded = true
	# Keep the original bytes for full-screen viewing and saving.
	var scale_factor := minf(1., 480. / maxf(image.get_width(), image.get_height()))
	if scale_factor < 1.:
		image.resize(
			maxi(1, roundi(image.get_width() * scale_factor)),
			maxi(1, roundi(image.get_height() * scale_factor))
		)
	var texture := TextureRect.new()
	texture.texture = ImageTexture.create_from_image(image)
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var button := Button.new()
	button.flat = true
	button.accessibility_name = app.l10n.t("openImagePreview")
	button.tooltip_text = app.l10n.t("openImagePreview")
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = PawmateColors.INK
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(PawmateSpace.CHAT_BUBBLE_JOINED_RADIUS)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(
		func(): app.show_image_preview(str(attachment.get("name", "")), image_bytes)
	)
	button.custom_minimum_size = Vector2(192, 160)
	button.add_child(texture)
	texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image_slot.add_child(button)


## Fetches verified bytes and prompts for a destination before reporting saved/unavailable via toast.
func save():
	if saving:
		return
	saving = true
	save_icon.enabled = false
	save_icon.queue_redraw()
	save_button.disabled = true
	var bytes = await _fetch_bytes()
	if not is_instance_valid(self):
		return
	if not bytes is PackedByteArray:
		app.notify(app.l10n.t("attachmentUnavailable"))
	else:
		app.pick_save_file(
			str(attachment.get("name", "attachment")),
			func(path: String):
				var output := FileAccess.open(path, FileAccess.WRITE)
				if output and output.store_buffer(bytes):
					app.notify(app.l10n.t("attachmentSaved"))
				else:
					app.notify(app.l10n.t("attachmentUnavailable"))
		)
	saving = false
	save_icon.enabled = true
	save_icon.queue_redraw()
	save_button.disabled = false


## Decodes PNG/JPEG bytes with the Flutter 25-million-pixel decompression guard.
static func decode_image(bytes: PackedByteArray) -> Image:
	var image := Image.new()
	if bytes.size() >= 4 and bytes.slice(0, 4).hex_encode() == "89504e47":
		if image.load_png_from_buffer(bytes) != OK:
			return null
	elif (
		bytes.size() < 2
		or bytes[0] != 0xff
		or bytes[1] != 0xd8
		or image.load_jpg_from_buffer(bytes) != OK
	):
		return null
	if image.get_width() * image.get_height() > 25000000:
		return null
	return image
