## Base for test suites: runs every test_* method on a fresh Main scene.
extends RefCounted

var tree: SceneTree
var gs: Node
var pr: Node  # Progress autoload
var main: Node2D
var failures := 0

## Returns the number of failed tests.
func run(t: SceneTree) -> int:
	tree = t
	gs = tree.root.get_node("GameState")
	pr = tree.root.get_node("Progress")
	await tree.process_frame  # autoload _ready loads the save; before that it would undo _reset_save
	var failed := 0
	for m in get_script().get_script_method_list():
		if not m.name.begins_with("test_"):
			continue
		_reset_save()
		await new_game()
		var before := failures
		await call(m.name)
		var ok := failures == before
		if not ok:
			failed += 1
		print("%s %s" % ["PASS" if ok else "FAIL", m.name])
	if main and is_instance_valid(main):
		main.free()
	tree.paused = false
	Engine.time_scale = 1.0
	return failed

func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("  check failed: ", msg)

func _reset_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pr.save_path))
	gs.load_stats()
	pr.today_override = "2026-12-21"
	gs.theme_id = "classic"
	gs.onboarding_done = true  # tutorial overlay off unless a test turns it on
	pr.load_progress()
	_reset_monetization()

## Fresh shop save + new mock providers (ads ready, store connected) for every test.
func _reset_monetization() -> void:
	var mon := tree.root.get_node("Monetization")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(mon.save_path))
	MonetizationConfig.reload()
	mon.load_state()
	mon.consent.from_dict({})
	mon.use_providers(MockAdProvider.new(), MockPurchaseProvider.new())
	mon.start()

func new_game(mode := "classic", challenge := "", diff := "normal") -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	gs.start(mode, challenge, diff)
	if main and is_instance_valid(main):
		main.free()
	main = load("res://scenes/Main.tscn").instantiate()
	tree.root.add_child(main)
	tree.current_scene = main
	await tree.process_frame

func free_orbs() -> Array:
	var out := []
	for o in main.get_node("Orbs").get_children():
		if not o.freeze and not o.is_queued_for_deletion():
			out.append(o.level)
	out.sort()
	return out

func wait_physics(n: int) -> void:
	for i in n:
		await tree.physics_frame

func wait_frames(n: int) -> void:
	for i in n:
		await tree.process_frame

## Drags the slingshot orb down-left and releases it (a real launch).
func fling(sling: Node2D) -> void:
	# Touch events are in screen space; the camera may offset the world on wide screens.
	var anchor: Vector2 = sling.get_global_transform_with_canvas() * sling._anchor
	var down := InputEventScreenTouch.new()
	down.pressed = true
	down.position = anchor
	sling._unhandled_input(down)
	var drag := InputEventScreenDrag.new()
	drag.position = anchor + Vector2(-60, 60)
	sling._unhandled_input(drag)
	var up := InputEventScreenTouch.new()
	up.position = drag.position
	sling._unhandled_input(up)
