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
const GROUPS = {
	"land": ["floor", "road", "fence", "dock", "erase"],
	"house": ["wall", "door", "window", "art", "erase"],
	"decor": ["sofa", "bed", "pot", "table", "erase"]
}
var tools := HBoxContainer.new()
var items := VBoxContainer.new()
var actions := HBoxContainer.new()
var buttons := {}
var mover
var conflict := VBoxContainer.new()


## Let touches outside the two rails and bottom actions reach the world.
func mount(world, overlay: Control, strings: AppLocalizations, state, preview: bool):
	room = world
	hud = overlay
	locale = strings
	session = state
	demo = preview
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_child(tools)
	tools.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tools.size_flags_horizontal = Control.SIZE_SHRINK_END
	var categories := VBoxContainer.new()
	for box in [items, categories]:
		var rail := ScrollContainer.new()
		rail.custom_minimum_size.x = 64
		rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rail.custom_minimum_size.y = minf(284, get_viewport_rect().size.y * .46)
		tools.add_child(rail)
		rail.add_child(box)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ClayScaffold.allow_scroll(box, rail)
	for group in GROUPS:
		categories.add_child(button(group, category.bind(group)))
	var card := ClayCard.new(PawmateColors.CARD, 8)
	add_child(card)
	var column := VBoxContainer.new()
	card.add_child(column)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(hint)
	column.add_child(actions)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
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
	if id in ["local", "remote"]:
		return ClayButton.new(label, action, false)
	var result := ClayIconButton.new(
		label, ClayIcon.new("close" if id == "cancel" else id, true, 40), action
	)
	result.custom_minimum_size = Vector2(52, 52)
	result.flat = false
	for style in ["normal", "hover", "pressed", "disabled"]:
		result.add_theme_stylebox_override(
			style,
			PawmateColors.surface(
				PawmateColors.MINT if style == "disabled" else PawmateColors.PAPER,
				20,
				1 if style == "pressed" else 3
			)
		)
	return result


## Replace only the secondary rail and keep its scroll gesture independent.
func category(group: String, selected := ""):
	for child in items.get_children():
		items.remove_child(child)
		child.queue_free()
	buttons.clear()
	for id in GROUPS[group]:
		buttons[id] = button(id, choose.bind(id))
		items.add_child(buttons[id])
	items.get_parent().scroll_vertical = 0
	choose(selected if selected else GROUPS[group][0])


## Take an immutable snapshot before entering the top-down workspace.
func open(initial_tool := "floor"):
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
	for group in GROUPS:
		if initial_tool in GROUPS[group]:
			category(group, initial_tool)
			break
	if pending:
		hint.text = locale.t("build_conflict")


## Reuse the edit snapshot and conflict handling for a whole-building move.
func move_shop(id: int):
	open()
	if conflict.visible:
		return
	tools.hide()
	actions.get_child(1).hide()
	actions.get_child(2).hide()
	mover = preload("res://ui/shop_drag.gd").new()
	add_child(mover)
	move_child(mover, 0)
	mover.begin(self, id)


func resolve(local: bool):
	session.resolve_plan(local)
	finish(false)


## Describe tool selection and orientation independently of button color.
func choose(id: String):
	tool = id
	for name_id in buttons:
		buttons[name_id].disabled = name_id == id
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
	if tool in ["dock", "road", "fence"]:
		hint.text = locale.t("build_dockHint" if tool == "dock" else "build_outdoorHint")
	if tool in Plan.ITEMS or tool == "fence":
		hint.text += " %d°" % (turn * 90)
	hint.text += "\n" + locale.t("buildRadius")


## Turn the last placed furnishing when possible and retain that angle for
## the next placement. Rotation never expands an item beyond its cell.
func rotate_item():
	turn = (turn + 1) % 4
	if (tool in Plan.ITEMS or tool == "fence") and history.size():
		var next: Dictionary = room.plan.duplicate()
		for id in next:
			if next[id] != history.back().get(id) and next[id].left(-1) == tool:
				history.append(room.plan)
				next[id] = tool + str(turn % 2 if tool == "fence" else turn)
				room.rebuild(next)
				break
	choose(tool)


## Reject invalid operations without consuming an undo slot.
func place(point: Vector3):
	if mover or conflict.visible:
		return
	var target := Plan.selection(room.plan, point, tool)
	var reason := Plan.restriction(target, room.player.position)
	if reason:
		hint.text = locale.t(reason)
		return
	var cell := Vector2i(target.x, target.z)
	var side := Vector2i(int(target.y == 1), int(target.y == 2))
	if (
		tool != "erase"
		and not room.terrain.open(cell, tool == "dock")
		and not (target.y and room.terrain.open(cell - side))
	):
		hint.text = locale.t("outsidePlot")
		return
	var next := Plan.edit(room.plan, target, point, tool, turn)
	if not Outdoor.connected(next, room.terrain):
		hint.text = locale.t("build_dockHint")
		return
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
	if mover:
		if commit and not mover.allowed:
			return
		if commit:
			value = mover.candidate
		mover.queue_free()
		mover = null
		actions.get_child(1).show()
		actions.get_child(2).show()
		actions.get_child(3).disabled = false
	if not demo:
		if commit and value != original:
			session.stage_plan(value, revision)
		else:
			value = session.data.get("plan", original)
	room.edit_mode(false, value)
	hide()
	hud.show()
