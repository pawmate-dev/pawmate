# Thin HTTP client for the Pawmate Go server.
#
# Owns only transport concerns: URL normalization, bearer tokens, JSON
# and binary responses, multipart attachment uploads, and SHA-256
# digests. It never logs tokens or private payloads.
extends Node

# Per-instance connection settings. A new Api node is cheap enough to use
# for one-shot onboarding requests.
var server := ""
var token := ""
var last_status := 0
var revoked := false


## Validates and normalizes a self-hosted server base URL.
## Only http(s), optional port, and a path are allowed; cleartext http
## is restricted to debug builds so production traffic stays encrypted.
static func normalize(value: String) -> String:
	var address := value.strip_edges().trim_suffix("/")
	if address.is_empty():
		return ""
	if not "://" in address:
		address = "https://" + address
	var regex := RegEx.new()
	regex.compile(
		"^https?://(\\[[0-9a-fA-F:]+\\]|[a-zA-Z0-9.-]+)(:([0-9]{1,5}))?(/[a-zA-Z0-9._~/-]*)?$"
	)
	var result := regex.search(address)
	if not result or ".." in address or address.begins_with("http://") and not OS.is_debug_build():
		return ""
	if result.get_string(2) and not int(result.get_string(3)) in range(1, 65536):
		return ""
	return address


## Parses a `pawmate://pair?server=...&code=...` invite link. The server
## is normalized with the same rules as manual entry.
static func invitation(value: String) -> Dictionary:
	var link := value.strip_edges()
	if not link.begins_with("pawmate://pair?") or "#" in link:
		return {}
	var fields := {}
	for pair in link.get_slice("?", 1).split("&"):
		var field := pair.get_slice("=", 0)
		if fields.has(field):
			return {}
		fields[field] = pair.get_slice("=", 1).replace("+", " ").uri_decode()
	var base := normalize(fields.get("server", ""))
	if base.is_empty() or fields.get("code", "").is_empty():
		return {}
	return {"server": base, "code": fields.code}


## Performs one API call relative to `/api/v1/` and returns parsed JSON,
## raw bytes for binary=true, an empty dictionary for empty success,
## or null on any failure. A 401 marks the token as revoked.
func request(
	path: String, payload = null, method := -1, content_type := "application/json", binary := false
):
	var task := HTTPRequest.new()
	task.max_redirects = 0
	task.timeout = 45 if binary or payload is PackedByteArray else 9
	task.body_size_limit = 32 * 1024 * 1024
	add_child(task)
	var headers := PackedStringArray(["Content-Type: " + content_type])
	if token:
		headers.append("Authorization: Bearer " + token)
	if method < 0:
		method = HTTPClient.METHOD_GET if payload == null else HTTPClient.METHOD_POST
	var body := PackedByteArray()
	if payload != null:
		body = payload if payload is PackedByteArray else JSON.stringify(payload).to_utf8_buffer()
	var error := task.request_raw(server + "/api/v1/" + path, headers, method, body)
	if error != OK:
		task.queue_free()
		last_status = 0
		return null
	var response = await task.request_completed
	task.queue_free()
	last_status = response[1]
	if last_status == 401 and token:
		revoked = true
	if response[0] != HTTPRequest.RESULT_SUCCESS or last_status < 200 or last_status >= 300:
		return null
	if binary:
		return response[3]
	if response[3].is_empty():
		return {}
	return JSON.parse_string(response[3].get_string_from_utf8())


## Sends one chat attachment as multipart/form-data. The file is sent
## verbatim; callers are responsible for size/type validation.
func upload(item: Dictionary):
	var boundary := Crypto.new().generate_random_bytes(24).hex_encode()
	var body := PackedByteArray()
	for field in ["client_id", "kind"]:
		body.append_array(
			(
				(
					"--"
					+ boundary
					+ '\r\nContent-Disposition: form-data; name="'
					+ field
					+ '"\r\n\r\n'
					+ item[field]
					+ "\r\n"
				)
				. to_utf8_buffer()
			)
		)
	body.append_array(
		(
			(
				"--"
				+ boundary
				+ '\r\nContent-Disposition: form-data; name="file"; filename="'
				+ item.name
				+ '"\r\nContent-Type: application/octet-stream\r\n\r\n'
			)
			. to_utf8_buffer()
		)
	)
	body.append_array(item.data)
	body.append_array(("\r\n--" + boundary + "--\r\n").to_utf8_buffer())
	return await request(
		"chat/attachments",
		body,
		HTTPClient.METHOD_POST,
		"multipart/form-data; boundary=" + boundary
	)


## Lower-case hex SHA-256 digest used for attachment and world assets.
static func digest(data: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	return hash.finish().hex_encode()
