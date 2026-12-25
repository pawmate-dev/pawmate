## Native Control for pre-rendered clay miniatures. The accessible parent
## button owns input. No live 3D viewport is needed for each icon.
class_name ClayIcon
extends TextureRect

const Emblem = preload("res://ui/design/icons/puzzle_emblem.gd")
var enabled := true:
	set(value):
		enabled = value
		modulate.a = 1 if value else .52


## A dark game tile needs only its own badge. Fall back to the light image
## for older archives and to the native drawing for an offline checkout.
func _init(key: String, active := true, pixels := 40.0, dark_badge := false):
	enabled = active
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	custom_minimum_size = Vector2.ONE * pixels
	size = custom_minimum_size
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if key in Emblem.GAMES:
		var Catalog = preload("res://games/catalog.gd")
		if dark_badge:
			texture = Catalog.sprite("dark_" + key)
		if not texture:
			texture = Catalog.sprite(key)
		if texture:
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			return
		var badge := Emblem.new(key)
		add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		badge.layout_numbers()
		return
	if key == "town":
		key = "house"
	var path := "res://assets/clay_icons/" + key + ".png"
	if ResourceLoader.exists(path):
		texture = load(path)
	else:
		var symbol: String = (
			{
				"Inviter": "person",
				"Invitee": "person",
				"life": "settings",
				"build": "edit",
				"chat": "mail_outline",
				"mail": "mail_outline",
				"game": "favorite",
				"countdowns": "favorite_border",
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
