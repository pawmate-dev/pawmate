## Runtime localization replacing Flutter's generated AppLocalizations.
class_name AppLocalizations
extends RefCounted

var language_code := "en"
var strings: Dictionary = {}


## Loads en/zh JSON resources from res://ui and selects Chinese for zh-* locales.
static func load_locale(code: String) -> AppLocalizations:
	var result := AppLocalizations.new()
	result.language_code = "zh" if code.begins_with("zh") else "en"
	var parsed = JSON.parse_string(
		FileAccess.get_file_as_string("res://ui/" + result.language_code + ".json")
	)
	if parsed is Dictionary:
		result.strings = parsed
	return result


## Looks up a localized string by key, falling back to the key itself.
func t(key: String) -> String:
	return str(strings.get(key, key))


## Interpolates `{name}` placeholders in a localized string like Flutter's ARB formatting.
func format(key: String, values: Dictionary) -> String:
	var text := t(key)
	for name in values:
		text = text.replace("{" + str(name) + "}", str(values[name]))
	return text
