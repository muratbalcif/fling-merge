## Autoload "Progress": campaign progress, Merge Coins wallet, the central reward service,
## daily missions, achievements and cosmetics. Saved to its own versioned file so the
## Phase 1/2 save (GameState) stays untouched.
extends Node

signal coins_changed(coins: int)
signal achievement_unlocked(def: Dictionary)
signal object_discovered(def: Dictionary)

const VERSION := 1
const HISTORY_LIMIT := 200
const CHALLENGE_COINS := 50
const STAR_COINS := 5
const STAR_MILESTONE := 10
const STAR_MILESTONE_COINS := 25

var save_path := "user://progress.cfg"
var today_override := ""  # tests set a fixed date

var coins := 0
var claimed := {}      # reward event id -> true; the duplicate-reward guard
var history: Array = []  # [{time, event, coins, balance}] for debugging
var levels := {}       # level id -> {stars, score}
var unlocked := 1      # highest playable level index
var daily := {"date": "", "missions": []}  # missions: [{id, progress, claimed}]
var achievements := {} # id -> true
var special_merges := 0
var owned: Array = []
var selected := {}
var discovered := {}   # theme object id -> true (collection book)

func _ready() -> void:
	load_progress()

# --- Reward service ---------------------------------------------------------

## Grants a reward exactly once per event id. Keys: coins, or power-up ids.
func grant(event_id: String, reward: Dictionary) -> bool:
	if claimed.has(event_id):
		return false
	claimed[event_id] = true
	var amount := maxi(int(reward.get("coins", 0)), 0)
	coins += amount
	for k in reward:
		if k != "coins" and PowerUps.DATA.has(k):
			GameState.powerups[k] = GameState.powerups.get(k, 0) + maxi(int(reward[k]), 0)
			GameState.save_stats()
	_log(event_id, amount)
	save_progress()
	coins_changed.emit(coins)
	return true

## Spends coins; refuses (never goes negative) when the balance is too low.
func spend(amount: int, reason: String) -> bool:
	if amount <= 0 or coins < amount:
		return false
	coins -= amount
	_log(reason, -amount)
	save_progress()
	coins_changed.emit(coins)
	return true

func _log(event: String, delta: int) -> void:
	history.append({"time": int(Time.get_unix_time_from_system()), "event": event,
			"coins": delta, "balance": coins})
	if history.size() > HISTORY_LIMIT:
		history = history.slice(-HISTORY_LIMIT)

# --- Campaign ---------------------------------------------------------------

func is_unlocked(index: int) -> bool:
	return index >= 1 and index <= unlocked

func level_stars(id: String) -> int:
	return levels.get(id, {}).get("stars", 0)

func total_stars() -> int:
	var t := 0
	for id in levels:
		t += levels[id].stars
	return t

func levels_completed() -> int:
	return levels.size()

func world_progress(w: int) -> Dictionary:
	var done := 0
	var stars := 0
	for n in range(w * Levels.PER_WORLD + 1, (w + 1) * Levels.PER_WORLD + 1):
		var id := Levels.id_for(n)
		if levels.has(id):
			done += 1
			stars += levels[id].stars
	return {"done": done, "stars": stars}

## Records a win. Keeps the best stars/score, unlocks the next level and pays rewards
## (first clear, each newly earned star, star milestones) once each.
func complete_level(id: String, stars: int, score: int) -> Dictionary:
	var cfg := Levels.get_by_id(id)
	if cfg.is_empty():
		push_warning("unknown level " + id)
		return {}
	stars = clampi(stars, 1, 3)
	var prev: Dictionary = levels.get(id, {"stars": 0, "score": 0})
	levels[id] = {"stars": maxi(prev.stars, stars), "score": maxi(prev.score, score)}
	unlocked = maxi(unlocked, mini(cfg.index + 1, Levels.COUNT))
	var before := coins
	grant("level:" + id, {"coins": 20 + 5 * cfg.world})
	for s in range(prev.stars + 1, stars + 1):
		grant("star:%s:%d" % [id, s], {"coins": STAR_COINS})
	for m in range(STAR_MILESTONE, total_stars() + 1, STAR_MILESTONE):
		grant("stars_milestone:%d" % m, {"coins": STAR_MILESTONE_COINS})
	_bump("levels", 1)
	_refresh_cosmetics()
	check_achievements()
	save_progress()
	return {"stars": stars, "prev_stars": prev.stars, "coins": coins - before,
			"next_id": Levels.id_for(cfg.index + 1) if cfg.index < Levels.COUNT else ""}

