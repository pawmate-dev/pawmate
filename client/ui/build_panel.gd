## Clay toolbox over the live scene. An edit session owns a local undo stack;
## only explicit confirmation updates the encrypted session or the server.
extends VBoxContainer
signal notice(key: String)
const Outdoor = preload("res://world/outdoor.gd")
const Plan = preload("res://world/plan.gd")

var room
var hud: Control
var locale: AppLocalizations
var session
var demo: bool
var history: Array = []
var original: Dictionary
var revision: int
var tool := "floor"
var turn := 0
var hint := Label.new()
var tools := GridContainer.new()
var actions := HBoxContainer.new()
var buttons := {}
var conflict := VBoxContainer.new()


## Only the bottom paper card intercepts touch events.
func mount(world, overlay: Control, strings: AppLocalizations, state, preview: bool):
	room = world
	hud = overlay
	locale = strings
	session = state
	demo = preview
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	var card := ClayCard.new(PawmateColors.CARD, 12)
	add_child(card)
	var column := VBoxContainer.new()
	card.add_child(column)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(hint)
	column.add_child(tools)
	tools.columns = 5
	for id in Plan.TOOLS + Outdoor.TOOLS:
		buttons[id] = button(id, choose.bind(id))
		tools.add_child(buttons[id])
	column.add_child(actions)
	for pair in [
		["cancel", finish.bind(false)],
		["undo", undo],
		["turn", rotate_item],
		["save", finish.bind(true)]
	]:
		actions.add_child(button(pair[0], pair[1]))
	column.add_child(conflict)
	conflict.add_child(button("local", resolve.bind(true)))
	conflict.add_child(button("remote", resolve.bind(false)))
	room.tapped.connect(place)
	hide()


func button(id: String, action: Callable) -> Button:
	var label := locale.t("build_" + id)
	var result := ClayButton.new(label, action, false)
	result.tooltip_text = label
	return result


## Take an immutable snapshot before entering the top-down workspace.
func open(initial_tool := "floor"):
	var feet := Vector2(room.player.position.x, room.player.position.z)
	var plot := Rect2(Plan.STARTER_PLOT)
	var nearby := feet.distance_to(feet.clamp(plot.position * 2, plot.end * 2)) <= Plan.BUILD_RADIUS
	for slot in Outdoor.slots():
		if feet.distance_to(slot[2]) <= Plan.BUILD_RADIUS:
			if not nearby and initial_tool == "floor":
				initial_tool = slot[0]
			nearby = true
	if not nearby:
		notice.emit("buildCloser")
		return
	hud.hide()
	show()
	var pending: bool = not demo and session.data.has("conflict")
	conflict.visible = pending
	tools.visible = not pending
	actions.visible = not pending
	original = room.plan
	revision = int(session.data.get("revision", 0))
	history.clear()
	room.edit_mode(true, original)
	choose(initial_tool)
	if pending:
		hint.text = locale.t("build_conflict")


func resolve(local: bool):
	session.resolve_plan(local)
	finish(false)


## Describe tool selection and orientation independently of button color.
func choose(id: String):
	tool = id
	for name_id in buttons:
		buttons[name_id].disabled = name_id == id
		buttons[name_id].set_label(("✓ " if name_id == id else "") + locale.t("build_" + name_id))
	hint.text = (
		locale.t("build_" + tool)
		+ " · "
		+ locale.t(
			(
				"build_hint"
				if tool in ["floor", "erase"]
				else ("build_wallHint" if tool in Plan.EDGES else "build_itemHint")
			)
		)
	)
	if tool in Outdoor.TOOLS:
		hint.text = locale.t("build_dockHint" if tool == "dock" else "build_outdoorHint")
	if tool in Plan.ITEMS:
		hint.text += " %d°" % (turn * 90)
	hint.text += "\n" + locale.t("buildRadius")


## Turn the last placed furnishing when possible and retain that angle for
## the next placement. Rotation never expands an item beyond its cell.
func rotate_item():
	turn = (turn + 1) % 4
	if tool in Plan.ITEMS and history.size():
		var next: Dictionary = room.plan.duplicate()
		for id in next:
			if next[id] != history.back().get(id) and next[id].left(-1) == tool:
				history.append(room.plan)
				next[id] = tool + str(turn)
				room.rebuild(next)
				break
	choose(tool)


## Reject invalid operations without consuming an undo slot.
func place(point: Vector3):
	if conflict.visible:
		return
	var next: Dictionary
	var slot := Outdoor.pick(point, tool)
	# Indoor floors own overlapping taps. An outdoor tool can still
	# restore the original trail after the floor has been removed.
	var floor_id := Plan.key(floori(point.x / 2), floori(point.z / 2))
	if tool == "erase" and not slot.is_empty() and not Outdoor.present(room.plan, slot):
		slot = []
	if (
		tool == "erase"
		and (room.plan.has(floor_id) or Plan.selection(room.plan, point, tool).y != 0)
	):
		slot = []
	if not slot.is_empty():
		var feet := Vector2(room.player.position.x, room.player.position.z)
		if feet.distance_to(slot[2]) > Plan.BUILD_RADIUS:
			hint.text = locale.t("buildCloser")
			return
		next = Outdoor.edit(room.plan, slot, tool == "erase")
		if next == room.plan:
			hint.text = locale.t("build_dockHint" if slot[0] == "dock" else "build_outdoorHint")
			return
	elif tool in Outdoor.TOOLS:
		hint.text = locale.t("outsidePlot")
		return
	else:
		var target := Plan.selection(room.plan, point, tool)
		var reason := Plan.restriction(target, room.player.position)
		if not reason.is_empty():
			hint.text = locale.t(reason)
			return
		next = Plan.edit(room.plan, target, point, tool, turn)
	if next == room.plan:
		hint.text = locale.t("build_invalid")
		return
	history.append(room.plan)
	if history.size() > 64:
		history.pop_front()
	room.rebuild(next)
	choose(tool)


func undo():
	if history.size():
		room.rebuild(history.pop_back())
	choose(tool)


## If the other device saved during editing, keep the stale base revision
## so the next poll reports the conflict instead of silently overwriting it.
func finish(commit: bool):
	var value: Dictionary = room.plan if commit else original
	if not demo:
		if commit and value != original:
			session.stage_plan(value, revision)
		else:
			value = session.data.get("plan", original)
	room.edit_mode(false, value)
	hide()
	hud.show()
