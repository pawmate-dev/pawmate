## Warm porcelain and fruit glazes shared by the island interface.
class_name PawmateColors
extends RefCounted

const PAPER := Color("#fff5de")
const INK := Color("#513d34")
const SOFT_BROWN := Color("#70574a")
const ROSE := Color("#f5aa91")
const PERIOD_RED := Color("#b43d49")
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
