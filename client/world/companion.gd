## Drive named rigid clay joints from distance actually travelled. A stalled
## character relaxes instead of continuing to run against a wall.
extends RefCounted

var model: Node3D
var joints: Dictionary = {}
var rest: Transform3D
var phase := 0.0
var amount := 0.0
var eyes: Node3D
var eyelids := Basis.IDENTITY
var idle_time := 0.


## Keep imported rest transforms intact so custom GLBs may omit any joint.
func _init(body: CharacterBody3D):
	model = body.get_child(0)
	rest = model.transform
	eyes = model.find_child("Eyes", true, false) as Node3D
	if eyes:
		eyelids = eyes.basis
	idle_time = 1.8 if model.name == "Invitee" else 0.
	for id in ["ArmL", "ArmR", "LegL", "LegR", "Head"]:
		var joint := model.find_child(id, true, false) as Node3D
		if joint:
			joints[id] = [joint, joint.basis]
	if model is GeometryInstance3D:
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mesh in model.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(contact())


## A continuous radial penumbra replaces the tiny moving silhouette in the
## directional shadow map. The foot plane stays still during the walk bob.
func contact() -> MeshInstance3D:
	var shadow := MeshInstance3D.new()
	shadow.name = "FootShadow"
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.31, 1.08)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
void fragment() {
	float distance_to_foot = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.105,0.082,0.06);
	ALPHA = 0.37 * (1.0 - smoothstep(0.2,1.0,distance_to_foot));
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	plane.material = material
	shadow.mesh = plane
	shadow.position.y = .009
	return shadow


## Hip and shoulder pairs oppose each other, with a smaller head counterturn.
func step(distance: float, delta: float, reduced := false):
	idle_time += delta
	var breath := 0. if reduced else sin(idle_time * 2.3) * (1. - amount)
	if eyes:
		var blink := 1. if reduced else smoothstep(.0, .102, absf(fmod(idle_time, 4.7) - 3.2))
		eyes.basis = eyelids.scaled(Vector3(1, .07 + .93 * blink, 1))

	phase = fmod(phase + minf(distance, delta * 3.4) * 3.8, TAU)
	amount = lerpf(amount, clampf(distance / maxf(.0001, delta * 2.6), 0, 1), 1 - exp(-16 * delta))
	var swing := sin(phase) * amount
	var angles := {
		"ArmL": -.51 * swing,
		"ArmR": .51 * swing,
		"LegL": .64 * swing,
		"LegR": -.64 * swing,
		"Head": .095 * swing + .037 * breath
	}
	for id in joints:
		var pair: Array = joints[id]
		pair[0].basis = Basis(Vector3.UP if id == "Head" else Vector3.RIGHT, angles[id]) * pair[1]
	model.position = rest.origin + Vector3.UP * (.047 * absf(swing) + .009 * breath)
	model.basis = Basis(Vector3.BACK, .038 * swing) * rest.basis


## Move artwork toward the shared midpoint without teleporting colliders or
## publishing an artificial position. Step restores every rest basis first.
func pose(
	body: CharacterBody3D, other: CharacterBody3D, action: String, leader: bool, weight: float
):
	var hand := action == "holdHands"
	var offset := body.to_local(other.global_position)
	var direction := atan2(offset.x, offset.z)
	if not hand:
		var separation := .74 if action == "hug" else .87
		model.position += offset.normalized() * (offset.length() - separation) * .5 * weight
		model.rotation.y = lerp_angle(model.rotation.y, direction, weight)
		if joints.has("Head"):
			var head: Node3D = joints.Head[0]
			head.rotate_z((.35 if action == "hug" else .15) * weight)
			head.rotate_x(-.12 * weight)
	for side in [-1, 1]:
		var id := "ArmL" if side < 0 else "ArmR"
		if not joints.has(id) or (hand and leader != (side == 1)):
			continue
		var arm: Node3D = joints[id][0]
		var bend := Basis(Vector3.BACK, side * (.65 if hand else .22))
		if not hand:
			bend = Basis(Vector3.RIGHT, -1.65 if action == "hug" else -.58) * bend
		arm.basis = arm.basis.slerp(bend * joints[id][1], weight)
