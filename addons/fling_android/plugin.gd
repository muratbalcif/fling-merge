@tool
extends EditorPlugin

var _export: EditorExportPlugin

func _enter_tree() -> void:
	_export = IapAndroidExport.new()
	add_export_plugin(_export)

func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null

## Same libraries and dependencies as addons/godot-iap/godot_iap_plugin.gd (v1.2.9).
class IapAndroidExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "GodotIap"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		return PackedStringArray(["res://addons/godot-iap/android/GodotIap.%s.aar" % ("debug" if debug else "release")])

	## The notification plugin's AAR declares exact-alarm and battery-optimization permissions.
	## Reminders don't need exact timing, so keep them out of the app (Play policy, user trust).
	func _get_android_manifest_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		return """
	<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" tools:node="remove" />
	<uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS" tools:node="remove" />
"""

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([
			"io.github.hyochan.openiap:openiap-google:1.3.28",
			"org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3",
		])
