## A bounded civil-date wheel. Reuse seven native labels even for years 1–9999.
extends Control

signal changed

const STEP := 46
const CENTER := 2

## The nearest row is always the committed value, even during a snap animation.
var value: int
var maximum: int
var caption: String
var rows: Array[Label] = []
var offset := 0.0
var motion: Tween
var still: bool
var held := false
var dragged := false
var start_y := 0.0
var start_value := 0


## One tab stop per column. The middle row has a shape and weight cue as well as color.
func _init(title: String, initial: int, limit: int, reduced: bool):
	caption = title
	value = initial
	maximum = limit
	still = reduced
	clip_contents = true
	custom_minimum_size = Vector2(68, STEP * 5)
	size_flags_horizontal = SIZE_EXPAND_FILL
	focus_mode = FOCUS_ALL
	mouse_force_pass_scroll_events = false
	tooltip_text = title
	for i in 7:
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_preset(PRESET_TOP_WIDE)
		label.offset_bottom = STEP
		add_child(label)
		rows.append(label)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	refresh()


## The focus outline stays fixed while labels travel through the selection well.
func _draw():
	var band := Rect2(0, STEP * CENTER, size.x, STEP)
	draw_style_box(PawmateColors.surface(PawmateColors.MINT_PAPER, 14, 2, true), band)
	if has_focus():
		draw_style_box(PawmateColors.focus_ring(14), band)


## Only paint numbers in range, leaving empty space beyond the endpoints.
func refresh():
	accessibility_name = "%s %d" % [caption, value]
	for i in rows.size():
		var number := value + i - 3
		var label := rows[i]
		label.visible = number >= 1 and number <= maximum
		label.text = ("%04d" if maximum == 9999 else "%02d") % number
		label.add_theme_font_override("font", PawmateTheme.font(700 if i == 3 else 400))
		label.add_theme_font_size_override("font_size", 22 if i == 3 else 17)
		label.add_theme_color_override(
			"font_color", PawmateColors.INK if i == 3 else PawmateColors.SOFT_BROWN
		)
	position_rows(offset)


## Keep labels under the finger between row boundaries.
func position_rows(distance: float):
	offset = distance
	for i in rows.size():
		rows[i].position.y = (i - 1) * STEP + distance


## Clamp before notifying the picker so February can never expose a stale day.
func select(number: int):
	var next := clampi(number, 1, maximum)
	if next == value:
		return
	value = next
	refresh()
	changed.emit()


## End an interrupted gesture without losing the nearest row.
func snap():
	if motion:
		motion.kill()
	if still or is_zero_approx(offset):
		position_rows(0)
	else:
		motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_method(position_rows, offset, 0.0, .14)


## Taps and wheel ticks move relative to the current center, even during animation.
func step_by(amount: int):
	var previous := value
	select(value + amount)
	position_rows(clampi(value - previous, -2, 2) * STEP)
	snap()


## Godot emulates left mouse input for a single touch. Handle only that stream
## so native touch and its synthetic mouse event cannot move the wheel twice.
func _gui_input(event: InputEvent):
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			step_by(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				grab_focus()
				if motion:
					motion.kill()
				position_rows(0)
				held = true
				dragged = false
				start_y = event.position.y
				start_value = value
			elif held:
				held = false
				if dragged:
					snap()
				else:
					step_by(floori(event.position.y / STEP) - CENTER)
		accept_event()
	elif event is InputEventMouseMotion and held:
		var distance: float = event.position.y - start_y
		dragged = dragged or absf(distance) > 5
		var travel := clampf(distance, (start_value - maximum) * STEP, (start_value - 1) * STEP)
		select(start_value - roundi(travel / STEP))
		position_rows(travel + (value - start_value) * STEP)
		accept_event()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP, KEY_DOWN:
				step_by(-1 if event.keycode == KEY_UP else 1)
			KEY_PAGEUP, KEY_PAGEDOWN:
				step_by(-10 if event.keycode == KEY_PAGEUP else 10)
			_:
				return
		accept_event()
