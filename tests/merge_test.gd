## Self-check: run `godot --headless -s tests/merge_test.gd`. Drops two level-1 orbs in the jar, expects one level-2.
extends SceneTree

func _initialize() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._spawn(1, Vector2(250, 600))
	main._spawn(1, Vector2(290, 600))
	for i in 180:
		await physics_frame
	var levels := []
	for o in main.get_node("Orbs").get_children():
		if not o.freeze:
			levels.append(o.level)
	assert(levels == [2], "expected one level-2 orb, got %s" % [levels])
	assert(root.get_node("GameState").score == 3)
	print("MERGE TEST OK ", levels)
	quit()
