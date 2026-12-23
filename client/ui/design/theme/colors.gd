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
const PUZZLE_INK := Color("#303030")
const PUZZLE_PAPER := Color("#f7f3ef")
const PUZZLE_BLUE := Color("#82a3d4")
const PUZZLE_RED := Color("#e76c71")
const PUZZLE_GOLD := Color("#fbc182")
const PUZZLE_LILAC := Color("#d8b7e0")
const PUZZLE_GREEN := Color("#9ecd9a")
const PUZZLE_PURPLE := Color("#c4bbf5")
const PUZZLE_CYAN := Color("#7ed2d5")
const PUZZLE_BROWN := Color("#a98e7c")
const PUZZLE_CREAM := Color("#fff5de")

## Boards retain strong boundary lines when colour differences are lost.
## The first entry is the blank paper tile; the rest echo the Almanac badges.
const REGIONS := [
	PUZZLE_PAPER,
	PUZZLE_GREEN,
	PUZZLE_BLUE,
	PUZZLE_GOLD,
	PUZZLE_RED,
	PUZZLE_LILAC,
	PUZZLE_CYAN,
	PUZZLE_BROWN,
	Color("#fdbc9d"),
	Color("#b9a8ee"),
	Color("#bce4e8"),
	Color("#f2df99"),
	Color("#c1b4b1")
]
const MOSAIC_COLORS := [
	Color("#e55858"),
	Color("#5997e7"),
	Color("#b676cf"),
	Color("#f7f3ef"),
	PUZZLE_GOLD,
	PUZZLE_GREEN
]
## Original light-theme swatches from ShikakuConfig and QueensLevelColorSchemes.
const PATCHES := [
	Color("#f07a80"),
	Color("#81a2d4"),
	Color("#91d0d4"),
	Color("#b7a8e9"),
	Color("#9fcc9b"),
	Color("#a58f7e"),
	Color("#f4ed9a"),
	Color("#9fd7c9"),
	Color("#d8a1c6"),
	Color("#9aa9c9")
]
const KING_REGIONS := [
	Color("#b7a8ea"),
	Color("#fdd3a8"),
	Color("#92d1d5"),
	Color("#d2f2ff"),
	Color("#f39d9d"),
	Color("#a68f7e"),
	Color("#9fcc9b"),
	Color("#e1b9ea"),
	Color("#a8bfe1"),
	Color("#f2d9bb"),
	Color("#fb9e73")
]
const PUZZLE_GRID := Color("#dcd7d4")
const PUZZLE_TILE := Color("#20262f")
const TITLE_COLORS := {
	"shikaku": Color("#f37d82"),
	"arrows": Color("#91abf4"),
	"kings": Color("#d8b7e0"),
	"pipes": Color("#3ed0b3"),
	"snap": Color("#b2a5ff"),
	"atoms": Color("#76cbe2"),
	"mambo": Color("#9ecd9a"),
	"mosaic": Color("#e78bb3")
}
## Dark pigments keep the original pale badges distinct. The board uses
## the same hue at a much lower saturation so clues stay easy to read.
const GAME_DESK := Color("#384f4a")
const GAME_TILES := {
	"shikaku": Color("#823839"),
	"arrows": Color("#304b8a"),
	"kings": Color("#694276"),
	"pipes": Color("#11635c"),
	"snap": Color("#514099"),
	"atoms": Color("#23617e"),
	"mambo": Color("#396345"),
	"mosaic": Color("#873d64")
}
const CHANNEL_EDGE := PUZZLE_INK
const CHANNEL_BED := PUZZLE_PAPER
const WATER_GLINT := Color("#edf7ff")
const BOARD_PREVIEW := Color(PUZZLE_BLUE, .38)


## Keep each board lighter than its surround, including tutorial previews.
static func game_paper(id: String, tint := .22) -> Color:
	return Color.WHITE.lerp(TITLE_COLORS[id], tint)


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
