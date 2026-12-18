## Port of Flutter `ChatImagePreviewPage` with pinch/wheel zoom and drag pan.
class_name ChatImagePreviewPage
extends Control

var app
var filename := ""
var bytes := PackedByteArray()
var zoom := 1.0
var fingers := {}
var photo: TextureRect
var caption: Label


## Builds the paper image-preview page with 56px title/close bar and zoomable image surface.
func _init(owner_app, name_value: String, data: PackedByteArray):
	app = owner_app
	filename = name_value
	bytes = data
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = PawmateColors.PAPER
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := HBoxContainer.new()
	bar.custom_minimum_size.y = 56
	bar.add_theme_constant_override("separation", 0)
	column.add_child(bar)
	var title := Label.new()
	title.text = filename
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var title_margin := MarginContainer.new()
	title_margin.add_theme_constant_override("margin_left", 16)
	title_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_margin.add_child(title)
	bar.add_child(title_margin)
	var close := CrayonIconButton.new(
		app.l10n.t("closeImagePreview"),
		ComposerDoodleIcon.new("close", true, 28),
		func(): app.close_preview()
	)
	bar.add_child(close)
	var close_margin := MarginContainer.new()
	close_margin.add_theme_constant_override("margin_right", int(PawmateSpace.SMALL))
	column.add_child(close_margin)
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.clip_contents = true
	holder.accessibility_name = app.l10n.t("imagePreviewHint")
	holder.tooltip_text = app.l10n.t("imagePreviewHint")
	column.add_child(holder)
	var image := Image.new()
	if image.load_png_from_buffer(bytes) != OK and image.load_jpg_from_buffer(bytes) != OK:
		caption = Label.new()
		caption.text = app.l10n.t("attachmentUnavailable")
		holder.add_child(caption)
		return
	photo = TextureRect.new()
	photo.texture = ImageTexture.create_from_image(image)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.accessibility_name = filename
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(photo)
	holder.gui_input.connect(_on_input)


## Handles two-finger pinch zoom, wheel zoom, single-finger pan and desktop drag.
func _on_input(event: InputEvent):
	if photo == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position
		else:
			fingers.erase(event.index)
	elif event is InputEventScreenDrag:
		if fingers.size() == 2:
			var other: Vector2 = fingers.values()[int(fingers.keys()[0] == event.index)]
			zoom *= (
				event.position.distance_to(other)
				/ maxf(1.0, fingers[event.index].distance_to(other))
			)
		else:
			photo.position += event.relative
		fingers[event.index] = event.position
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom *= 1.12
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom /= 1.12
	elif (
		event is InputEventMouseMotion
		and event.button_mask == MOUSE_BUTTON_MASK_LEFT
		and event.device != InputEvent.DEVICE_ID_EMULATION
	):
		photo.position += event.relative
	zoom = clampf(zoom, 1.0, 5.0)
	photo.pivot_offset = photo.size / 2.0
	photo.scale = Vector2.ONE * zoom
