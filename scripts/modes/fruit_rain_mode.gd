## Fruit Rain: slide the fruit above the jar, let go to drop it. Endless, or a level
## (challenge_id = "1".."N") with a score target. Danger line ends the run as in Classic.
class_name FruitRainMode
extends GameMode

var level := 0  # 0 = endless
var target := 0

func _init(level_no := 0) -> void:
	id = "fruit_rain"
	title = "Fruit Rain"
	control = "drop"
	allowed_powerups = ["bomb", "slow", "shuffle"]  # undo is slingshot-specific
	level = level_no
	target = level_target(level_no)

static func level_target(n: int) -> int:
	return 0 if n <= 0 else 150 + 120 * n

func on_merge(new_level: int) -> void:
	super(new_level)
	if target > 0 and GameState.score >= target and not GameState.is_over:
		main.end_game("LEVEL COMPLETE!", true)

func objective_text() -> String:
	return "Level %d · %d / %d" % [level, GameState.score, target] if target > 0 else ""

func on_won() -> Dictionary:
	return GameModes.level_won(id, level, GameModeRegistry.level_count(id), _stars())

func _stars() -> int:  # fewer drops = more stars
	var par := target / 12
	return 3 if launches <= par else (2 if launches <= par * 3 / 2 else 1)

func create_controller() -> Node2D:
	return DropController.new()
