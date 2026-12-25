## Port of Flutter `ChatPage`: history, grouped bubbles, composer, receipts.
class_name ChatPage
extends VBoxContainer

var app
var session
var l10n: AppLocalizations
var scroll: ScrollContainer
var history: VBoxContainer
var viewport: Control
var composer: ChatComposer
var latest_button: PawmateTextButton
var incoming := {}
var reading := false
var _at_latest := true
var _rendering := false
var _render_again := false


## Composes the Flutter ChatPage hierarchy: viewport, scrolling history column, empty-state card, latest button and ChatComposer.
func _init(owner_app, owner_session):
	app = owner_app
	session = owner_session
	l10n = app.l10n
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	viewport = Control.new()
	viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(viewport)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	viewport.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	scroll.add_child(margin)
	history = VBoxContainer.new()
	history.add_theme_constant_override("separation", 0)
	history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ClayScaffold.allow_scroll(margin, scroll)
	margin.add_child(history)
	scroll.get_v_scroll_bar().value_changed.connect(func(_value): acknowledge.call_deferred())
	scroll.get_v_scroll_bar().value_changed.connect(_on_scroll)
	latest_button = PawmateTextButton.new("", _show_latest, "arrow_downward")
	latest_button.visible = false
	add_child(latest_button)
	composer = ChatComposer.new(l10n.t("messagePartner"))
	composer.set_labels(
		l10n.t("messagePartner"),
		l10n.t("chatAttachments"),
		l10n.t("chatStickers"),
		l10n.t("sendMessage")
	)
	composer.text = str(session.data.get("draft", ""))
	composer.text_changed.connect(_edited.unbind(1))
	composer.attachments_pressed.connect(_show_attachments)
	composer.stickers_pressed.connect(_show_stickers)
	composer.send_pressed.connect(_submit)
	add_child(composer)
	session.changed.connect(render)
	session.connection.connect(_connection)
	_edited()
	render.call_deferred()


## Recomputes composer send state when the session connection signal fires.
func _connection():
	_update_send()
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if not session.online and is_instance_valid(composer):
		pass


## Saves the draft, updates send validation and shows the 4000-character error.
func _edited():
	session.data.draft = composer.text
	session.schedule_save()
	_update_send()
	composer.set_error(l10n.t("messageTooLong") if composer.text.length() > 4000 else "")


## Recomputes whether the send button is enabled from text, length and revoked state.
func _update_send():
	var trimmed := composer.text.strip_edges()
	var too_long := composer.text.length() > 4000
	composer.set_send_enabled(not trimmed.is_empty() and not too_long and not session.api.revoked)


## Trims and bounds the draft, clears the composer and enqueues the text for offline-safe sending.
func _submit():
	var text := composer.text.strip_edges()
	if text.is_empty() or text.length() > 4000 or session.api.revoked:
		return
	composer.text = ""
	_edited()
	session.enqueue({"text": text})
	_show_latest()


## Implements Flutter's 5-minute/sender grouping rule that decides where a bubble gets its tail.
func _group_end(messages: Array, index: int) -> bool:
	if index >= messages.size() - 1:
		return true
	var current: Dictionary = messages[index]
	var newer: Dictionary = messages[index + 1]
	if current.get("sender", "") != newer.get("sender", ""):
		return true
	var a := _stamp(str(current.get("created_at", "")))
	var b := _stamp(str(newer.get("created_at", "")))
	return absf(b - a) > 300.0


## Parses the server/local timestamp prefix into unix seconds for grouping comparisons.
static func _stamp(value: String) -> float:
	if value.length() < 16:
		return 0.0
	var iso := value.substr(0, 19)
	if iso.length() == 16:
		iso += ":00"
	var unix := Time.get_unix_time_from_datetime_string(iso)
	return unix if unix > 0 else 0.0


