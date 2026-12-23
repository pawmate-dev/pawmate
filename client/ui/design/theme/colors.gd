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
const PAPER := Color("#fff5de")
const INK := Color("#513d34")
const SOFT_BROWN := Color("#70574a")
const ROSE := Color("#f5aa91")
const LAVENDER := Color("#779d90")
const MINT := Color("#a9c99b")
const SUN := Color("#f6d58b")
const SKY := Color("#94d2cd")
const ERROR := Color("#a13932")
const CARD := Color("#fffcf2")
const ROSE_PAPER := Color("#ffd7c6")
const LAVENDER_PAPER := Color("#dcebd8")

# One-off page card tints used by the Flutter pairing/chat pages.
const INVITE_PAPER := Color("#dbf1eb")
const ERROR_PAPER := Color("#ffe9e4")
const SUN_PAPER := Color("#fff3cf")
const MINT_PAPER := Color("#d5efdf")

const SHADOW := Color("#68473026")
const WELL := Color("#f2e6d2")
const FOCUS := Color("#407465")

const PRIMARY := ROSE
const ISLAND_PAPER := PAPER
const ISLAND_INK := INK
const ISLAND_ACCENT := PRIMARY
const PUZZLE_INK := Color("#19202e")
const PUZZLE_PAPER := Color("#e5edf3")
const PUZZLE_BLUE := Color("#87a7d1")
const PUZZLE_RED := Color("#ed7776")
const PUZZLE_GOLD := Color("#ffc384")
const PUZZLE_LILAC := Color("#d7b3de")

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


## Rounded, matte relief with a darker lower lip and diffuse contact shadow.
## Inset wells reverse the direction of the shaded edge.
static func surface(fill: Color, radius := 21, depth := 4, inset := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.corner_detail = 12
	box.border_color = fill.lerp(INK, .15)
	if inset:
		box.border_width_top = depth
	else:
		box.border_width_bottom = depth
		box.shadow_color = SHADOW
		box.shadow_offset = Vector2(0, depth * .64)
		box.shadow_size = depth + 1 if depth > 0 else 0
	box.set_content_margin_all(0)
	return box


## Keep a visible contrast ring for keyboard navigation.
static func focus_ring(radius := 18) -> StyleBoxFlat:
	var box := surface(Color.TRANSPARENT, radius, 0)
	box.border_color = FOCUS
	box.set_border_width_all(2)
	return box
