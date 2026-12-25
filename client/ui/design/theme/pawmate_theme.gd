## Material theme port of Flutter `buildPawmateTheme`, including Roboto and
## bundled Material icon fonts so text metrics match the Flutter reference.
class_name PawmateTheme
extends RefCounted

static var _fonts: Dictionary = {}
static var _cjk_font: FontFile
static var _icon_font: FontFile


## Bundled LXGW WenKai gives Chinese copy a warm handwritten reading voice;
## the system list stays as a final fallback for rare symbols and emoji.
static func _cjk_fallback() -> FontFile:
	if _cjk_font == null:
		_cjk_font = load("res://assets/fonts/LXGWWenKai-Regular.ttf")
		var fallback := SystemFont.new()
		fallback.font_names = PackedStringArray(
			[
				"Noto Sans CJK SC",
				"Noto Sans SC",
				"PingFang SC",
				"Microsoft YaHei",
				"WenQuanYi Micro Hei",
				"Droid Sans Fallback",
				"sans-serif",
			]
		)
		_cjk_font.fallbacks = [fallback]
	return _cjk_font


## Caches Roboto + emboldened LXGW WenKai fallback FontVariations so medium/bold Chinese text keeps its weight.
static func font(weight := 400) -> Font:
	var key := "bold" if weight >= 600 else ("medium" if weight >= 500 else "regular")
	if not _fonts.has(key):
		var font_file: FontFile = load("res://assets/fonts/Roboto-Regular.ttf")
		var cjk := _cjk_fallback()
		var embolden := 0.0
		if key == "bold":
			embolden = 0.62
		elif key == "medium":
			embolden = 0.3
		var cjk_variation := FontVariation.new()
		cjk_variation.base_font = cjk
		cjk_variation.variation_embolden = embolden
		font_file.fallbacks = [cjk_variation]
		var variation := FontVariation.new()
		variation.base_font = font_file
		variation.variation_embolden = embolden
		_fonts[key] = variation
	return _fonts[key]


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
static func icon_font() -> FontFile:
	if _icon_font == null:
		_icon_font = load("res://assets/fonts/MaterialIcons-Regular.otf")
	return _icon_font


## Implements the ported Flutter behavior for this widget/helper with matching geometry and state rules.
static func _flat(
	color: Color, border_color: Color, border_width: int, radius := 14
) -> StyleBoxFlat:
	if color == Color.TRANSPARENT:
		return PawmateColors.focus_ring(radius)
	var box := PawmateColors.surface(color, radius, 3)
	if border_color == PawmateColors.LAVENDER:
		box.border_color = PawmateColors.FOCUS
		box.set_border_width_all(border_width)
	box.set_content_margin_all(12)
	return box


## Builds the Material-like theme with Roboto fallback, ink text/caret, card input borders and 14px default body size.
static func build_theme() -> Theme:
	var result := Theme.new()
	result.default_font = font(400)
	result.default_font_size = 14
	for type_name in ["Label", "Button", "LineEdit", "TextEdit", "RichTextLabel"]:
		result.set_color("font_color", type_name, PawmateColors.INK)
		result.set_color("font_pressed_color", type_name, PawmateColors.INK)
		result.set_color("font_hover_color", type_name, PawmateColors.INK)
		result.set_color("font_focus_color", type_name, PawmateColors.INK)
		result.set_color(
			"font_placeholder_color", type_name, Color(PawmateColors.SOFT_BROWN, 0.667)
		)
		result.set_color("caret_color", type_name, PawmateColors.INK)
	# Flutter OutlineInputBorder: 14 radius, 2px ink; focus lavender 3px.
	result.set_stylebox("normal", "LineEdit", _flat(PawmateColors.CARD, PawmateColors.INK, 2))
	result.set_stylebox("focus", "LineEdit", _flat(PawmateColors.CARD, PawmateColors.LAVENDER, 3))
	result.set_stylebox("read_only", "LineEdit", _flat(PawmateColors.CARD, PawmateColors.INK, 2))
	result.set_stylebox("normal", "TextEdit", _flat(PawmateColors.CARD, PawmateColors.INK, 2))
	result.set_stylebox("focus", "TextEdit", _flat(PawmateColors.CARD, PawmateColors.LAVENDER, 3))
	result.set_stylebox("normal", "Button", _flat(PawmateColors.ROSE_PAPER, PawmateColors.INK, 2))
	result.set_stylebox("hover", "Button", _flat(PawmateColors.ROSE_PAPER, PawmateColors.INK, 2))
	result.set_stylebox("pressed", "Button", _flat(PawmateColors.ROSE, PawmateColors.INK, 2))
	result.set_stylebox("focus", "Button", _flat(Color.TRANSPARENT, PawmateColors.INK, 2))
	result.set_stylebox(
		"disabled",
		"Button",
		_flat(Color(PawmateColors.SOFT_BROWN, 0.25), PawmateColors.SOFT_BROWN, 2)
	)
	result.set_stylebox("normal", "Label", StyleBoxEmpty.new())
	result.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	result.set_stylebox("focus", "RichTextLabel", StyleBoxEmpty.new())
	result.set_font("normal_font", "Button", font(500))
	result.set_font("hover_font", "Button", font(500))
	result.set_font("pressed_font", "Button", font(500))
	result.set_font("focus_font", "Button", font(500))
	result.set_font("disabled_font", "Button", font(500))
	return result


## Long tokens must not set a popup's minimum width. Wrap at glyph boundaries
## without inserting whitespace into the selectable, literal value.
static func technical_value(value: String, typeface: Font, pixels: int) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = false
	label.text = value
	label.fit_content = true
	label.scroll_active = false
	label.selection_enabled = true
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_font_override("normal_font", typeface)
	label.add_theme_font_size_override("normal_font_size", pixels)
	label.add_theme_color_override("default_color", PawmateColors.INK)
	return label
