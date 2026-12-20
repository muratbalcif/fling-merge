## Picks the next orb {level, kind}. Data-driven by a difficulty profile; seedable.
class_name SpawnManager
extends RefCounted

const MIN_GAP_BETWEEN_SPECIALS := 3  # at least this many normal orbs between specials

var rng := RandomNumberGenerator.new()
var _weights := PackedFloat32Array()
var _special_chance := 0.0
var _special_ids: Array = OrbData.SPECIALS.keys()
var _special_weights := PackedFloat32Array()
var _queue: Array[Dictionary] = []  # pushed back by undo, served first
var _history: Array[int] = []
var _since_special := MIN_GAP_BETWEEN_SPECIALS

## seed_value 0 = random run; anything else replays the same sequence (challenges).
## allowed: special kinds this mode may spawn ([] = all of them).
func _init(profile: Dictionary, allow_specials: bool, seed_value := 0, allowed: Array = []) -> void:
	_weights = PackedFloat32Array(profile.level_weights)
	_special_chance = profile.special_chance if allow_specials else 0.0
	if not allowed.is_empty():
		_special_ids = _special_ids.filter(func(k): return k in allowed)
	if _special_ids.is_empty():
		_special_chance = 0.0
	for id in _special_ids:
		_special_weights.append(OrbData.SPECIALS[id].weight)
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()

func next() -> Dictionary:
	if not _queue.is_empty():
		return _queue.pop_front()
	_since_special += 1
	if _since_special > MIN_GAP_BETWEEN_SPECIALS and rng.randf() < _special_chance:
		_since_special = 0
		var kind: String = _special_ids[rng.rand_weighted(_special_weights)]
		var fixed: int = OrbData.SPECIALS[kind].get("level", 0)
		return {"level": fixed if fixed > 0 else _pick_level(), "kind": kind}
	return {"level": _pick_level(), "kind": ""}

func push_front(cfg: Dictionary) -> void:
	_queue.push_front(cfg)

func _pick_level() -> int:
	var lvl := rng.rand_weighted(_weights) + 1
	# Anti-repetition: a third identical level in a row is rerolled once.
	if _history.size() == 2 and _history[0] == lvl and _history[1] == lvl:
		lvl = rng.rand_weighted(_weights) + 1
	_history.append(lvl)
	if _history.size() > 2:
		_history.pop_front()
	return lvl
