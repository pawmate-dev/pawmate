## Native ink symbols and companion portraits. The accessible parent
## button owns input. No live 3D viewport is needed for each icon.
class_name ClayIcon
extends TextureRect

var enabled := true:
	set(value):
		enabled = value
		modulate.a = 1 if value else .52


func _init(key: String, active := true, pixels := 40.0):
	enabled = active
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	custom_minimum_size = Vector2.ONE * pixels
	size = custom_minimum_size
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if key in ["Inviter", "Invitee"]:
		drawing = key
		return
	drawing = "pot" if key == "decor" else key
	if drawing in LINES:
		return
	drawing = ""
	var symbol: String = (
		{
			"solo": "person",
			"coop": "link",
			"turn": "refresh",
			"together": "favorite_border",
			"kiss": "favorite",
			"hug": "favorite_border",
			"holdHands": "link",
			"chat": "mail_outline",
			"Inviter": "person",
			"Invitee": "person",
			"life": "settings",
			"build": "edit",
			"mail": "mail_outline",
			"game": "favorite",
			"createInvitation": "mail_outline",
			"acceptInvitation": "link",
			"restoreHome": "key_outlined",
			"addDevice": "devices",
			"stickers": "favorite",
			"file": "attach_file",
			"save": "arrow_downward"
		}
		. get(key, key)
	)
	var glyph := MaterialIcon.create(symbol, pixels * .72)
	add_child(glyph)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Two-colour line art on a 24-unit grid. Preserve the native accessible
## button hierarchy and leave all hit testing to the parent.
const LINES = {
	"game": [[4, 3, 20, 3, 20, 21, 4, 21, 4, 3], [8, 9, 12, 9], [10, 7, 10, 11], [14, 15, 16, 15]],
	"build": [[3, 19, 14, 8, 17, 11, 6, 22, 3, 19], [10, 5, 13, 2, 22, 11, 19, 14, 10, 5]],
	"life":
	[
		[3, 6, 8, 6],
		[12, 6, 21, 6],
		[3, 12, 14, 12],
		[18, 12, 21, 12],
		[3, 18, 6, 18],
		[10, 18, 21, 18],
		[10, 4, 10, 8],
		[16, 10, 16, 14],
		[8, 16, 8, 20]
	],
	"shikaku":
	[[3, 3, 21, 3, 21, 21, 3, 21, 3, 3], [11, 3, 11, 21], [3, 10, 11, 10], [11, 14, 21, 14]],
	"kings": [[3, 6, 8, 11, 12, 4, 16, 11, 21, 6, 18, 17, 6, 17, 3, 6], [6, 20, 18, 20]],
	"atoms":
	[
		[5, 7, 12, 4, 19, 8, 19, 16, 12, 20, 5, 16, 5, 7],
		[8, 9, 12, 7],
		[16, 10, 16, 14],
		[8, 15, 12, 17]
	],
	"pipes":
	[
		[3, 5, 14, 5, 19, 10, 19, 21],
		[3, 11, 11, 11, 13, 13, 13, 21],
		[6, 3, 6, 13],
		[11, 18, 21, 18]
	],
	"house":
	[[2, 11, 12, 3, 22, 11], [5, 9, 5, 21, 19, 21, 19, 9], [10, 21, 10, 14, 14, 14, 14, 21]],
	"wall": [[3, 4, 21, 4, 21, 20, 3, 20, 3, 4], [3, 12, 21, 12], [9, 4, 9, 12], [15, 12, 15, 20]],
	"floor": [[2, 12, 12, 6, 22, 12, 12, 18, 2, 12], [7, 9, 17, 15], [7, 15, 17, 9]],
	"land": [[2, 19, 9, 5, 15, 15, 18, 10, 22, 19, 2, 19]],
	"door": [[5, 21, 5, 3, 19, 3, 19, 21], [3, 21, 21, 21], [14, 13, 16, 13]],
	"window": [[3, 3, 21, 3, 21, 21, 3, 21, 3, 3], [12, 3, 12, 21], [3, 12, 21, 12]],
	"fence":
	[
		[3, 20, 3, 7, 6, 4, 9, 7, 9, 20],
		[15, 20, 15, 7, 18, 4, 21, 7, 21, 20],
		[9, 10, 15, 10],
		[9, 16, 15, 16]
	],
	"dock":
	[
		[6, 15, 6, 3, 18, 3, 18, 15],
		[6, 7, 18, 7],
		[6, 11, 18, 11],
		[2, 19, 7, 17, 12, 19, 17, 17, 22, 19]
	],
	"road": [[3, 21, 9, 3], [21, 21, 15, 3], [12, 5, 12, 9], [12, 14, 12, 20]],
	"art": [[3, 4, 21, 4, 21, 20, 3, 20, 3, 4], [3, 16, 9, 10, 14, 16, 17, 13, 21, 17]],
	"table": [[2, 8, 22, 8, 22, 11, 2, 11, 2, 8], [5, 11, 5, 20], [19, 11, 19, 20]],
	"sofa":
	[
		[3, 11, 7, 11, 7, 15, 17, 15, 17, 11, 21, 11, 21, 19, 3, 19, 3, 11],
		[5, 11, 5, 6, 19, 6, 19, 11]
	],
	"bed":
	[[3, 5, 3, 20], [3, 16, 21, 16, 21, 20], [3, 12, 10, 12, 10, 9, 21, 9, 21, 16], [5, 9, 7, 9]],
	"pot":
	[
		[6, 13, 18, 13, 16, 21, 8, 21, 6, 13],
		[12, 13, 12, 7, 17, 3, 20, 3, 19, 7, 12, 10, 5, 7, 4, 4, 8, 4, 12, 7]
	],
	"erase": [[3, 14, 14, 3, 21, 10, 11, 20, 9, 20, 3, 14], [8, 9, 15, 16], [10, 20, 22, 20]],
	"undo": [[4, 10, 16, 10, 20, 14, 20, 19], [9, 5, 4, 10, 9, 15]],
	"race": [[5, 22, 5, 3, 20, 3, 16, 8, 20, 13, 5, 13]],
	"town":
	[
		[3, 10, 6, 4, 18, 4, 21, 10, 3, 10],
		[5, 10, 5, 21, 19, 21, 19, 10],
		[10, 21, 10, 15, 14, 15, 14, 21]
	],
}
var drawing := ""


