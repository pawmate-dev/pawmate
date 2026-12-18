## Minimal built-in room used when the Blender-generated `home.glb` is absent
## (for example in a fresh checkout or headless CI). It keeps the same node
## contract as the real asset: Foundation, Inviter, Invitee and optional COL_*.
class_name FallbackHome
extends RefCounted


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


static func _character(root: Node3D, node_name: String, at: Vector3, tint: Color):
	var body := Node3D.new()
	body.name = node_name
	body.position = at
	root.add_child(body)
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.2
	capsule.height = 0.8
	mesh.mesh = capsule
	mesh.position.y = 0.4
	mesh.material_override = _material(tint)
	body.add_child(mesh)
	return body


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "FallbackHome"
	var foundation := MeshInstance3D.new()
	foundation.name = "Foundation"
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(5.2, 0.2, 5.2)
	foundation.mesh = floor_mesh
	foundation.position = Vector3(0, -0.1, 0)
	foundation.material_override = _material(Color("#f0d8b0"))
	root.add_child(foundation)
	var wall := MeshInstance3D.new()
	wall.name = "COL_WallBack"
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(5.0, 1.6, 0.16)
	wall.mesh = wall_mesh
	wall.position = Vector3(0, 0.8, -2.4)
	wall.material_override = _material(Color("#fff8e7"))
	root.add_child(wall)
	_character(root, "Inviter", Vector3(-0.8, 0, -0.3), Color("#e98b8b"))
	_character(root, "Invitee", Vector3(0.8, 0, -0.3), Color("#9dc6d8"))
	return root
