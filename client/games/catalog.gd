## The optional local export contains only PNG sprites and JSON chunks.
## Never load scripts or objects from it. A checkout without the supplied
## data keeps the native seeded generators and vector badges.
extends RefCounted
const PACK = "res://demo_games.paw"
static var archive: ZIPReader
static var textures := {}
static var counts := {}
static var attempted := false
static var last_chunk := ""
static var records: Array = []


static func available() -> bool:
	if not attempted:
		attempted = true
		if FileAccess.file_exists(PACK):
			var reader := ZIPReader.new()
			if reader.open(PACK) == OK:
				archive = reader
	return archive != null


## Preserve the supplied pixels. Cache once for all game cards and boards.
static func sprite(key: String) -> Texture2D:
	if textures.has(key):
		return textures[key]
	if not available() or not archive.file_exists(key):
		return null
	if not textures.has(key):
		var bitmap := Image.new()
		if bitmap.load_png_from_buffer(archive.read_file(key)) != OK:
			return null
		bitmap.generate_mipmaps()
		textures[key] = ImageTexture.create_from_image(bitmap)
	return textures[key]


## Load at most 64 puzzles at once, even on a phone with the entire set.
static func level(id: String, difficulty: int, number: int) -> Array:
	if not available():
		return []
	var folder := "%s/%d/" % [id, difficulty]
	if not counts.has(folder):
		if not archive.file_exists(folder + "count"):
			return []
		counts[folder] = int(archive.read_file(folder + "count").get_string_from_utf8())
	var count: int = counts[folder]
	if count <= 0:
		return []
	var index := posmod(number, count)
	var key := folder + str(index / 64)
	if key != last_chunk:
		var data = JSON.parse_string(archive.read_file(key).get_string_from_utf8())
		if not data is Array:
			return []
		last_chunk = key
		records = data
	return records[index % 64] if index % 64 < records.size() else []
