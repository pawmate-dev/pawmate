## Local summer visitors share the weather clock. Keep them in world space
## even though their owner follows the player to centre precipitation.
extends Node3D

const Paint = preload("res://world/sculpt.gd")
var butterfly := Node3D.new()
var lights := MultiMeshInstance3D.new()


## Two independently hinged wings and one batched group of cold lights.
## Unshaded geometry avoids extra light passes on the surrounding foliage.
func _ready():
	top_level = true
	add_child(butterfly)
	for side in [-1., 1.]:
		var wing := Paint.new()
		wing.oval(Vector3(.059 * side, 0, .027), Vector3(.065, .009, .052), Color("#f9c258"), 6)
		wing.oval(Vector3(.04 * side, 0, -.039), Vector3(.042, .007, .036), Color("#fff3ca"), 6)
		wing.bake(butterfly).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#f3ff99")
	var point := SphereMesh.new()
	point.radial_segments = 6
	point.rings = 3
	point.material = glow
	lights.multimesh = MultiMesh.new()
	lights.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	lights.multimesh.mesh = point
	lights.multimesh.instance_count = 7
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lights)
	hide()


## Fly a looping path outside the entry. Individual fireflies pulse slowly
## with different phases. A frozen phase also provides the reduced motion pose.
func update_visitors(room, climate):
	visible = (
		climate.season in [1, 2]
		and climate.forecast == "clear"
		and room.zoom > .48
		and not room.editing
		and room.focus.distance_to(Vector3(0, 0, 7)) < 22.
		and (not room.roof or room.roof.visible)
	)
	if not visible:
		return
	var t: float = climate.elapsed
	butterfly.visible = room.daylight.brightness > .6
	lights.visible = room.daylight.brightness < .3 and climate.season == 2
	if butterfly.visible:
		butterfly.position = Vector3(
			5.2 * cos(.32 * t + .85), .78 + .29 * sin(2.6 * t), 7. + 1.55 * sin(.64 * t)
		)
		butterfly.rotation.y = atan2(-5.2 * sin(.32 * t + .85), 3.1 * cos(.64 * t))
		butterfly.rotation.z = .18 * sin(.8 * t)
		butterfly.get_child(0).rotation.z = -.41 - .73 * sin(28. * t)
		butterfly.get_child(1).rotation.z = -butterfly.get_child(0).rotation.z
	if lights.visible:
		for i in lights.multimesh.instance_count:
			var phase := t * .78 + i * 2.4
			var p := Vector3(
				(3.1 + .9 * sin(phase)) * (-1 if i % 2 else 1),
				.57 + .26 * cos(phase * 1.74),
				5.8 + i * .66 + cos(.53 * phase)
			)
			var size := .009 + .06 * pow(.5 + .5 * sin(phase * 2.3), 2)
			lights.multimesh.set_instance_transform(
				i, Transform3D(Basis.from_scale(Vector3.ONE * size), p)
			)
