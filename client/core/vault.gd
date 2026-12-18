# Encrypted local vault for session and cached attachments/worlds.
#
# Keys never leave platform secure storage: Android Keystore HMAC on
# Android and libsecret (`secret-tool`) on Linux. File content is
# authenticated with HMAC-SHA256 before deserialization so corruption
# or tampering is rejected rather than partially loaded.
extends RefCounted

# Default session path and the secure-storage alias identifying the key.
const SAVE := "user://session.paw"
const ALIAS := "dev.pawmate.session.v1"
var key := PackedByteArray()


## Obtains a 32-byte key from the current platform. Any failure leaves
## `key` empty, which disables persistence but keeps the app usable.
## TODO: verify the Android JavaClassWrapper bridge on a real device.
func unlock():
	if OS.has_feature("android") and Engine.has_singleton("JavaClassWrapper"):
		var bridge = Engine.get_singleton("JavaClassWrapper")
		var store = bridge.wrap("java.security.KeyStore").getInstance("AndroidKeyStore")
		store.load(null)
		if not store.containsAlias(ALIAS):
			var generator = bridge.wrap("javax.crypto.KeyGenerator").getInstance(
				"HmacSHA256", "AndroidKeyStore"
			)
			var builder = (
				bridge
				. wrap("android.security.keystore.KeyGenParameterSpec$Builder")
				. Builder(ALIAS, 4)
			)
			generator.init(builder.build())
			generator.generateKey()
		var mac = bridge.wrap("javax.crypto.Mac").getInstance("HmacSHA256")
		mac.init(store.getKey(ALIAS, null))
		var result = mac.doFinal(ALIAS.to_utf8_buffer())
		if result != null:
			key = PackedByteArray(result)
	elif OS.get_name() == "Linux" and OS.has_environment("DBUS_SESSION_BUS_ADDRESS"):
		var output := []
		if OS.execute("secret-tool", ["lookup", "application", ALIAS], output) == 0:
			key = output[0].strip_edges().hex_decode()
		elif not FileAccess.file_exists(SAVE):
			var proc := OS.execute_with_pipe(
				"secret-tool", ["store", "--label=Pawmate", "application", ALIAS]
			)
			if not proc.is_empty():
				var candidate := Crypto.new().generate_random_bytes(32)
				proc.stdio.store_string(candidate.hex_encode())
				proc.stdio.close()
				if OS.execute("secret-tool", ["lookup", "application", ALIAS], output) == 0:
					key = output.back().strip_edges().hex_decode()


## Decrypts and verifies a vault file. Layout: 32-byte HMAC followed by
## the serialized variant. Returns null on any failure.
func read(path := SAVE):
	if key.size() != 32 or not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open_encrypted(path, FileAccess.READ, key)
	if not file:
		return null
	var bytes := file.get_buffer(file.get_length())
	if bytes.size() < 32:
		return null
	var content := bytes.slice(32)
	var digest := Crypto.new().hmac_digest(HashingContext.HASH_SHA256, key, content)
	if not Crypto.new().constant_time_compare(bytes.slice(0, 32), digest):
		return null
	return bytes_to_var(content)


## Writes through a temporary file and atomically renames it so a crash
## cannot leave a half-written session behind.
func write(value, path := SAVE) -> bool:
	if key.size() != 32:
		return false
	var bytes := var_to_bytes(value)
	var file := FileAccess.open_encrypted(path + ".tmp", FileAccess.WRITE, key)
	if not file:
		return false
	file.store_buffer(Crypto.new().hmac_digest(HashingContext.HASH_SHA256, key, bytes))
	file.store_buffer(bytes)
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK
