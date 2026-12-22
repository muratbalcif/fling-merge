## Reusable objective evaluation for challenges and campaign levels.
## Goal keys (all present ones must be met): target_score, merges, min_level, break_obstacles.
## Limit keys (fail conditions, handled by the mode): max_launches, time_limit, danger_grace.
## stats: {score, merges, max_level, launches, broken}
class_name Objectives

## One row per goal: {text, done}.
static func rows(obj: Dictionary, s: Dictionary) -> Array:
	var out := []
	if obj.has("target_score"):
		out.append({"text": L.t("Score %d/%d") % [mini(s.score, obj.target_score), obj.target_score],
				"done": s.score >= obj.target_score})
	if obj.has("merges"):
		out.append({"text": L.t("Merges %d/%d") % [mini(s.merges, obj.merges), obj.merges],
				"done": s.merges >= obj.merges})
	if obj.has("min_level"):
		out.append({"text": L.t("Make Lv%d (best %d)") % [obj.min_level, s.max_level],
				"done": s.max_level >= obj.min_level})
	if obj.has("break_obstacles"):
		out.append({"text": L.t("Break %d/%d") % [mini(s.broken, obj.break_obstacles), obj.break_obstacles],
				"done": s.broken >= obj.break_obstacles})
	return out

static func is_met(obj: Dictionary, s: Dictionary) -> bool:
	var r := rows(obj, s)
	return not r.is_empty() and r.all(func(x): return x.done)

## Short goal summary for menus ("Score 120 · Merges 8").
static func describe(obj: Dictionary) -> String:
	var parts: PackedStringArray = []
	if obj.has("target_score"):
		parts.append(L.t("Score %d") % obj.target_score)
	if obj.has("merges"):
		parts.append(L.t("1 merge") if obj.merges == 1 else L.t("%d merges") % obj.merges)
	if obj.has("min_level"):
		parts.append(L.t("Make Lv%d") % obj.min_level)
	if obj.has("break_obstacles"):
		parts.append(L.t("Break %d") % obj.break_obstacles)
	if obj.has("max_launches"):
		parts.append(L.t("≤%d launches") % obj.max_launches)
	if obj.has("time_limit"):
		parts.append("%ds" % int(obj.time_limit))
	return "  ·  ".join(parts)

## 1 star for completing; 2/3 stars if the matching threshold is also met.
## Threshold keys: max_launches.
static func stars(thresholds: Dictionary, s: Dictionary) -> int:
	if not _meets(thresholds.get("two", {}), s):
		return 1
	return 3 if _meets(thresholds.get("three", {}), s) else 2

static func _meets(cond: Dictionary, s: Dictionary) -> bool:
	if cond.is_empty():
		return false
	if cond.has("max_launches") and s.launches > cond.max_launches:
		return false
	return true
