## Autoload: current run (mode, score, combo, game over) and persistent save data.
extends Node

signal score_changed(score: int)
signal combo_changed(combo: int)
signal game_over(score: int, best: int)

const COMBO_WINDOW := 1.5
const SAVE_VERSION := 3  # 1: [score] best, 2: [stats], 3: adds [meta] version
const DEFAULT_POWERUPS := {"undo": 3, "bomb": 2, "slow": 2, "shuffle": 2}

## Tests point this at a throwaway file.
var save_path := "user://save.cfg"

# Run selection (set by the menu via start()).
var mode_id := "classic"
var challenge_id := ""
var difficulty := Difficulty.DEFAULT  # of the current run; Adventure levels bring their own
var score_mult := 1.0

# Current run.
var score := 0
var combo := 0
var is_over := false
var end_reason := ""  # title shown on the end panel
var end_info := {}    # extra end-screen data from GameMode.on_won (stars, coins, next level)
var return_page := "" # menu page to open when leaving a game ("campaign" after a level)
var _combo_left := 0.0

# Persistent data.
var bests := {"classic": 0, "time_attack": 0, "relax": 0, "fruit_rain": 0, "conveyor": 0, "board": 0, "target_hunt": 0}
## Per mode: played, won, best, merges, rewards (coins), level (highest unlocked level, 1-based).
var mode_stats := {}
var games_played := 0
var total_merges := 0
var total_score := 0
var challenges_completed: Array = []
var rewards_claimed: Array = []
var powerups := DEFAULT_POWERUPS.duplicate()
var volume := 1.0
var muted := false
var haptics := true
var theme_id := Themes.DEFAULT  # selected merge-object theme (visual only)
var reduced_motion := false
var language := ""  # "" = device language, else "en"/"tr"
var chosen_difficulty := Difficulty.DEFAULT  # the player's choice, used by every mode without its own
var onboarding_done := false
var intro_done := false  # first-launch intro screens (Splash -> Intro -> Menu)

## Best score of the current mode (modes without a best, like challenges, read 0).
var best: int:
	get:
		return bests.get(mode_id, 0)
	set(v):
		if bests.has(mode_id):
			bests[mode_id] = maxi(v, 0)

func _ready() -> void:
	load_stats()

func start(mode: String, challenge := "", diff := Difficulty.DEFAULT) -> void:
	mode_id = mode
	challenge_id = challenge
	difficulty = diff
	score_mult = Difficulty.get_profile(diff).score_mult

func choose_difficulty(id: String) -> void:
	if Difficulty.PROFILES.has(id) and id != chosen_difficulty:
		chosen_difficulty = id
		save_stats()

# Physics tick keeps combo timing in step with the merges that drive it.
func _physics_process(delta: float) -> void:
	if combo > 0:
		_combo_left -= delta
		if _combo_left <= 0.0:
			combo = 0
			combo_changed.emit(combo)

## Registers a merge; returns the points actually awarded (after combo and difficulty).
func add_merge(base_points: int) -> int:
	if is_over:
		return 0
	combo += 1
	_combo_left = COMBO_WINDOW
	combo_changed.emit(combo)
	var pts: int = roundi(maxi(base_points, 0) * combo * score_mult)
	score += pts
	total_merges += 1
	total_score += pts
	score_changed.emit(score)
	if bests.has(mode_id) and score > best:
		best = score
		save_stats()  # new record: persist right away
	return pts

func trigger_game_over() -> void:
	if is_over:
		return
	is_over = true
	games_played += 1
	best = maxi(best, score)
	save_stats()
	game_over.emit(score, best)

## Rewarded "continue": the run goes on after a confirmed ad reward (score kept).
func resume_after_continue() -> void:
	is_over = false
	end_reason = ""
	end_info = {}

## Marks a challenge done; its reward is granted only the first time.
func complete_challenge(id: String, reward: Dictionary) -> void:
	if id not in challenges_completed:
		challenges_completed.append(id)
	if id not in rewards_claimed:
		rewards_claimed.append(id)
		for k in reward:
			powerups[k] = powerups.get(k, 0) + int(reward[k])
	save_stats()

func reset() -> void:
	score = 0
	combo = 0
	_combo_left = 0.0
	is_over = false
	end_reason = ""
	end_info = {}
	score_changed.emit(score)
	combo_changed.emit(combo)

