## Score as much as possible in a fixed time. No danger-line game over.
class_name TimeAttackMode
extends GameMode

const DURATION := 120.0

var time_left := DURATION

func _init() -> void:
	id = "time_attack"
	title = "Time Attack"
	danger_line = false
	allow_specials = true
	warn_at = 15.0

func tick(real_delta: float) -> void:
	if GameState.is_over:
		return
	var before := time_left
	time_left = maxf(time_left - real_delta, 0.0)
	if before > warn_at and time_left <= warn_at:
		Audio.play("warning")
	if time_left <= 0.0:
		main.end_game("TIME UP!")

func hud_time() -> float:
	return time_left
