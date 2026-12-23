## Direct manipulation on the coastal terrace. Only the preview transform
## changes during a drag. The ordinary builder owns save, cancel and revision.
extends Control
const Town = preload("res://world/town.gd")
var panel
var venue: int
var origin: Vector2i
var cell: Vector2i
var start: Vector3
var finger := -1
var candidate: Dictionary
var allowed := true


## Rotate the long street into portrait and reserve the bottom for actions.
func begin(owner_panel, id: int):
	panel = owner_panel
	venue = id
	var room = panel.room
	origin = room.shops[id].lot
	cell = origin
	candidate = room.plan
	room.yaw = PI / 2 if get_viewport_rect().size.aspect() < 1 else 0.
	room.focus = Vector3(-4, 0, -4) if room.yaw else Vector3(0, 0, -2)
	room.zoom = (
		room.extent
		/ (
			maxf(32., 96. * get_viewport_rect().size.aspect())
			if room.yaw
			else maxf(86., 34. * get_viewport_rect().size.aspect())
		)
	)
	room.adjust_camera()
	for shop in room.shops:
		shop.roof.show()
		for wall in shop.walls:
			wall.scale.y = 1.
	room.roof.show()
	for wall in room.walls:
		wall.scale.y = 1.
	panel.hint.text = panel.locale.t("chooseLot")
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	queue_redraw()


## Project the footprint at ground level so grabbing the eaves doesn't
## jump the building to the pointer centre.
func screen(p: Vector2i) -> Vector2:
	return panel.room.camera.unproject_position(Vector3(p.x * 2, 0, p.y * 2)) - global_position


func _draw():
	if not panel:
		return
	for x in range(-20, 21):
		draw_line(screen(Vector2i(x, -8)), screen(Vector2i(x, 4)), Color(PawmateColors.INK, .18))
	for z in range(-8, 5):
		draw_line(screen(Vector2i(-20, z)), screen(Vector2i(20, z)), Color(PawmateColors.INK, .18))
	var rect := Rect2(screen(cell), screen(cell + Town.SIZE) - screen(cell)).abs()
	draw_rect(rect, PawmateColors.PRIMARY if allowed else PawmateColors.ERROR, false, 3.)
	if not allowed:
		draw_line(rect.position, rect.end, PawmateColors.ERROR, 3.)


## Capture one pointer only. Touch release can arrive outside the panel.
func grab(index: int, p: Vector2):
	if finger != -1:
		return
	var box := Rect2(screen(cell), screen(cell + Town.SIZE) - screen(cell)).abs()
	if not box.grow(10).has_point(p):
		return
	finger = index
	start = panel.room.ground(p + global_position)
	origin = cell


## Check all twelve cells including the entrance against the current map.
func slide(index: int, p: Vector2):
	if index != finger or finger == -1:
		return
	var room = panel.room
	var delta: Vector3 = room.ground(p + global_position) - start
	var target := origin + Vector2i(roundi(delta.x / 2.), roundi(delta.z / 2.))
	if target == cell:
		return
	cell = target
	var shop = room.shops[venue]
	var offset: Vector2i = cell - shop.lot
	shop.entry.get_parent().position = Vector3(offset.x * 2, 0, offset.y * 2)
	candidate = Town.move(room.plan, venue, cell)
	allowed = cell == shop.lot or candidate != room.plan
	if allowed:
		for x in 3:
			for z in 4:
				var at := cell + Vector2i(x, z)
				if not room.terrain.open(at) or room.terrain.footing(at) > .05:
					allowed = false
	panel.hint.text = panel.locale.t("moveHere" if allowed else "build_invalid")
	panel.actions.get_child(3).disabled = not allowed
	queue_redraw()


func _gui_input(event):
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if (
		event is InputEventScreenTouch
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
	):
		var index: int = event.index if event is InputEventScreenTouch else 0
		if event.pressed:
			grab(index, event.position)
		elif finger == index:
			slide(index, event.position)
			finger = -1
	elif event is InputEventScreenDrag:
		slide(event.index, event.position)
	elif event is InputEventMouseMotion:
		slide(0, event.position)
