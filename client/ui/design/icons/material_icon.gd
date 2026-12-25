## Material icon glyph helper backed by the bundled MaterialIcons font.
class_name MaterialIcon
extends Label

const CODEPOINTS := {
	"language": 0xe366,
	"favorite_border": 0xe25c,
	"favorite": 0xe25b,
	"mail_outline": 0xe3c4,
	"copy_outlined": 0xef7f,
	"copy": 0xe190,
	"refresh": 0xe514,
	"check_circle_outline": 0xe15a,
	"settings_outlined": 0xf36e,
	"settings": 0xe57f,
	"devices": 0xe1cb,
	"link": 0xe380,
	"key_outlined": 0xf0624,
	"content_paste": 0xe192,
	"arrow_back": 0xe092,
	"calendar_month_outlined": 0xf051f,
	"chevron_left": 0xe15e,
	"chevron_right": 0xe15f,
	"info_outline": 0xe33d,
	"logout": 0xe3b3,
	"add_to_queue": 0xe05f,
	"close": 0xe16a,
	"arrow_downward": 0xe097,
	"check": 0xe156,
	"photo": 0xe4b4,
	"attach_file": 0xe0b1,
	"send": 0xe571,
	"error_outline": 0xe238,
	"settings_backup_restore": 0xe582,
	"add": 0xe047,
	"remove": 0xe516,
	"edit": 0xe21a,
	"delete": 0xe1b9,
	"done": 0xe1f6,
	"person": 0xe491,
	"person_outlined": 0xf27b,
	"people_outlined": 0xf26c,
	"flag_outlined": 0xf07b,
	"lock": 0xe3ae,
	"devices_outlined": 0xefbb,
}


## Resolve a bundled glyph at the requested logical size.
static func create(symbol: String, pixels := 24.0, tint := PawmateColors.INK) -> MaterialIcon:
	var glyph := MaterialIcon.new()
	glyph.text = String.chr(CODEPOINTS.get(symbol, 0xe156))
	glyph.add_theme_font_override("font", PawmateTheme.icon_font())
	glyph.add_theme_font_size_override("font_size", int(pixels))
	glyph.add_theme_color_override("font_color", tint)
	glyph.custom_minimum_size = Vector2(pixels, pixels)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.autowrap_mode = TextServer.AUTOWRAP_OFF
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return glyph
