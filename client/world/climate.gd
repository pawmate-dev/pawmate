## Local civil months select a northern season. Hourly forecasts share one
## seed across devices without changing the terrain or placement RNG.
extends Node3D
var drops := CPUParticles3D.new()
var flash := DirectionalLight3D.new()
var forecast := ""
var season := -1
var stamp := ""
var until_check := 0.
var lightning := 0.
var reduced_motion := false


static func predict(date: Dictionary) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = ((date.year * 13 + date.month) * 32 + date.day) * 24 + date.hour
	var roll := rng.randf()
	if date.month in [12, 1, 2]:
		return "snow" if roll < .34 else "clear"
	return "storm" if roll < .055 else ("rain" if roll < .27 else "clear")


func _ready():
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
	refresh(Time.get_datetime_dict_from_system())


## Swap batches, never physics bodies. The same crowns return in spring.
func refresh(date: Dictionary):
	var next := floori((int(date.month) % 12) / 3.)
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
			if child.name in ["Highlands", "Islet"]:
				child.mesh.surface_get_material(0).albedo_color = (
					Color("#b3bfd0") if season == 0 else Color.WHITE
				)
				if child.name == "Highlands":
					child.mesh.surface_get_material(0).vertex_color_use_as_albedo = season != 0
				elif season != 0:
					child.mesh.surface_get_material(0).albedo_color = PawmateColors.MINT
	forecast = predict(date)
	drops.emitting = forecast != "clear"
	var snow := forecast == "snow"
	var mesh := SphereMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.radius = .043 if snow else .013
	mesh.height = .086 if snow else .39
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE if snow else Color("#b7dfee")
	mesh.material = mat
	drops.mesh = mesh
	drops.lifetime = 5. if snow else 1.
	drops.initial_velocity_min = 2. if snow else 11.
	drops.initial_velocity_max = drops.initial_velocity_min * 1.2
	drops.gravity = Vector3(.28, 0, 0)
	lightning = 9.


## A single gentle pulse, never strobing. Disable flashes for reduced motion.
func _process(delta):
	until_check -= delta
	if until_check <= 0:
		until_check = 3
		var now := Time.get_datetime_dict_from_system()
		var id := "%d-%d-%d-%d" % [now.year, now.month, now.day, now.hour]
		if stamp != id:
			stamp = id
			refresh(now)
	var room = get_parent().get_parent()
	if room and room.player:
		global_position = room.player.global_position
		drops.visible = not room.editing and room.zoom > .3 and (not room.roof or room.roof.visible)
		reduced_motion = room.reduced_motion
	lightning -= delta
	flash.light_energy = move_toward(flash.light_energy, 0, delta * 1.5)
	if forecast == "storm" and not reduced_motion and lightning <= 0:
		flash.light_energy = .46
		lightning = 19.
