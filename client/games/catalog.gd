## The optional local export contains PNG sprites, fonts and JSON chunks.
## Never load scripts or objects from it. A checkout without the supplied
## data keeps the native seeded generators and vector badges.
extends RefCounted
const PACK = "res://demo_games.paw"
static var archive: ZIPReader
## Keep the temporary backing file alive for the lifetime of its reader.
static var backing: FileAccess
static var textures := {}
static var fonts := {}
static var counts := {}
static var attempted := false
static var last_chunk := ""
static var records: Array = []


## Android deflates the already zipped game pack inside the APK. Seeking
## backwards in that stream can inflate megabytes for a single sprite.
## Copy sequentially on a worker, without touching the live reader or GPU.
## FileAccess removes the temporary copy when the last reference is released.
static func stage_pack() -> FileAccess:
	var source := FileAccess.open(PACK, FileAccess.READ)
	if not source:
		return null
	var cache := FileAccess.create_temp(FileAccess.WRITE_READ, "pawmate_games", "paw")
	if not cache:
		return null
	var remaining := source.get_length()
	while remaining > 0:
		var chunk := source.get_buffer(mini(remaining, 256 * 1024))
		if chunk.is_empty() or not cache.store_buffer(chunk):
			return null
		remaining -= chunk.size()
	cache.flush()
	return cache if cache.get_error() == OK else null


## Publish on the main thread only. Early clicks and low-storage devices
## can still read the packaged archive directly, with identical round IDs.
static func use_staged_pack(cache: FileAccess) -> bool:
	if not cache:
		return false
	var reader := ZIPReader.new()
	if reader.open(cache.get_path_absolute()) != OK:
		return false
	archive = reader
	backing = cache
	attempted = true
	return true


static func available() -> bool:
	if not attempted:
		attempted = true
		if FileAccess.file_exists(PACK):
			var reader := ZIPReader.new()
			if reader.open(PACK) == OK:
				archive = reader
	return archive != null


## Share the embedded faces across labels and board redraws. Older archives
## omit fonts, so cache the native fallback for those as well.
static func face(key: String, fallback: Font) -> Font:
	if not fonts.has(key):
		var path := key + ".ttf"
		if available() and archive.file_exists(path):
			var font := FontFile.new()
			font.data = archive.read_file(path)
			font.fallbacks = [fallback]
			fonts[key] = font
		else:
			fonts[key] = fallback
	return fonts[key]


## Preserve the supplied pixels. Cache once for all game cards and boards.
static func sprite(key: String) -> Texture2D:
	if textures.has(key):
		return textures[key]
	if not available() or not archive.file_exists(key):
		return null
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
