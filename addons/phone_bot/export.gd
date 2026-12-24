@tool
extends EditorExportPlugin

## Adds the screen recorder to debug APKs only. res://bot itself is kept out by the presets'
## exclude_filter (Godot does not ask plugins about scripts); tools/phone_bot.sh lets it in.
const LIBRARY: String = "phone_bot/bin/phonebot-release.aar"

var _aab: bool = false

func _get_name() -> String:
	return "PhoneBotDebugOnly"

func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid

func _export_begin(_features: PackedStringArray, _debug: bool, path: String, _flags: int) -> void:
	_aab = path.ends_with(".aab")

func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
	if not debug or _aab:
		return PackedStringArray()
	if not FileAccess.file_exists("res://addons/" + LIBRARY):
		get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_WARNING, "Phone bot",
			"Debug APK has no screen recorder. Run tools/phone_bot.sh build.")
		return PackedStringArray()
	return PackedStringArray([LIBRARY])