## Rebuilds grouped ChatMessageBubble rows from history/outbox, attaches ChatAttachmentView content and tracks incoming bubbles for read receipts.
func render():
	if _rendering:
		# An upload acknowledgement can arrive during the two layout frames.
		_render_again = true
		return
	_render_again = false
	_rendering = true
	if not is_instance_valid(self) or not is_inside_tree():
		_rendering = false
		return
	var bar := scroll.get_v_scroll_bar()
	var at_end := bar.max_value - bar.page - bar.value < 25.0
	var previous_bottom := bar.max_value - bar.value
	_clear(history)
	incoming.clear()
	if session.data.get("older", false):
		var earlier := PawmateTextButton.new(l10n.t("loadEarlier"), session.older)
		earlier.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		history.add_child(earlier)
	var messages: Array = []
	messages.append_array(session.data.get("history", []))
	var pending: Array = session.data.get("outbox", [])
	for item in pending:
		messages.append(item)
	if messages.is_empty() and not session.data.get("older", false):
		var empty := Label.new()
		empty.text = l10n.t("firstMessage")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
		history.add_child(empty)
	for index in messages.size():
		var message: Dictionary = messages[index]
		var is_pending := message.has("client_id") and not message.has("id")
		var own: bool = (
			str(message.get("sender", "")) == str(session.data.get("role", ""))
			if not is_pending
			else true
		)
		var group_end := _group_end(messages, index)
		var delivery := ""
		var status := ""
		if is_pending:
			var sending: bool = not message.get("failed", false)
			delivery = "sending" if sending else "failed"
			status = l10n.t("sending" if sending else "notSent")
		elif own:
			var id_value := int(message.get("id", 0))
			if message.has("id"):
				delivery = (
					"read" if id_value <= int(session.data.get("partner_read_id", 0)) else "sent"
				)
				status = l10n.t("read" if delivery == "read" else "unread")
			else:
				delivery = "sending"
				status = l10n.t("sending")
		var content: Control = null
		var body := str(message.get("text", ""))
		if message.has("attachment") or message.has("data") or message.has("kind"):
			var file: Dictionary = message.get("attachment", message)
			var local: Variant = message.get("data") if message.has("data") else null
			if is_pending and local is PackedByteArray:
				file = message.duplicate()
				file["size"] = local.size()
			# The server echoes the file name in text. Old Android picks
			# may contain a document ID instead of a human-readable name.
			if file.get("kind") == "image" and body == file.get("name"):
				body = ""
			content = ChatAttachmentView.new(app, session, file, local)
		var time_text := str(message.get("created_at", ""))
		var bubble: ChatMessageBubble
		var retry := Callable()
		if is_pending and message.get("failed", false):
			retry = func():
				message.failed = false
				session.flush()
		bubble = ChatMessageBubble.new(
			body, own, status, time_text, delivery, group_end, retry, content
		)
		history.add_child(bubble)
		if not own and message.has("id"):
			incoming[int(message.id)] = bubble
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(self) or not is_inside_tree():
		_rendering = false
		return
	scroll.scroll_vertical = int(bar.max_value if at_end else bar.max_value - previous_bottom)
	_at_latest = at_end
	acknowledge()
	_rendering = false
	if _render_again:
		render.call_deferred()


## Removes and frees every child of the container before a rebuild.
func _clear(parent: Node):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## Tracks whether the history is at the latest message and refreshes unread jump state.
func _on_scroll(_value):
	if not is_inside_tree():
		return
	var bar := scroll.get_v_scroll_bar()
	_at_latest = bar.max_value - bar.page - bar.value <= 24.0
	_update_latest_button()
	acknowledge.call_deferred()


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
func _update_latest_button():
	var unread := int(session.data.get("unread", 0))
	latest_button.visible = not _at_latest and unread > 0
	if latest_button.visible:
		latest_button.set_label(l10n.format("unreadGoLatest", {"count": unread}))


## Scrolls to the newest message when the unread jump button is pressed.
func _show_latest():
	if not scroll.is_inside_tree():
		return
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


## Finds incoming bubbles visible inside the scroll viewport and sends the highest id to /chat/read.
func acknowledge():
	if reading or not session.online or not session.active or not is_visible_in_tree():
		return
	var latest := int(session.data.get("read_id", 0))
	var bounds := scroll.get_global_rect()
	for id in incoming:
		var node: Control = incoming[id]
		if is_instance_valid(node) and bounds.intersects(node.get_global_rect()):
			latest = maxi(latest, int(id))
	if latest <= int(session.data.get("read_id", 0)):
		return
	reading = true
	var receipt = await session.api.request("chat/read", {"message_id": latest})
	if receipt is Dictionary:
		session.data.read_id = int(receipt.read_id)
		session.save()
	reading = false


## Opens the paper bottom sheet with file/photo attachment actions.
func _show_attachments():
	app.show_attachment_sheet(func(): _pick(false), func(): _pick(true))


## Explains the planned sticker pack through the shared paper snackbar.
func _show_stickers():
	app.notify(l10n.t("chatStickersPlanned"))


## Keep the Android content URI intact until FileAccess has read the stream.
func _pick(image_only: bool):
	if not session.api.revoked:
		app.pick_file(accept_file.bind(image_only), image_only)


## Check the selected bytes before queuing. Document providers may return
## opaque IDs without an extension even for ordinary PNG or JPEG images.
func accept_file(path: String, image_only: bool):
	if session.api.revoked or not is_inside_tree():
		return
	if path.is_empty():
		return
	var file := FileAccess.open(path, FileAccess.READ)
	var name := path.get_file()
	if (
		not file
		or file.get_length() < 1
		or file.get_length() > 20971520
		or name.contains('"')
		or name.contains("\n")
		or name.contains("\r")
	):
		app.notify(l10n.t("attachmentPickError"))
		return
	var bytes := file.get_buffer(file.get_length())
	if bytes.size() != file.get_length():
		app.notify(l10n.t("attachmentPickError"))
		return
	if image_only and ChatAttachmentView.decode_image(bytes) == null:
		app.notify(l10n.t("attachmentPickError"))
		return
	if image_only and name.get_extension().to_lower() not in ["jpg", "jpeg", "png"]:
		name = "photo.png" if bytes[0] == 0x89 else "photo.jpg"
	session.enqueue({"kind": "image" if image_only else "file", "name": name, "data": bytes})
	_show_latest()
