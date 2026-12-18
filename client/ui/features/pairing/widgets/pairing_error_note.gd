## Port of Flutter `PairingErrorNote`.
class_name PairingErrorNote
extends HanddrawnCard


## Builds the soft-red error card with info icon and wrapped ink message matching Flutter PairingErrorNote.
func _init(message: String):
	super(PawmateColors.ERROR_PAPER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(row)
	var icon := MaterialIcon.create("info_outline", 24.0, PawmateColors.ERROR)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_constant_override("line_spacing", 2)
	label.add_theme_color_override("font_color", PawmateColors.INK)
	row.add_child(label)
