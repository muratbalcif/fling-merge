## Shared helpers for every mode: starting a mode from the menu and level rewards.
class_name GameModes

## Starts a registered mode. level 0 = endless / no level.
static func start(tree: SceneTree, id: String, level := 0, diff := Difficulty.DEFAULT) -> void:
	var m := GameModeRegistry.get_mode(id)
	if m.is_empty():
		return
	GameState.start(id, str(level) if level > 0 else "", diff)
	tree.paused = false
	Engine.time_scale = 1.0
	tree.change_scene_to_file(m.scene)

## Level cleared in a non-campaign mode: coins once per level (+ per new star), next level id.
static func level_won(id: String, level: int, count: int, stars: int) -> Dictionary:
	var before: int = Progress.coins
	Progress.grant("mode_level:%s:%d" % [id, level], {"coins": 20})
	Progress.add_xp(ProgressData.XP.mode_level, "mode_level:%s:%d" % [id, level])
	for s in range(1, stars + 1):
		Progress.grant("mode_star:%s:%d:%d" % [id, level, s], {"coins": 5})
	var next := str(level + 1) if level < count else ""
	return {"stars": stars, "coins": Progress.coins - before, "next_id": next, "level": level}
