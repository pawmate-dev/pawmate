## Local civil months select a northern season. Hourly forecasts share one
## seed across devices without changing the terrain or placement RNG.
extends Node3D
var drops := CPUParticles3D.new()
var shadows := CPUParticles3D.new()
var flash := DirectionalLight3D.new()
var forecast := ""
## Debug choices never reach the hourly forecast seed or peer state.
var preview_weather := ""
var season := -1
var stamp := ""
var until_check := 0.
var lightning := 0.
var reduced_motion := false
## Visual state never advances the deterministic forecast or the wall clock.
var elapsed := 0.
var wetness := 0.
var rainfall := 0.
var distant := false
var cover := .14
var wind := .44
var visitors = preload("res://world/garden_life.gd").new()
## Keep the same colours and placement on memory-constrained phones.
var economical := false


static func predict(date: Dictionary) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = ((date.year * 13 + date.month) * 32 + date.day) * 24 + date.hour
	var roll := rng.randf()
	if date.month in [12, 1, 2]:
		return "snow" if roll < .34 else "clear"
	if roll < .055:
		return "storm"
	if roll < .27:
		return "sunshower" if roll > .18 and date.hour in range(7, 18) else "rain"
	return "clear"


func _ready():
	var memory := int(OS.get_memory_info().get("physical", 0))
	economical = (
		OS.has_feature("mobile")
		and (memory <= 6 * 1024 * 1024 * 1024 or OS.get_processor_count() <= 4)
	)
	add_child(visitors)
	add_child(flash)
	flash.light_energy = 0
	flash.rotation_degrees = Vector3(-65, 12, 0)
	add_child(drops)
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(12, .1, 16)
	drops.amount = 560
	drops.direction = Vector3.DOWN
	drops.spread = 6
	drops.position.y = 9
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.use_fixed_seed = true
	drops.seed = 202601
	# Matching fixed-seed emitter flattened onto the ground gives every flake
	# a soft contact shadow even on mobile's lower shadow-map resolution.
	shadows.use_fixed_seed = true
	shadows.seed = drops.seed
	shadows.position = Vector3(0, .16, 0)
	shadows.scale = Vector3(1., .001, 1.)
	shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadows.visibility_aabb = AABB(Vector3(-16, -1, -20), Vector3(32, 3, 40))
	var plane := PlaneMesh.new()
	plane.size = Vector2(.20, .20)
	var shadow_material := ShaderMaterial.new()
	shadow_material.shader = preload("res://world/snow_shadow.gdshader")
	plane.material = shadow_material
	shadows.mesh = plane
	add_child(shadows)
	refresh(Time.get_datetime_dict_from_system())


