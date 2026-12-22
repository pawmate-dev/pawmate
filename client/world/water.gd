## A strip mesh follows the beach contour. Its inner vertices intersect the
## sloping beach so tide changes expose real sand without scaling the island.
extends MeshInstance3D

const EPOCH := 947182440.0  # January 2000 new moon, UTC
const WATER = preload("res://world/water.gdshader")


## Dominant lunar and solar constituents in degrees/hour (NOAA harmonic
## constituents). Amplitudes and phase are local to this fictional island.
## UTC gives both players the same tide even across different time zones.
static func tide(unix_seconds: float) -> float:
	var hours := (unix_seconds - EPOCH) / 3600.0
	return (
		-.66
		+ .175 * cos(deg_to_rad(28.984104 * hours))
		+ .085 * cos(deg_to_rad(30. * hours))
		+ .036 * cos(deg_to_rad(15.041069 * hours))
		+ .024 * cos(deg_to_rad(13.943035 * hours))
	)


func refresh(instant: float = Time.get_unix_time_from_system()):
	position.y = tide(instant)


## Rings run from the turf lip out across shallow water to the horizon.
## Tessellate the visible shore more densely than distant water.
func build(center: Vector3, radii: PackedFloat32Array, terrain, lake := false):
	var material := ShaderMaterial.new()
	material.shader = WATER
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var count := radii.size()
	var strips := 32 if lake else 56
	for row in strips + 1:
		for i in count:
			var direction := Vector3(cos(TAU * i / count), 0, sin(TAU * i / count))
			var distance := row * .4 + maxf(0, row - 36) * maxf(0, row - 36) * 6.5
			if lake:
				distance = radii[i] * row / strips
			var bed: float = terrain.seabed(i, distance, lake)
			surface.set_uv(Vector2(bed, distance))
			surface.set_normal(Vector3.UP)
			surface.add_vertex(center + direction * (radii[i] + (-distance if lake else distance)))
			if row > 0:
				var a := (row - 1) * count + i
				var b := (row - 1) * count + (i + 1) % count
				for index in (
					[a, b, b + count, a, b + count, a + count]
					if lake
					else [a, a + count, b + count, a, b + count, b]
				):
					surface.add_index(index)
	mesh = surface.commit()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lake:
		material.set_shader_parameter("swell", .3)
		material.set_shader_parameter("deep", Color("#39979b"))
		position.y = -.46
	else:
		refresh()


## A 128 px projection of quay, piles and beacon. Rebuild on edits only.
## Painted echoes remain clipped to the southern bay and cost one lookup.
func reflect_landing(plan: Dictionary, terrain):
	if not is_equal_approx(terrain.coast[terrain.SLICES / 4] + terrain.CENTER.z, 15.):
		return
	var chart := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for x in range(-8, 8):
		if not plan.has("%d,7,f" % x):
			chart.fill_rect(Rect2i(64 + x * 8, 31, 8, 7), Color("#43666d9a"))
		if x >= -3 and x <= 3 and not plan.has("%d,8,f" % x):
			chart.fill_rect(Rect2i(64 + x * 8, 39, 8, 5), Color("#284f599f"))
	if not plan.has("-2,9,f"):
		for j in 5:
			chart.fill_rect(
				Rect2i(48, 47 + j * 3, 7, 3),
				Color("#d2e1ca9a") if j % 2 == 0 else Color("#c36f58b8")
			)
	for id in plan:
		if plan[id] != "dock":
			continue
		var fields = id.split(",")
		var x := int(fields[0])
		var z := int(fields[1])
		if x >= -8 and x < 8 and z >= 4 and z < 19:
			chart.fill_rect(Rect2i(64 + x * 8, 8 * z - 30, 9, 10), Color("#446465b8"))
	var mat = mesh.surface_get_material(0)
	mat.set_shader_parameter("harbor", ImageTexture.create_from_image(chart))
	mat.set_shader_parameter("landing", true)
