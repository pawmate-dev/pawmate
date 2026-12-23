// Only the transition band blends. The opaque pass retains depth and shadows.
shader_type spatial;
#define CANOPY_FADE
#include "res://world/clay_surface.gdshaderinc"
