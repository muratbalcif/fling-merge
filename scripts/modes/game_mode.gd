## Base game mode = Classic rules. Other modes override only what differs.
## Classic needs no subclass: it is exactly these defaults.
class_name GameMode
extends RefCounted

var id := "classic"
var title := "Classic"
var danger_line := true     # landed orbs above the line end the game
var danger_time := 2.0      # seconds above the line before game over
var allow_specials := false # Classic keeps its original orb set
var allowed_specials: Array = []  # with allow_specials: [] = every special kind
var allowed_powerups: Variant = null  # null = all power-ups; else an Array of ids
var warn_at := 0.0          # timer turns red below this many seconds
var control := "slingshot"  # "slingshot" (Main's slingshot) or a controller from create_controller()
var launches := 0
var merges := 0
var main: Node              # Main scene; set by Main

## Called every frame with unscaled (real-time) delta.
func tick(_real_delta: float) -> void:
	pass

func on_launch() -> void:
	launches += 1

func on_undo_launch() -> void:
	launches = maxi(launches - 1, 0)

## new_level = level produced by the merge (MAX_LEVEL + 1 when two max orbs vanish).
func on_merge(_new_level: int) -> void:
	merges += 1

func on_obstacle_broken() -> void:
	pass

## Called once when the run is won; returns info for the end screen.
func on_won() -> Dictionary:
	return {}

func can_launch() -> bool:
	return true

## Seconds left, or -1 for no timer.
func hud_time() -> float:
	return -1.0

func objective_text() -> String:
	return ""

func obstacles() -> Array:
	return []

## Input controller for non-slingshot modes (Node2D with setup/load_orb/take_orb/launched).
func create_controller() -> Node2D:
	return null

## 0 = random spawn sequence.
func spawn_seed() -> int:
	return 0
