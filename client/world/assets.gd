# Safe loader for user-supplied custom room GLB assets.
#
# Validates size, SHA-256, GLB 2.0 header/chunks and JSON manifest
# constraints before handing bytes to GLTFDocument. External URI
# references are rejected so a custom room can never read local files
# or trigger network requests.
extends RefCounted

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
	if end > bytes.size() or bytes.decode_u32(16) != 0x4e4f534a:
		return null
	var manifest = JSON.parse_string(bytes.slice(20, end).get_string_from_utf8())
	if not manifest is Dictionary or manifest.get("nodes", []).size() > 4096:
		return null
	for collection in ["buffers", "images"]:
		for resource in manifest.get(collection, []):
			if not resource is Dictionary or resource.has("uri"):
				return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_buffer(bytes, "", state) != OK:
		return null
	return document.generate_scene(state)