# --- Event hooks (called by Main) --------------------------------------------

func record_merge(new_level: int, points: int, special: bool) -> void:
	_bump("merges", 1)
	_bump("points", points)
	if new_level == 4:
		_bump("level4", 1)
	if special:
		special_merges += 1
		_bump("special", 1)
	check_achievements()
	save_progress()

func record_game() -> void:
	_bump("games", 1)
	check_achievements()
	save_progress()

# --- Daily missions -----------------------------------------------------------

func today() -> String:
	return today_override if today_override != "" else Time.get_date_string_from_system()

## New mission set when the date moves forward. If the device clock moves back,
## the current set is kept, so changing the date can't re-roll or re-claim missions.
func refresh_daily() -> void:
	var t := today()
	if t == daily.date or (daily.date != "" and t < daily.date):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(t)
	var pool: Array = ProgressData.MISSIONS.duplicate()
	var picked := []
	for i in ProgressData.MISSIONS_PER_DAY:
		var m: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		picked.append({"id": m.id, "progress": 0, "claimed": false})
	daily = {"date": t, "missions": picked}
	save_progress()

func mission_def(id: String) -> Dictionary:
	for m in ProgressData.MISSIONS:
		if m.id == id:
			return m
	return {}

func missions() -> Array:
	refresh_daily()
	return daily.missions

func claim_mission(id: String) -> bool:
	refresh_daily()
	for m in daily.missions:
		if m.id != id or m.claimed:
			continue
		var def := mission_def(id)
		if m.progress < def.target:
			return false
		if grant("mission:%s:%s" % [daily.date, id], def.reward):
			m.claimed = true
			save_progress()
			return true
	return false

func claimable_missions() -> int:
	return missions().filter(func(m): return not m.claimed and m.progress >= mission_def(m.id).target).size()

func _bump(stat: String, amount: int) -> void:
	refresh_daily()
	for m in daily.missions:
		var def := mission_def(m.id)
		if def.get("stat") == stat:
			m.progress = mini(m.progress + amount, def.target)

# --- Achievements -------------------------------------------------------------

func stat_value(stat: String) -> int:
	match stat:
		"total_merges":
			return GameState.total_merges
		"levels_completed":
			return levels_completed()
		"three_star_levels":
			return levels.values().filter(func(l): return l.stars >= 3).size()
		"special_merges":
			return special_merges
		"best_score":
			var b := 0
			for v in GameState.bests.values():
				b = maxi(b, v)
			for l in levels.values():
				b = maxi(b, l.score)
			return b
	return 0

func check_achievements() -> void:
	for def in ProgressData.ACHIEVEMENTS:
		if achievements.has(def.id) or stat_value(def.stat) < def.target:
			continue
		achievements[def.id] = true
		grant("ach:" + def.id, {"coins": def.coins})
		achievement_unlocked.emit(def)
	_refresh_cosmetics()

# --- Cosmetics ----------------------------------------------------------------

func is_owned(id: String) -> bool:
	return id in owned or (has_node("/root/Monetization") and get_node("/root/Monetization").cosmetic_entitled(id))

func buy_cosmetic(id: String) -> bool:
	var it := Cosmetics.get_item(id)
	if it.is_empty() or is_owned(id) or not it.unlock.has("coins"):
		return false
	if not spend(it.unlock.coins, "cosmetic:" + id):
		return false
	owned.append(id)
	save_progress()
	return true

func select_cosmetic(id: String) -> bool:
	var it := Cosmetics.get_item(id)
	if it.is_empty() or not is_owned(id):
		return false
	selected[it.type] = id
	save_progress()
	return true

func _refresh_cosmetics() -> void:
	for it in Cosmetics.ITEMS:
		if is_owned(it.id):
			continue
		var u: Dictionary = it.unlock
		if u.is_empty() or (u.has("stars") and total_stars() >= u.stars) \
				or (u.has("achievement") and achievements.has(u.achievement)):
			owned.append(it.id)

# --- Collection ---------------------------------------------------------------------

## Marks an object as seen in play. Returns true (and saves, and emits) the first time only.
func discover(theme: String, level: int) -> bool:
	var id := Themes.object_id(theme, level)
	if discovered.has(id) or not Themes.is_valid(theme):
		return false
	discovered[id] = true
	save_progress()
	object_discovered.emit(Themes.object(theme, level))
	return true

func is_discovered(theme: String, level: int) -> bool:
	return discovered.has(Themes.object_id(theme, level))

