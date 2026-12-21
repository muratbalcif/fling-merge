## Conveyor Merge: fruit rides a belt over the jar; tap to drop the one over the opening.
## Belt speed ramps up over time (capped, so there is always time to react). Dropping
## close to the center marker is "PERFECT" (bonus points + timing combo). Fruit that rides
## off the belt is simply lost (no game over). Levels pick a belt layout and a score goal.
class_name ConveyorMode
extends GameMode

const LAYOUTS := ["straight", "reverse", "pingpong"]
const BASE_SPEED := 55.0
const MAX_SPEED := 120.0
const RAMP := 0.6          # px/s gained per second of play
const PERFECT_RANGE := 18.0
const PERFECT_BONUS := 10

var level := 0
var target := 0
var layout := "straight"
var elapsed := 0.0
var timing_combo := 0
var missed := 0

func _init(level_no := 0) -> void:
	id = "conveyor"
	title = "Conveyor Merge"
	control = "conveyor"
	allow_specials = true
	allowed_specials = ["bonus", "rainbow"]  # special fruit bonuses
	allowed_powerups = ["bomb", "slow", "shuffle"]
	level = level_no
	target = 0 if level_no <= 0 else 120 + 110 * level_no
	layout = LAYOUTS[(level_no - 1) % LAYOUTS.size()] if level_no > 0 else "straight"

func tick(real_delta: float) -> void:
	elapsed += real_delta
	if level <= 0:
		layout = LAYOUTS[int(elapsed / 60.0) % LAYOUTS.size()]  # endless: new layout every minute

func belt_speed() -> float:
	return minf(BASE_SPEED + RAMP * elapsed + 4.0 * maxi(level, 0), MAX_SPEED)

## Timing score for a drop at dx from the opening center. Returns bonus points (0 = not perfect).
func on_drop_timing(dx: float) -> int:
	if absf(dx) <= PERFECT_RANGE:
		timing_combo += 1
		var pts := PERFECT_BONUS * timing_combo
		GameState.score += pts
		GameState.score_changed.emit(GameState.score)
		_check_target()
		return pts
	timing_combo = 0
	return 0

func on_missed() -> void:
	missed += 1
	timing_combo = 0

func on_merge(new_level: int) -> void:
	super(new_level)
	_check_target()

func _check_target() -> void:
	if target > 0 and GameState.score >= target and not GameState.is_over:
		main.end_game("LEVEL COMPLETE!", true)

func objective_text() -> String:
	var t := "Perfect x%d" % timing_combo if timing_combo >= 2 else ""
	if target > 0:
		return "Level %d · %d / %d" % [level, GameState.score, target] + ("  " + t if t != "" else "")
	return t

func on_won() -> Dictionary:
	var stars := 3 if missed == 0 else (2 if missed <= 2 else 1)
	return GameModes.level_won(id, level, GameModeRegistry.level_count(id), stars)

func create_controller() -> Node2D:
	return ConveyorController.new()
