## Test runner. Run: godot --headless --path . --script tests/run_tests.gd
## Kept free of class references: autoload names (GameState, Audio) only resolve
## after startup, so test files are loaded at runtime from here.
extends SceneTree

const SUITES := ["res://tests/test_phase1.gd", "res://tests/test_phase2.gd", "res://tests/test_phase3.gd",
		"res://tests/test_phase4.gd", "res://tests/test_phase5.gd",
		"res://tests/test_monetization.gd", "res://tests/test_intro.gd", "res://tests/test_modes.gd",
		"res://tests/test_home.gd", "res://tests/test_profile.gd", "res://tests/test_i18n.gd", "res://tests/test_powerups_all.gd", "res://tests/test_notifications.gd"]
const TEST_SAVE := "user://test_save.cfg"
const TEST_PROGRESS := "user://test_progress.cfg"
const TEST_SHOP := "user://test_shop.cfg"

func _initialize() -> void:
	var gs := root.get_node("GameState")
	TranslationServer.set_locale("en")  # tests assert English source strings
	gs.save_path = TEST_SAVE
	root.get_node("Progress").save_path = TEST_PROGRESS  # never touch the player's real progress
	root.get_node("Monetization").save_path = TEST_SHOP
	var failed := 0
	for path in SUITES:
		print("== ", path)
		var suite: RefCounted = load(path).new()
		failed += await suite.run(self)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SHOP))
	print("ALL PASSED" if failed == 0 else "%d TEST(S) FAILED" % failed)
	quit(1 if failed else 0)
