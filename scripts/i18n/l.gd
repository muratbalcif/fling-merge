## Localization: English source strings, Turkish via TrStrings. Controls translate their own
## text automatically; code wraps formatted or drawn strings in L.t() before formatting.
class_name L

const LANGS := ["", "en", "tr"]  # "" = follow the device language
const LANG_NAMES := {"": "Auto", "en": "English", "tr": "Türkçe"}

static var _installed := false

static func t(s: String) -> String:
	return String(TranslationServer.translate(s))

static func install() -> void:
	if _installed:
		return
	_installed = true
	for spec in [["tr", TrStrings.TR], ["en", TrStrings.EN]]:
		var tl := Translation.new()
		tl.locale = spec[0]
		for k in spec[1]:
			tl.add_message(k, spec[1][k])
		TranslationServer.add_translation(tl)

## "" picks Turkish when the device's language is Turkish, English otherwise.
static func resolve(code: String) -> String:
	if code in ["en", "tr"]:
		return code
	return "tr" if OS.get_locale_language() == "tr" else "en"

static func apply(code: String) -> void:
	install()
	TranslationServer.set_locale(resolve(code))
	Levels._cache.clear()  # level names embed the translated world name