## Swap batches, never physics bodies. The same crowns return in spring.
func refresh(date: Dictionary):
	var override := OS.is_debug_build() and not preview_weather.is_empty()
	var next := floori((int(date.month) % 12) / 3.)
	if override:
		next = 0 if preview_weather == "snow" else 2
	if next != season:
		season = next
		for child in get_parent().get_children():
			if child.has_meta("summer"):
				child.visible = season != 0
			if child.has_meta("foliage"):
				var type = child.get_meta("foliage")
				if type == "bare":
					child.visible = season == 0
				elif type != "pine":
					child.visible = season != 0
				if child.material_override is ShaderMaterial:
					child.material_override.set_shader_parameter(
						"autumn", season == 3 and type != "pine"
					)
					child.material_override.set_shader_parameter("winter", season == 0)
					if child.has_meta("canopy_fade"):
						var fade = child.get_meta("canopy_fade")
						fade.set_shader_parameter("autumn", season == 3 and type != "pine")
						fade.set_shader_parameter("winter", season == 0)
		get_parent().get_node("Snow").set_winter(season == 0)
	forecast = preview_weather if override else predict(date)
	rainfall = {"rain": .73, "storm": 1., "sunshower": .41}.get(forecast, 0.)
	wind = {"rain": .74, "storm": 1.35, "sunshower": .61}.get(forecast, .44)
	cover = {"rain": .78, "storm": 1., "sunshower": .23, "snow": .55}.get(forecast, .17)
	if override:
		wetness = rainfall
	drops.emitting = forecast != "clear"
	drops.visible = drops.emitting
	flash.light_energy = 0
	get_parent().get_node("Snow").snowing = forecast == "snow"
	var snow := forecast == "snow"
	var mesh := SphereMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.radius = .043 if snow else .013
	mesh.height = .086 if snow else .39
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE if snow else Color("#b7dfee")
	if forecast == "sunshower":
		mat.albedo_color = Color("#fff0b8")
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.height = .24
		mesh.radius = .009
	drops.amount = 220 if forecast == "sunshower" else (780 if forecast == "storm" else 480)
	if economical:
		drops.amount = roundi(drops.amount * .55)
	drops.direction = Vector3(wind * .26, -1, -wind * .18)
	drops.particle_flag_align_y = true
	mesh.material = mat
	drops.mesh = mesh
	drops.lifetime = 5. if snow else 1.
	drops.initial_velocity_min = 2. if snow else 11.
	drops.initial_velocity_max = drops.initial_velocity_min * 1.2
	drops.gravity = Vector3(.28, 0, 0)
	# Keep the flattened shadow emitter on the exact same trajectories.
	shadows.amount = drops.amount
	shadows.lifetime = drops.lifetime
	shadows.lifetime_randomness = drops.lifetime_randomness
	shadows.preprocess = drops.preprocess
	shadows.emission_shape = drops.emission_shape
	shadows.emission_box_extents = drops.emission_box_extents
	shadows.direction = drops.direction
	shadows.spread = drops.spread
	shadows.gravity = drops.gravity
	shadows.initial_velocity_min = drops.initial_velocity_min
	shadows.initial_velocity_max = drops.initial_velocity_max
	shadows.speed_scale = drops.speed_scale
	shadows.emitting = snow and drops.emitting
	shadows.visible = snow
	if drops.emitting:
		drops.restart()
		if snow:
			shadows.restart()
	lightning = 9.


## A single gentle pulse, never strobing. Disable flashes for reduced motion.
func _process(delta):
	until_check -= delta
	if until_check <= 0:
		until_check = 3
		var now: Dictionary = get_parent().get_parent().daylight.civil()
		var id := "%d-%d-%d-%d" % [now.year, now.month, now.day, now.hour]
		if stamp != id:
			stamp = id
			refresh(now)
	var room = get_parent().get_parent()
	if room and room.player:
		global_position = room.player.global_position
		drops.visible = (
			drops.emitting
			and not room.editing
			and not room.inside_shop
			and room.zoom > .3
			and (not room.roof or room.roof.visible)
		)
		publish(room, delta)
		drops.speed_scale = 0. if reduced_motion else 1.
		shadows.speed_scale = drops.speed_scale
		shadows.visible = drops.visible and forecast == "snow"
	lightning -= delta
	flash.light_energy = move_toward(flash.light_energy, 0, delta * 1.5)
	if forecast == "storm" and not reduced_motion and lightning <= 0:
		flash.light_energy = .46
		lightning = 19.


## Fade damp paving after rain, and send the same phase to water, shadows
## and plants. On a distant map only the large moving colour masses remain.
func publish(room, delta: float):
	reduced_motion = room.reduced_motion
	var map_view: bool = room.zoom < (.18 if distant else .14)
	if economical:
		map_view = room.zoom < (.27 if distant else .21)
	if map_view != distant:
		distant = map_view
		for group in get_parent().get_children():
			if group.has_meta("far_mesh"):
				group.material_override.next_pass = (
					null if distant else group.get_meta("canopy_fade")
				)
				group.multimesh.mesh = group.get_meta("far_mesh" if distant else "near_mesh")
	if not reduced_motion:
		elapsed += delta
	visitors.update_visitors(room, self)
	wetness = move_toward(wetness, rainfall, delta * (.24 if rainfall > wetness else .019))
	var light = room.daylight
	var ocean = get_parent().get_node("Ocean")
	RenderingServer.global_shader_parameter_set(
		"island_weather", Vector4(elapsed, wind, rainfall, cover)
	)
	RenderingServer.global_shader_parameter_set(
		"island_light",
		Vector4(light.brightness, light.sun.global_basis.z.x, wetness, ocean.position.y)
	)
	light.sun.light_energy = light.direct * (1. - .56 * smoothstep(.3, 1., cover))
	light.sky.environment.ambient_light_color = light.skylight.lerp(
		Color("#94b2cd"), .44 * cover * light.brightness
	)