## Use the same optical weight in toolbars and game selection cards.
func _draw():
	if drawing.is_empty():
		return
	var scale_factor := minf(size.x, size.y) * .78 / 24.
	draw_set_transform(size * .5 - Vector2.ONE * 12. * scale_factor, 0, Vector2.ONE * scale_factor)
	if drawing in ["Inviter", "Invitee"]:
		portrait(drawing == "Inviter")
		return
	for path in LINES[drawing]:
		var points := PackedVector2Array()
		for i in range(0, path.size(), 2):
			points.append(Vector2(path[i], path[i + 1]))
		draw_polyline(
			points, PawmateColors.INK if points.size() > 2 else PawmateColors.FOCUS, 1.65, true
		)


## Flat silhouettes echo the companions' hair and accessories. Uploaded
## portraits take priority in the avatar component.
func portrait(cap: bool):
	var ink := PawmateColors.INK
	var hair := PawmateColors.HAIR
	draw_circle(
		Vector2(12, 12),
		11.5,
		PawmateColors.INVITE_PAPER if cap else PawmateColors.ROSE_PAPER,
		true,
		-1,
		true
	)
	draw_circle(Vector2(12, 11), 9., hair, true, -1, true)
	if not cap:
		draw_rect(Rect2(3, 11, 18, 7), hair)
	draw_circle(Vector2(12, 13.5), 7.5, PawmateColors.SKIN, true, -1, true)
	draw_colored_polygon(
		PackedVector2Array(
			[
				Vector2(4, 10),
				Vector2(7, 4),
				Vector2(16, 4),
				Vector2(20, 11),
				Vector2(15, 8),
				Vector2(15, 10),
				Vector2(11, 8),
				Vector2(7, 11),
				Vector2(8, 9)
			]
		),
		hair
	)
	for x in [9, 15]:
		draw_circle(Vector2(x, 13), .86, ink, true, -1, true)
		if cap:
			draw_arc(Vector2(x, 13), 2.6, 0, TAU, 18, ink, .88, true)
	if cap:
		draw_circle(Vector2(12, 6), 6., PawmateColors.TERRACOTTA, true, -1, true)
		draw_line(Vector2(3, 8), Vector2(21, 8), PawmateColors.TERRACOTTA, 3., true)
		draw_line(Vector2(11, 13), Vector2(13, 13), ink, .9, true)
	else:
		draw_line(Vector2(17, 6), Vector2(20, 9), PawmateColors.SUN, 1.5, true)
	draw_arc(Vector2(12, 15.6), 1.7, .48, PI - .48, 10, ink, .85, true)
