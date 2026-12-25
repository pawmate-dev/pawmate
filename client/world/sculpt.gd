## Batch the island's flat-shaded, vertex-painted primitives into one mesh per
## independently moving part. No image textures or per-flower draw calls.
extends RefCounted

var surface := SurfaceTool.new()
var count := 0
## UV2 stores a surface class without splitting a batch into draw calls.
enum Finish { PLAIN, TIMBER, PAVING, LINEN, METAL, LAMP, SHORE, GRASS, DRIP }
var finish := Finish.PLAIN
static var paint: ShaderMaterial


## SurfaceTool colours already contain display RGB. Only imported glTF
## colours need the shader's linear-to-display conversion.
static func material() -> ShaderMaterial:
	if not paint:
		paint = ShaderMaterial.new()
		paint.shader = preload("res://world/clay.gdshader")
		paint.set_shader_parameter("linear_paint", false)
	return paint


func _init():
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


## Godot front faces wind clockwise. Supply explicit normals for crisp facets.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color):
	var normal := (c - a).cross(b - a).normalized()
	surface.set_uv2(Vector2(finish, 0))
	surface.set_color(color)
	surface.set_normal(normal)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
	count += 1


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color):
	tri(a, b, c, color)
	tri(a, c, d, color)


func box(p: Vector3, size: Vector3, color: Color):
	var r := size * .5
	var x := Vector3.RIGHT * r.x
	var z := Vector3.BACK * r.z
	var y := Vector3.UP * r.y
	var corners := [p - x - z, p + x - z, p + x + z, p - x + z]
	quad(corners[0] + y, corners[1] + y, corners[2] + y, corners[3] + y, color)
	quad(corners[3] - y, corners[2] - y, corners[1] - y, corners[0] - y, color)
	for i in 4:
		var j := (i + 1) % 4
		quad(corners[i] - y, corners[j] - y, corners[j] + y, corners[i] + y, color)


## Alternating ring offsets keep tree crowns faceted even at low tessellation.
func oval(p: Vector3, r: Vector3, color: Color, n := 8):
	var last := []
	for k in 4:
		var ring := []
		var lat := (k - 1.5) * .72
		for i in n:
			var a := TAU * (i + .32 * (k % 2)) / n
			ring.append(p + r * Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat)))
		for i in n:
			var j := (i + 1) % n
			if k == 0:
				tri(p - Vector3.UP * r.y, ring[j], ring[i], color)
			else:
				quad(last[i], last[j], ring[j], ring[i], color)
			if k == 3:
				tri(p + Vector3.UP * r.y, ring[i], ring[j], color)
		last = ring


## Keep static collision independent of visibility, including cutaway walls.
static func block(root: Node3D, p: Vector3, size: Vector3):
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.position = p
	body.add_child(collider)
	root.add_child(body)


func bake(root: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if count:
		surface.set_material(material())
		node.mesh = surface.commit()
	root.add_child(node)
	return node
