## 100 campaign levels in 5 worlds, generated from rules (data-driven, deterministic).
## The first five are handcrafted tutorials. Built once on first access (plain dictionaries).
class_name Levels

const COUNT := 100
const PER_WORLD := 20
const WORLDS := [
	{"name": "Candy Valley", "color": Color("#FF7FB0"), "difficulty": "easy", "specials": []},
	{"name": "Crystal Forest", "color": Color("#3EE6C1"), "difficulty": "normal",
			"specials": ["heavy", "bonus"]},
	{"name": "Lava Kingdom", "color": Color("#FF7A2F"), "difficulty": "normal",
			"specials": ["heavy", "bonus", "bomb"]},
	{"name": "Frozen Galaxy", "color": Color("#4DA8FF"), "difficulty": "hard",
			"specials": ["heavy", "bonus", "bomb", "rainbow"]},
	{"name": "Rainbow Universe", "color": Color("#A779FF"), "difficulty": "hard",
			"specials": ["heavy", "bonus", "bomb", "rainbow"]},
]
## Teach one idea each: merge, chain merges, grow, score, aim with limited launches.
const TUTORIAL := [
	{"name": "First Fling", "objective": {"merges": 1}},
	{"name": "Double Up", "objective": {"merges": 5}},
	{"name": "Grow Big", "objective": {"min_level": 4}},
	{"name": "Points!", "objective": {"target_score": 50}},
	{"name": "Careful Aim", "objective": {"target_score": 50, "max_launches": 20}},
]
## Rough launches a decent player needs, used to set star thresholds.
const LAUNCHES_FOR_LEVEL := {3: 5, 4: 10, 5: 20, 6: 38}
## Obstacle spots inside the jar (x 160..380, danger line y 420), away from the walls.
const SLOTS := [Vector2(215, 600), Vector2(325, 600), Vector2(270, 660), Vector2(220, 710), Vector2(320, 710)]

static var _cache: Array = []

static func all() -> Array:
	if _cache.is_empty():
		for n in range(1, COUNT + 1):
			_cache.append(_build(n))
	return _cache

## n is 1-based.
static func get_by_index(n: int) -> Dictionary:
	return all()[n - 1] if n >= 1 and n <= COUNT else {}

static func get_by_id(id: String) -> Dictionary:
	return get_by_index(id.trim_prefix("L").to_int()) if id.begins_with("L") else {}

static func id_for(n: int) -> String:
	return "L%03d" % n

static func _build(n: int) -> Dictionary:
	var w := (n - 1) / PER_WORLD
	var world: Dictionary = WORLDS[w]
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 7919
	var obj := {}
	var name := "%s %d" % [world.name.get_slice(" ", 0), (n - 1) % PER_WORLD + 1]
	if n <= TUTORIAL.size():
		obj = TUTORIAL[n - 1].objective.duplicate()
		name = TUTORIAL[n - 1].name
	else:
		match n % 5:
			0: obj.target_score = 60 + n * 10
			1: obj.merges = 8 + n / 4
			2: obj.min_level = clampi(4 + n / 35, 4, 6)
			3:
				obj.target_score = 50 + n * 8
				obj.max_launches = 20 + n / 5
			4:
				obj.target_score = 50 + n * 8
				obj.time_limit = maxf(150.0 - n * 0.6, 80.0)
		if n % 10 == 0 and n > 10:
			obj.merges = 6 + n / 6  # combined objective
	var obstacles := _obstacles(w, n, rng)
	var breakables := obstacles.filter(func(o): return o.type == "breakable").size()
	if breakables > 0 and n % 3 == 0:
		obj.break_obstacles = breakables
	var powerups: Array = PowerUps.DATA.keys()
	if n < 6:
		powerups = []
	elif n < 11:
		powerups = ["undo"]
	elif n < 21:
		powerups = ["undo", "shuffle"]
	return {
		"id": id_for(n), "index": n, "world": w, "name": name,
		"difficulty": "easy" if n <= TUTORIAL.size() else world.difficulty,
		"objective": obj, "description": Objectives.describe(obj),
		"specials": [] if n <= 10 else world.specials,
		"obstacles": obstacles, "powerups": powerups,
		"stars": _star_thresholds(obj), "seed": 5000 + n,
	}

static func _obstacles(w: int, n: int, rng: RandomNumberGenerator) -> Array:
	var slots := SLOTS.duplicate()
	var out := []
	var kinds: Array = []
	match w:
		0: kinds = ["wall"] if n >= 12 and n % 4 == 0 else []
		1: kinds = ["bumper", "wall"].slice(0, 1 + n % 2)
		2: kinds = ["breakable", "breakable"] + (["bumper"] if n % 2 == 0 else [])
		3: kinds = ["rotator", ["bumper", "breakable", "wall"][n % 3]]
		4: kinds = ["rotator", "breakable", ["bumper", "wall"][n % 2]]
	for k in kinds:
		if k == "rotator":
			out.append({"type": "rotator", "pos": Vector2(270, 620), "size": Vector2(80, 10),
					"speed": (1.0 + 0.4 * rng.randf()) * (1 if n % 2 else -1)})
			slots = slots.filter(func(p): return p.y > 680)  # keep clear of the spinner
			continue
		var pos: Vector2 = slots.pop_at(rng.randi_range(0, slots.size() - 1))
		match k:
			"wall": out.append({"type": "wall", "pos": pos, "size": Vector2(50, 10),
					"rotation": rng.randf_range(-0.5, 0.5)})
			"bumper": out.append({"type": "bumper", "pos": pos, "radius": 14, "strength": 300})
			"breakable": out.append({"type": "breakable", "pos": pos, "size": Vector2(44, 14),
					"health": 2 + n / 40})
	return out

## Stars reward finishing in fewer launches than a typical run.
static func _star_thresholds(obj: Dictionary) -> Dictionary:
	var est := 3.0
	if obj.has("target_score"):
		est = maxf(est, obj.target_score / 2.5)
	if obj.has("merges"):
		est = maxf(est, obj.merges * 1.7)
	if obj.has("min_level"):
		est = maxf(est, LAUNCHES_FOR_LEVEL[obj.min_level])
	if obj.has("break_obstacles"):
		est += 4
	var two := ceili(est * 1.1)
	var three := maxi(1, ceili(est * 0.8))
	if obj.has("max_launches"):
		two = mini(two, int(obj.max_launches * 0.8))
		three = mini(three, int(obj.max_launches * 0.6))
	three = mini(three, two - 1)
	return {"two": {"max_launches": two}, "three": {"max_launches": maxi(three, 1)}}
