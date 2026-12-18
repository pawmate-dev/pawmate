## Port of Flutter `RecoveryCodeNote`.
class_name RecoveryCodeNote
extends HanddrawnCard

var code := ""
var on_copy: Callable


## Builds the sun-paper recovery note with title, help, bold monospace code and right-aligned copy action.
func _init(recovery_code: String, copy_action: Callable = Callable(), loc: AppLocalizations = null):
	super(PawmateColors.SUN_PAPER)
	code = recovery_code
	on_copy = copy_action
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	var title := Label.new()
	title.text = loc.t("recoveryCodeTitle") if loc else ""
	title.add_theme_font_override("font", PawmateTheme.font(700))
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", PawmateColors.INK)
	title.set_meta("l10n_key", "recoveryCodeTitle")
	column.add_child(title)
	_gap(column, 6)
	var help := Label.new()
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", PawmateColors.SOFT_BROWN)
	help.add_theme_constant_override("line_spacing", 2)
	help.text = loc.t("recoveryCodeHelp") if loc else ""
	column.add_child(help)
	_gap(column, 12)
	var code_label := Label.new()
	code_label.text = recovery_code
	code_label.add_theme_font_override("font", _mono_bold())
	code_label.add_theme_font_size_override("font_size", 15)
	code_label.add_theme_color_override("font_color", PawmateColors.INK)
	column.add_child(code_label)
	_gap(column, 8)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	var copy := PawmateTextButton.new(
		"",
		func():
			DisplayServer.clipboard_set(code)
			if on_copy.is_valid():
				on_copy.call(),
		"copy_outlined"
	)
	if loc:
		copy.set_label(loc.t("copyCode"))
	row.add_child(copy)


## Creates a bold monospace font for recovery codes.
static func _mono_bold() -> FontVariation:
	var base := SystemFont.new()
	base.font_names = PackedStringArray(["monospace", "DejaVu Sans Mono", "Noto Sans Mono"])
	var variation := FontVariation.new()
	variation.base_font = base
	variation.variation_embolden = 0.6
	return variation


## Adds a fixed vertical spacer matching Flutter `SizedBox(height: ...)`.
static func _gap(parent: Node, height: float):
	var node := Control.new()
	node.custom_minimum_size.y = height
	parent.add_child(node)
