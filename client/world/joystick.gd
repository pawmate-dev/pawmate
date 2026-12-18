# Painted floating virtual joystick feedback overlay.
#
# Pure drawing over the room's touch state: the anchor and axis live in
# room.gd, this node only renders the paper disc and crayon outline while
# a drag stick is active. Hidden whenever the room or modal blocks input.
extends Control

var room


## Visible only while the room is interactive and a single-touch stick
## is active; redraw each frame so the knob follows the drag.
func _process(_delta):
	visible = room.active and room.stick >= 0
	if visible:
		queue_redraw()


## Draws the translucent paper base, rough ink outline and rose knob.
func _draw():
	draw_circle(room.anchor, 55, Color("#fff8e79c"))
	draw_circle(room.anchor, 55, Color("#3c35309a"), false, 2, true)
	var knob: Vector2 = room.anchor + room.axis * 37
	draw_circle(knob, 21, Color("#e98b8bdc"))
	draw_circle(knob, 21, Color("#3c3530"), false, 2, true)
