## Test runner. Run: godot --headless --path . --script tests/run_tests.gd [-- test_home test_modes]
## Named suites can run in parallel processes: each process has its own save files.
## Kept free of class references: autoload names (GameState, Audio) only resolve
## after startup, so test files are loaded at runtime from here.
extends SceneTree

const SUITES := ["res://tests/test_phase1.gd", "res://tests/test_phase2.gd", "res://tests/test_phase3.gd",
		"res://tests/test_phase4.gd", "res://tests/test_phase5.gd",
		"res://tests/test_monetization.gd", "res://tests/test_intro.gd", "res://tests/test_modes.gd",
		"res://tests/test_home.gd", "res://tests/test_profile.gd", "res://tests/test_i18n.gd", "res://tests/test_powerups_all.gd", "res://tests/test_notifications.gd", "res://tests/test_settings.gd", "res://tests/test_collection.gd", "res://tests/test_map.gd", "res://tests/test_difficulty.gd"]
var test_save_path := "user://test_save_%d.cfg" % OS.get_process_id()
var test_progress_path := "user://test_progress_%d.cfg" % OS.get_process_id()
var test_shop_path := "user://test_shop_%d.cfg" % OS.get_process_id()

func _initialize() -> void:
	var gs := root.get_node("GameState")
	TranslationServer.set_locale("en")  # tests assert English source strings
	gs.save_path = test_save_path
	root.get_node("Progress").save_path = test_progress_path  # never touch the player's real progress
	root.get_node("Monetization").save_path = test_shop_path
	var failed := 0
	var only := OS.get_cmdline_user_args()
	for path in SUITES:
		if not only.is_empty() and not path.get_file().get_basename() in only:
			continue
		print("== ", path)
		var suite: RefCounted = load(path).new()
		failed += await suite.run(self)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_progress_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_shop_path))
	print("ALL PASSED" if failed == 0 else "%d TEST(S) FAILED" % failed)
	quit(1 if failed else 0)
