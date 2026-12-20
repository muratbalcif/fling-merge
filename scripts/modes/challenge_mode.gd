## Runs an objective config: a challenge from Challenges.LIST (and, via CampaignMode, a level).
class_name ChallengeMode
extends GameMode

const OUT_OF_LAUNCHES_WAIT := 3.0  # let the last orb settle before failing

var config: Dictionary
var objective: Dictionary
var time_left := -1.0
var max_level := 0
var broken := 0
var _no_launch_wait := 0.0

func _init(cfg: Dictionary, target_mult := 1.0) -> void:
	config = cfg
	objective = cfg.objective.duplicate()
	for k in ["target_score", "merges"]:
		if objective.has(k):
			objective[k] = maxi(1, ceili(objective[k] * target_mult))
	id = "challenge"
	title = cfg.name
	allowed_specials = cfg.get("specials", [])
	allow_specials = not allowed_specials.is_empty()
	if cfg.has("powerups"):
		allowed_powerups = cfg.powerups
	danger_time = objective.get("danger_grace", danger_time)
	time_left = objective.get("time_limit", -1.0)
	warn_at = 15.0 if time_left > 0 else 0.0

func spawn_seed() -> int:
	return config.seed

func obstacles() -> Array:
	return config.get("obstacles", [])

func stats() -> Dictionary:
	return {"score": GameState.score, "merges": merges, "max_level": max_level,
			"launches": launches, "broken": broken}

func is_complete() -> bool:
	return Objectives.is_met(objective, stats())

func on_merge(new_level: int) -> void:
	super(new_level)
	max_level = maxi(max_level, new_level)
	_check_complete()

func on_obstacle_broken() -> void:
	broken += 1
	_check_complete()

func _check_complete() -> void:
	if not GameState.is_over and is_complete():
		main.end_game("CHALLENGE COMPLETE!" if id == "challenge" else "LEVEL COMPLETE!", true)

func on_won() -> Dictionary:
	GameState.complete_challenge(config.id, config.reward)
	Progress.grant("challenge:" + config.id, {"coins": Progress.CHALLENGE_COINS})
	return {}

func can_launch() -> bool:
	return not objective.has("max_launches") or launches < objective.max_launches

func on_undo_launch() -> void:
	super()
	_no_launch_wait = 0.0

func tick(real_delta: float) -> void:
	if GameState.is_over:
		return
	if time_left > 0.0:
		time_left = maxf(time_left - real_delta, 0.0)
		if time_left == 0.0:
			main.end_game("TIME UP - FAILED")
			return
	if not can_launch():
		_no_launch_wait += real_delta
		if _no_launch_wait >= OUT_OF_LAUNCHES_WAIT:
			main.end_game("OUT OF LAUNCHES")

func hud_time() -> float:
	return time_left

func objective_text() -> String:
	var parts: PackedStringArray = []
	for r in Objectives.rows(objective, stats()):
		parts.append(("✓ " if r.done else "") + r.text)
	if objective.has("max_launches"):
		parts.append("Launches %d/%d" % [launches, objective.max_launches])
	return "  ·  ".join(parts)
