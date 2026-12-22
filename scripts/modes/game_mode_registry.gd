## Every playable mode as data: id, texts, icon, scene, unlock rule and level support.
## The menu builds its Game Modes screen from this list; adding a mode = one entry here
## plus its rules class (GameMode subclass for jar modes, a board ruleset for grid modes).
class_name GameModeRegistry

const MAIN_SCENE := "res://scenes/Main.tscn"
const BOARD_SCENE := "res://scenes/Board.tscn"

const MODES := [
	{"id": "classic", "name": "Classic Slingshot", "desc": "Fling fruit into the jar. Don't cross the line!",
		"icon": "star", "art": "sling", "scene": MAIN_SCENE, "unlock_games": 0, "levels": 0, "color": "#FF4F8B"},
	{"id": "fruit_rain", "name": "Fruit Rain", "desc": "Slide the fruit, let go to drop it. Stack and merge.",
		"icon": "play", "art": "rain", "scene": MAIN_SCENE, "unlock_games": 0, "levels": 12, "color": "#3EA6FF"},
	{"id": "board", "name": "Merge Board", "desc": "Move fruit on a grid. Pairs merge, the board fills up.",
		"icon": "modes", "art": "board", "scene": BOARD_SCENE, "unlock_games": 0, "levels": 15, "color": "#3EC97A"},
	{"id": "target_hunt", "name": "Target Hunt", "desc": "A goal per level, a few moves to reach it.",
		"icon": "mission", "art": "target", "scene": BOARD_SCENE, "unlock_games": 2, "levels": -1, "color": "#FF9A1F"},
	{"id": "conveyor", "name": "Conveyor Merge", "desc": "Fruit rides a belt. Tap to drop it at the right time.",
		"icon": "next", "art": "belt", "scene": MAIN_SCENE, "unlock_games": 4, "levels": 12, "color": "#A779FF"},
	{"id": "time_attack", "name": "Time Attack", "desc": "Score big in 2 minutes.",
		"icon": "slow", "art": "timer", "scene": MAIN_SCENE, "unlock_games": 0, "levels": 0, "color": "#FFC93C"},
	{"id": "relax", "name": "Relax", "desc": "No line, no timer.",
		"icon": "palette", "art": "relax", "scene": MAIN_SCENE, "unlock_games": 0, "levels": 0, "color": "#6A4BE8"},
]

static func get_mode(id: String) -> Dictionary:
	for m in MODES:
		if m.id == id:
			return m
	return {}

static func is_unlocked(id: String) -> bool:
	var m := get_mode(id)
	return not m.is_empty() and GameState.games_played >= int(m.unlock_games)

## Level count (-1 = from Target Hunt data).
static func level_count(id: String) -> int:
	var n := int(get_mode(id).get("levels", 0))
	return TargetHunt.count() if n < 0 else n