## {found, total, percent} for one theme.
func theme_progress(theme: String) -> Dictionary:
	var found := 0
	for l in range(1, OrbData.MAX_LEVEL + 1):
		if is_discovered(theme, l):
			found += 1
	return {"found": found, "total": OrbData.MAX_LEVEL, "percent": roundi(100.0 * found / OrbData.MAX_LEVEL)}

# --- Save / load ----------------------------------------------------------------

func load_progress() -> void:
	coins = 0
	claimed = {}
	history = []
	levels = {}
	unlocked = 1
	daily = {"date": "", "missions": []}
	achievements = {}
	special_merges = 0
	owned = []
	selected = Cosmetics.DEFAULTS.duplicate()
	discovered = {}
	var cfg := ConfigFile.new()
	var err := cfg.load(save_path)
	if err != OK:
		if err != ERR_FILE_NOT_FOUND:
			push_warning("progress file unreadable (%s), starting fresh" % error_string(err))
		_refresh_cosmetics()
		return
	var ver: Variant = cfg.get_value("meta", "version", VERSION)
	if typeof(ver) == TYPE_INT and ver > VERSION:
		push_warning("progress file is from a newer version (%d); reading known fields" % ver)
	coins = maxi(_read(cfg, "wallet", "coins", TYPE_INT, 0), 0)
	for k in _read(cfg, "wallet", "claimed", TYPE_ARRAY, []):
		if typeof(k) == TYPE_STRING:
			claimed[k] = true
	history = _read(cfg, "wallet", "history", TYPE_ARRAY, [])
	var lv: Dictionary = _read(cfg, "campaign", "levels", TYPE_DICTIONARY, {})
	for id in lv:
		var l: Variant = lv[id]
		if typeof(l) == TYPE_DICTIONARY and not Levels.get_by_id(str(id)).is_empty():
			levels[str(id)] = {"stars": clampi(int(l.get("stars", 1)), 1, 3), "score": maxi(int(l.get("score", 0)), 0)}
	unlocked = clampi(_read(cfg, "campaign", "unlocked", TYPE_INT, 1), 1, Levels.COUNT)
	var d: Dictionary = _read(cfg, "daily", "state", TYPE_DICTIONARY, {})
	if typeof(d.get("date")) == TYPE_STRING and typeof(d.get("missions")) == TYPE_ARRAY:
		daily = {"date": d.date, "missions": d.missions.filter(func(m):
			return typeof(m) == TYPE_DICTIONARY and not mission_def(str(m.get("id", ""))).is_empty())}
	for a in _read(cfg, "achievements", "unlocked", TYPE_ARRAY, []):
		if typeof(a) == TYPE_STRING:
			achievements[a] = true
	special_merges = maxi(_read(cfg, "stats", "special_merges", TYPE_INT, 0), 0)
	var known := Themes.all_ids()
	for id in _read(cfg, "collection", "discovered", TYPE_ARRAY, []):
		if typeof(id) == TYPE_STRING and id in known:
			discovered[id] = true
	owned = _read(cfg, "cosmetics", "owned", TYPE_ARRAY, []).filter(func(x):
		return typeof(x) == TYPE_STRING and not Cosmetics.get_item(x).is_empty())
	var sel: Dictionary = _read(cfg, "cosmetics", "selected", TYPE_DICTIONARY, {})
	_refresh_cosmetics()
	for t in sel:
		if Cosmetics.TYPES.has(t) and is_owned(str(sel[t])):
			selected[t] = sel[t]

func save_progress() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("wallet", "coins", coins)
	cfg.set_value("wallet", "claimed", claimed.keys())
	cfg.set_value("wallet", "history", history)
	cfg.set_value("campaign", "levels", levels)
	cfg.set_value("campaign", "unlocked", unlocked)
	cfg.set_value("daily", "state", daily)
	cfg.set_value("achievements", "unlocked", achievements.keys())
	cfg.set_value("stats", "special_merges", special_merges)
	cfg.set_value("cosmetics", "owned", owned)
	cfg.set_value("cosmetics", "selected", selected)
	cfg.set_value("collection", "discovered", discovered.keys())
	var err := cfg.save(save_path)
	if err != OK:
		push_warning("could not save progress: %s" % error_string(err))
	return err == OK

func _read(cfg: ConfigFile, section: String, key: String, type: int, default: Variant) -> Variant:
	var v: Variant = cfg.get_value(section, key, default)
	return v if typeof(v) == type else default
