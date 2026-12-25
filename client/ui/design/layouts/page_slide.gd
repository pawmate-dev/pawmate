## Slide native pages in a fixed viewport. Each page keeps its own scroll
## position and layout while both are visible during navigation.
extends Control

var current: Control
var previous: Control
var motion: Tween
var cached: Array[Control] = []


func _init():
	clip_contents = true
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE


## Disable input on the outgoing page immediately. A quick reversal starts
## at the visible position instead of replaying the entire distance.
func show_page(page: Control, backwards: bool, still: bool, keep := false):
	if current == page:
		return
	var distance := size.x * (-1. if backwards else 1.)
	var start := distance
	if motion:
		motion.kill()
		if previous and signf(current.position.x) == -signf(distance):
			start += current.position.x
		retire()
	previous = current
	current = page
	if not page.get_parent():
		add_child(page)
		page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		if keep:
			cached.append(page)
	page.show()
	page.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	page.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	if not previous or still or is_zero_approx(start) or not is_visible_in_tree():
		retire()
		return
	previous.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	previous.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	page.position.x = start
	previous.position.x = start - distance
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var duration := .26 * absf(start / distance)
	motion.tween_property(page, "position:x", 0., duration)
	motion.tween_property(previous, "position:x", -distance, duration)
	motion.chain().tween_callback(retire)


## Only the library and puzzle setup survive navigation.
func retire():
	current.position.x = 0
	if previous:
		previous.hide()
		if previous not in cached:
			previous.queue_free()
		previous = null
	motion = null
