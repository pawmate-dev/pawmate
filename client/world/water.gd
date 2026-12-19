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


func refresh():
	position.y = tide(Time.get_unix_time_from_system())


## Rings run from the turf lip out across shallow water to the horizon.
## Tessellate the visible shore more densely than distant water.
func build(center: Vector3, radii: PackedFloat32Array, lake := false):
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
			var distance := row * .4 + maxf(0, row - 36) * maxf(0, row - 36) * .65
			if lake:
				distance = radii[i] * row / strips
			var bed := -.08 - distance * .38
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
		var timer := Timer.new()
		timer.wait_time = 5
		timer.timeout.connect(refresh)
		add_child(timer)
		timer.autostart = true
