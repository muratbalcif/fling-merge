## Autoload: score, combo, best score, game-over state.
extends Node

signal score_changed(score: int)
signal combo_changed(combo: int)
signal game_over(score: int, best: int)

const SAVE_PATH := "user://save.cfg"
const COMBO_WINDOW := 1.5

var score := 0
var best := 0
var combo := 0
var is_over := false
var _combo_left := 0.0

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best = cfg.get_value("score", "best", 0)

func _process(delta: float) -> void:
	if combo > 0:
		_combo_left -= delta
		if _combo_left <= 0.0:
			combo = 0
			combo_changed.emit(combo)

## Registers a merge; returns the points actually awarded (after combo).
func add_merge(base_points: int) -> int:
	combo += 1
	_combo_left = COMBO_WINDOW
	combo_changed.emit(combo)
	var pts := base_points * combo
	score += pts
	score_changed.emit(score)
	return pts

func trigger_game_over() -> void:
	if is_over:
		return
	is_over = true
	if score > best:
		best = score
		var cfg := ConfigFile.new()
		cfg.set_value("score", "best", best)
		cfg.save(SAVE_PATH)
	game_over.emit(score, best)

func reset() -> void:
	score = 0
	combo = 0
	is_over = false
