# Safe loader for user-supplied custom room GLB assets.
#
# Validates size, SHA-256, GLB 2.0 header/chunks and JSON manifest
# constraints before handing bytes to GLTFDocument. External URI
# references are rejected so a custom room can never read local files
# or trigger network requests.
extends RefCounted
const PAINT_SHADER = preload("res://world/clay.gdshader")

const API = preload("res://core/api.gd")


# Custom rooms are embedded GLB 2.0 only. Never resolve filesystem references.
## Verifies and instantiates a GLB. Returns null instead of throwing
## on malformed input. Bounds: 32 MiB, <=4096 nodes, embedded resources
## only (every buffer/image must omit `uri`).
static func decode(bytes: PackedByteArray, expected: String) -> Node3D:
	if bytes.size() < 20 or bytes.size() > 33554432 or API.digest(bytes) != expected:
		return null
	if (
		bytes.decode_u32(0) != 0x46546c67
		or bytes.decode_u32(4) != 2
		or bytes.decode_u32(8) != bytes.size()
	):
		return null
	var end := 20 + bytes.decode_u32(12)
	if end > bytes.size() or end % 4 != 0 or bytes.decode_u32(16) != 0x4e4f534a:
		return null
	# A binary GLB kit permits just one embedded BIN chunk after the JSON.
	if (
		end != bytes.size()
		and (
			end + 8 > bytes.size()
			or bytes.decode_u32(end + 4) != 0x004e4942
			or bytes.decode_u32(end) % 4 != 0
			or end + 8 + bytes.decode_u32(end) != bytes.size()
		)
	):
		return null
	var manifest = JSON.parse_string(bytes.slice(20, end).get_string_from_utf8())
	if (
		not manifest is Dictionary
		or not manifest.get("nodes") is Array
		or manifest.nodes.size() > 4096
	):
		return null
	for collection in ["buffers", "images"]:
		if not manifest.get(collection, []) is Array:
			return null
		for resource in manifest.get(collection, []):
			if not resource is Dictionary or resource.has("uri"):
				return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_buffer(bytes, "", state) != OK:
		return null
	var scene := document.generate_scene(state) as Node3D
	if scene:
		apply_pigment(scene)
	return scene


## Runtime GLTFDocument keeps COLOR_0 data but may leave its material switch
## disabled. glTF vertex colors are already linear. Respect textured props.
static func apply_pigment(scene: Node3D):
	var clay := ShaderMaterial.new()
	clay.shader = PAINT_SHADER
	for obj in scene.find_children("*", "MeshInstance3D", true, false):
		if not obj.mesh:
			continue
		for i in obj.mesh.get_surface_count():
			var mat := obj.get_active_material(i) as StandardMaterial3D
			if mat and obj.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				mat.vertex_color_use_as_albedo = true
				mat.vertex_color_is_srgb = false
				if mat.resource_name == "Matte clay" and not mat.albedo_texture:
					obj.mesh.surface_set_material(i, clay)


## Bundled assets and self-hosted assets use the same bounded part vocabulary.
## Only the local build archive is opened as ZIP, never a server-provided ZIP.
const PARTS = [
	"bare",
	"world",
	"Inviter",
	"Invitee",
	"oak",
	"maple",
	"pine",
	"stone",
	"daisy",
	"marigold",
	"aster",
	"poppy",
	"pot",
	"sofa",
	"bed",
	"art",
	"table"
]


static func bundled() -> Node3D:
	if not OS.is_debug_build():
		return null
	var path := "res://debug_clay.paw"
	if OS.has_feature("editor"):
		path = (
			ProjectSettings.globalize_path("res://").path_join("../build/clay.zip").simplify_path()
		)
	var zip := ZIPReader.new()
	if not FileAccess.file_exists(path) or zip.open(path) != OK:
		return null
	var index := catalog(zip.read_file("manifest.json"))
	var kit := assemble(
		index, func(id, _hash): return zip.read_file("world.pwi" if id == "world" else id + ".glb")
	)
	zip.close()
	return kit


## An empty dictionary means legacy GLB or an invalid manifest. Never allow
## unvalidated strings to reach cache paths or authenticated endpoints.
static func catalog(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > 4096 or bytes[0] != 123:
		return {}
	var parsed = JSON.parse_string(bytes.get_string_from_utf8())
	if not parsed is Dictionary:
		return {}
	for id in parsed:
		var sha = parsed[id]
		if (
			id not in PARTS
			or not sha is String
			or sha.length() != 64
			or not sha.is_valid_hex_number(false)
			or sha.begins_with("-")
			or sha.begins_with("+")
		):
			return {}
	return parsed


## Preserve authored transforms under each named wrapper. Do not install
## partial results if one file is malformed or has a mismatched digest.
static func assemble(index: Dictionary, read: Callable) -> Node3D:
	if index.is_empty():
		return null
	var kit := Node3D.new()
	kit.name = "PawmateKit"
	var total := 0
	for id in index:
		var bytes = read.call(id, index[id])
		if bytes is PackedByteArray:
			total += bytes.size()
		if id == "world":
			var terrain := preload("res://world/terrain.gd").new()
			if (
				not bytes is PackedByteArray
				or total > 33554432
				or API.digest(bytes) != index[id]
				or not terrain.read(bytes)
			):
				kit.free()
				return null
			kit.set_meta("terrain", terrain)
			continue
		var part := (
			decode(bytes, index[id]) if bytes is PackedByteArray and total <= 33554432 else null
		)
		if not part:
			kit.free()
			return null
		# The slot is validated by catalog(). Only the bundled paint shader
		# takes a finish tag. Preserve imported textures and legacy materials.
		var finish: int = (
			{"table": 1, "bed": 2, "sofa": 2, "pot": 3, "Inviter": 4, "Invitee": 4, "stone": 5}
			. get(id, 0)
		)
		if finish:
			for mesh in part.find_children("*", "MeshInstance3D", true, false):
				if mesh.mesh and mesh.mesh.get_surface_count():
					var mat = mesh.get_active_material(0)
					if mat is ShaderMaterial and mat.shader == PAINT_SHADER:
						mat.set_shader_parameter("finish_slot", finish)
		part.name = id
		kit.add_child(part)
	return kit


## Decode cached catalogs synchronously so offline startup never waits on HTTP.
static func cached(bytes: PackedByteArray, digest: String, vault) -> Node3D:
	var index := catalog(bytes)
	if index.is_empty():
		return decode(bytes, digest)
	if API.digest(bytes) != digest:
		return null
	return assemble(index, func(_id, sha): return vault.read("user://model-" + sha + ".paw"))
