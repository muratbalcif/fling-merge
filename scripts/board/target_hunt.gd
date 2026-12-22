## Target Hunt levels are data: res://data/target_hunt.json (add a level = add an entry).
## Goal types: make (level, count) · merges (count) · score (points) · chain (length).
## Merge Board levels reuse the same format, generated in board_levels().
class_name TargetHunt

const PATH := "res://data/target_hunt.json"
static var _levels: Array = []

static func levels() -> Array:
	if _levels.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		var data: Variant = JSON.parse_string(f.get_as_text()) if f else null
		_levels = data if typeof(data) == TYPE_ARRAY else []
	return _levels

static func count() -> int:
	return levels().size()

static func get_level(n: int) -> Dictionary:
	return levels()[n - 1] if n >= 1 and n <= count() else {}

## Merge Board levels: score goals on 5x5 then 6x6 boards, with rocks and x2 cells.
static func board_level(n: int) -> Dictionary:
	var size := 5 if n <= 7 else 6
	var moves := 24 + 2 * n
	return {"id": n, "size": size, "moves": moves, "seed": 7000 + n, "start": 6 + n / 3,
			"goal": {"type": "score", "value": 60 + 35 * n},
			"rocks": n / 3, "x2": 0 if n < 4 else 1 + n / 6, "stars": [roundi(moves * 0.55), roundi(moves * 0.8)]}

## [current, needed] for a goal on a board state.
static func progress(goal: Dictionary, b: BoardModel) -> Array:
	match str(goal.get("type", "")):
		"make":
			return [b.made.get(int(goal.level), 0), int(goal.count)]
		"merges":
			return [b.merges, int(goal.value)]
		"score":
			return [b.score, int(goal.value)]
		"chain":
			return [b.max_chain, int(goal.value)]
	return [0, 1]

static func done(goal: Dictionary, b: BoardModel) -> bool:
	var p := progress(goal, b)
	return p[0] >= p[1]

static func text(goal: Dictionary, theme: String) -> String:
	match str(goal.get("type", "")):
		"make":
			var name: String = Themes.object(theme, int(goal.level)).name
			return L.t("Make %d × %s") % [int(goal.count), L.t(name)] if int(goal.count) > 1 else L.t("Make a %s") % L.t(name)
		"merges":
			return L.t("Merge %d times") % int(goal.value)
		"score":
			return L.t("Reach %d points") % int(goal.value)
		"chain":
			return L.t("Chain %d merges in one move") % int(goal.value)
	return ""

## 1 star for completing; 2/3 when moves used are within the thresholds [3★, 2★].
static func stars(level: Dictionary, moves_used: int) -> int:
	var t: Array = level.get("stars", [])
	if t.size() == 2:
		if moves_used <= int(t[0]):
			return 3
		if moves_used <= int(t[1]):
			return 2
	return 1
