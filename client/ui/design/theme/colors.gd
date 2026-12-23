## Natural pigments and semantic surfaces for the island, games and reading.
class_name PawmateColors
extends RefCounted

const PORCELAIN := Color("#fffcf5")
const LINEN := Color("#f6f1e7")
const SEA_GLASS := Color("#8bcfc7")
const DEEP_WATER := Color("#438b9d")
const MOSS := Color("#628c72")
const WOOD := Color("#c9a27c")
const TERRACOTTA := Color("#c88170")
const SUNLIGHT := Color("#ffe2a8")
const BORDER := Color("#d9d3c5")
const HAIR := Color("#493b39")
const SKIN := Color("#ffdfba")
const INK := Color("#35463f")
const SOFT_BROWN := Color("#58655d")
const PAPER := LINEN
const CARD := PORCELAIN
const PRIMARY := SEA_GLASS
const ISLAND_PAPER := PAPER
const ISLAND_INK := INK
const ISLAND_ACCENT := PRIMARY
const ROSE := Color("#efa992")
const LAVENDER := MOSS
const MINT := Color("#aed0ad")
const SUN := SUNLIGHT
const SKY := SEA_GLASS
const ERROR := Color("#a13932")
const ROSE_PAPER := Color("#f6dfce")
const LAVENDER_PAPER := Color("#e2ece1")
const INVITE_PAPER := Color("#dbf1eb")
const ERROR_PAPER := Color("#ffe9e4")
const SUN_PAPER := Color("#fff3cf")
const MINT_PAPER := Color("#d5efdf")
const SHADOW := Color("#42666b24")
const WELL := Color("#ede8dc")
const FOCUS := Color("#286357")

## Boards retain strong boundary lines when colour differences are lost.
const REGIONS := [
	WELL,
	Color("#bad4ae"),
	Color("#a0d0cf"),
	Color("#f2d598"),
	Color("#eaa793"),
	Color("#c4b6d8"),
	Color("#aac0d8"),
	Color("#e4bd9e"),
	Color("#c9d5a1"),
	Color("#d4a9a8")
]
const CHANNEL_EDGE := Color("#816d58")
const CHANNEL_BED := Color("#ead9bd")
const WATER_GLINT := Color("#d5f0e8")
const BOARD_PREVIEW := Color(MINT, .5)


## Flat printed outlines. Keep the legacy depth argument for callers
## choosing a borderless surface. The focus ring remains independent.
static func surface(fill: Color, radius := 14, depth := 2, inset := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(mini(radius, 7))
	box.border_color = fill.lerp(INK, .32 if inset else .16)
	box.set_border_width_all(int(depth > 0))
	box.set_content_margin_all(0)
	return box


## Keep a visible contrast ring for keyboard navigation.
static func focus_ring(radius := 18) -> StyleBoxFlat:
	var box := surface(Color.TRANSPARENT, radius, 0)
	box.border_color = FOCUS
	box.set_border_width_all(2)
	return box
