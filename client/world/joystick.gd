# Painted floating virtual joystick feedback overlay.
#
# Pure drawing over the room's touch state: the anchor and axis live in
# room.gd, this node only renders the soft clay thumb pad while
# a drag stick is active. Hidden whenever the room or modal blocks input.
extends Control

var room


## Visible only while the room is interactive and a single-touch stick
## is active; redraw each frame so the knob follows the drag.
func _process(_delta):
	visible = room.active and room.stick >= 0
	if visible:
		queue_redraw()


## A low raised rim and small highlight keep the thumb position legible.
func _draw():
	draw_circle(room.anchor + Vector2.DOWN * 4, 55, PawmateColors.SHADOW)
	draw_circle(room.anchor, 55, Color(PawmateColors.PAPER, .62))
	var knob: Vector2 = room.anchor + room.axis * 37
	draw_circle(knob + Vector2.DOWN * 4, 22, PawmateColors.ROSE.darkened(.18))
	draw_circle(knob, 22, PawmateColors.ROSE)
	draw_circle(knob - Vector2(6, 7), 7, Color(PawmateColors.PAPER, .34))