func load_stats() -> void:
	bests = {"classic": 0, "time_attack": 0, "relax": 0, "fruit_rain": 0, "conveyor": 0, "board": 0, "target_hunt": 0}
	mode_stats = {}
	games_played = 0
	total_merges = 0
	total_score = 0
	challenges_completed = []
	rewards_claimed = []
	powerups = DEFAULT_POWERUPS.duplicate()
	volume = 1.0
	muted = false
	haptics = true
	reduced_motion = false
	language = ""
	chosen_difficulty = Difficulty.DEFAULT
	onboarding_done = false
	intro_done = false
	var cfg := ConfigFile.new()
	var err := cfg.load(save_path)
	if err == ERR_FILE_NOT_FOUND:
		return
	if err != OK:
		push_warning("save file unreadable (%s), starting fresh" % error_string(err))
		return
	# "stats/best" is the Classic best (Phase 1 layout); "score/best" is the v1 layout.
	bests.classic = maxi(_read_int(cfg, "best"), _read_int(cfg, "best", "score"))
	bests.time_attack = _read_int(cfg, "best_time_attack")
	bests.relax = _read_int(cfg, "best_relax")
	games_played = _read_int(cfg, "games_played")
	total_merges = _read_int(cfg, "total_merges")
	total_score = _read_int(cfg, "total_score")
	challenges_completed = _read_ids(cfg, "completed")
	rewards_claimed = _read_ids(cfg, "claimed")
	for k in DEFAULT_POWERUPS:
		powerups[k] = _read_int(cfg, k, "powerups", DEFAULT_POWERUPS[k])
	var v: Variant = cfg.get_value("audio", "volume", 1.0)
	volume = clampf(float(v), 0.0, 1.0) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 1.0
	muted = cfg.get_value("audio", "muted", false) == true
	haptics = cfg.get_value("settings", "haptics", true) != false
	var th: Variant = cfg.get_value("settings", "theme", Themes.DEFAULT)
	theme_id = th if typeof(th) == TYPE_STRING and Themes.is_valid(th) else Themes.DEFAULT
	reduced_motion = cfg.get_value("settings", "reduced_motion", false) == true
	var lang: Variant = cfg.get_value("settings", "language", "")
	language = lang if lang in L.LANGS else ""
	var diff: Variant = cfg.get_value("settings", "difficulty", Difficulty.DEFAULT)
	chosen_difficulty = diff if typeof(diff) == TYPE_STRING and Difficulty.PROFILES.has(diff) else Difficulty.DEFAULT
	# Saves from before onboarding existed belong to returning players: don't show it to them.
	onboarding_done = cfg.get_value("settings", "onboarding_done", games_played > 0) == true
	intro_done = cfg.get_value("settings", "intro_done", games_played > 0) == true
	_load_mode_stats(cfg)

## Returns false (and warns) if the file could not be written.
func save_stats() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	cfg.set_value("stats", "best", bests.classic)
	cfg.set_value("stats", "best_time_attack", bests.time_attack)
	cfg.set_value("stats", "best_relax", bests.relax)
	cfg.set_value("stats", "games_played", games_played)
	cfg.set_value("stats", "total_merges", total_merges)
	cfg.set_value("stats", "total_score", total_score)
	cfg.set_value("challenges", "completed", challenges_completed)
	cfg.set_value("challenges", "claimed", rewards_claimed)
	for k in powerups:
		cfg.set_value("powerups", k, powerups[k])
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("settings", "haptics", haptics)
	cfg.set_value("settings", "theme", theme_id)
	cfg.set_value("settings", "reduced_motion", reduced_motion)
	cfg.set_value("settings", "language", language)
	cfg.set_value("settings", "difficulty", chosen_difficulty)
	cfg.set_value("settings", "onboarding_done", onboarding_done)
	cfg.set_value("settings", "intro_done", intro_done)
	for id in mode_stats:
		cfg.set_value("mode_stats", id, mode_stats[id])
	var err := cfg.save(save_path)
	if err != OK:
		push_warning("could not save stats: %s" % error_string(err))
	return err == OK

# --- Per-mode statistics ---------------------------------------------------------------

const MODE_STAT_KEYS := ["played", "won", "best", "merges", "rewards", "level"]

func mode_stat(id: String) -> Dictionary:
	if not mode_stats.has(id):
		mode_stats[id] = {"played": 0, "won": 0, "best": 0, "merges": 0, "rewards": 0, "level": 1}
	return mode_stats[id]

## One finished game of a mode. level_done: the level just cleared (unlocks the next).
func record_mode_result(id: String, final_score: int, won: bool, merges: int, coins := 0, level_done := 0) -> void:
	var s := mode_stat(id)
	s.played += 1
	s.won += 1 if won else 0
	s.best = maxi(s.best, final_score)
	s.merges += maxi(merges, 0)
	s.rewards += maxi(coins, 0)
	if won and level_done > 0:
		s.level = maxi(s.level, level_done + 1)
	if bests.has(id):
		bests[id] = maxi(bests[id], final_score)
	save_stats()

## Older saves have no [mode_stats]: seed it from the existing bests (nothing is lost).
func _load_mode_stats(cfg: ConfigFile) -> void:
	for id in bests:
		if not cfg.has_section_key("mode_stats", id):
			if bests[id] > 0:
				mode_stat(id).best = bests[id]
			continue
		var v: Variant = cfg.get_value("mode_stats", id)
		if typeof(v) != TYPE_DICTIONARY:
			continue
		var s := mode_stat(id)
		for k in MODE_STAT_KEYS:
			if typeof(v.get(k)) in [TYPE_INT, TYPE_FLOAT]:
				s[k] = maxi(int(v[k]), 1 if k == "level" else 0)
		bests[id] = maxi(bests[id], s.best)

# Corrupted or wrong-typed values fall back to the default instead of crashing.
func _read_int(cfg: ConfigFile, key: String, section := "stats", default := 0) -> int:
	var v: Variant = cfg.get_value(section, key, default)
	return maxi(int(v), 0) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else default

func _read_ids(cfg: ConfigFile, key: String) -> Array:
	var v: Variant = cfg.get_value("challenges", key, [])
	if typeof(v) != TYPE_ARRAY:
		return []
	return v.filter(func(x): return typeof(x) == TYPE_STRING)
