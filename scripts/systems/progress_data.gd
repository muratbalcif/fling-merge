## Daily mission templates and achievements. stat names are counted by Progress.
class_name ProgressData

const MISSIONS_PER_DAY := 3
const MISSIONS := [
	{"id": "merges15", "text": "Perform 15 merges", "stat": "merges", "target": 15, "reward": {"coins": 30}},
	{"id": "points500", "text": "Earn 500 points", "stat": "points", "target": 500, "reward": {"coins": 40}},
	{"id": "games3", "text": "Play 3 games", "stat": "games", "target": 3, "reward": {"coins": 20}},
	{"id": "lv4x5", "text": "Create five level-4 orbs", "stat": "level4", "target": 5, "reward": {"coins": 35}},
	{"id": "levels2", "text": "Complete 2 campaign levels", "stat": "levels", "target": 2, "reward": {"coins": 40}},
	{"id": "special3", "text": "Merge 3 special orbs", "stat": "special", "target": 3, "reward": {"coins": 30, "undo": 1}},
]

## stat: total_merges, levels_completed, three_star_levels, special_merges, best_score
const ACHIEVEMENTS := [
	{"id": "first_merge", "name": "First Merge", "text": "Merge two orbs", "stat": "total_merges", "target": 1, "coins": 10},
	{"id": "first_level", "name": "First Level", "text": "Complete a campaign level", "stat": "levels_completed", "target": 1, "coins": 15},
	{"id": "merges_100", "name": "Merge Fan", "text": "100 total merges", "stat": "total_merges", "target": 100, "coins": 50},
	{"id": "merges_1000", "name": "Merge Master", "text": "1,000 total merges", "stat": "total_merges", "target": 1000, "coins": 200},
	{"id": "first_three_star", "name": "Perfect!", "text": "Get 3 stars on a level", "stat": "three_star_levels", "target": 1, "coins": 25},
	{"id": "levels_10", "name": "Explorer", "text": "Complete 10 levels", "stat": "levels_completed", "target": 10, "coins": 60},
	{"id": "levels_50", "name": "Adventurer", "text": "Complete 50 levels", "stat": "levels_completed", "target": 50, "coins": 200},
	{"id": "levels_100", "name": "Legend", "text": "Complete all 100 levels", "stat": "levels_completed", "target": 100, "coins": 500},
	{"id": "first_special", "name": "Special Touch", "text": "Merge a special orb", "stat": "special_merges", "target": 1, "coins": 15},
	{"id": "high_score", "name": "High Scorer", "text": "Score 500 in one game", "stat": "best_score", "target": 500, "coins": 75},
]

# --- Player XP / level (data-driven) ------------------------------------------------
## XP per real event. Events with an id pay once (guarded by Progress.claimed, "xp:" + id).
## The ids mirror the coin-reward ids, so old saves can be credited (see Progress._backfill_xp).
const XP := {
	"level": 40,        # first clear of an Adventure level      (id "level:<level id>")
	"star": 15,         # each new Adventure star                (id "star:<level id>:<n>")
	"ach": 75,          # achievement unlocked                   (id "ach:<achievement id>")
	"mission": 25,      # daily mission claimed                  (id "mission:<date>:<id>")
	"mode_level": 30,   # first clear of a mode level            (id "mode_level:<mode>:<n>")
	"discover": 10,     # new collection object                  (id "discover:<object id>")
	"game": 5,          # any finished game (no id: once per game by nature)
	"game_per_points": 100,  # +1 XP per this many points in that game
	"game_cap": 25,     # max XP for one game (base + points)
}
## XP needed to go from level n to n+1: LEVEL_XP_BASE + LEVEL_XP_STEP * (n - 1).
const LEVEL_XP_BASE := 100
const LEVEL_XP_STEP := 40
## Level-up rewards, paid once per level. Levels not listed get LEVEL_REWARD_DEFAULT.
const LEVEL_REWARDS := {5: {"coins": 50}, 10: {"coins": 100, "bomb": 1}, 20: {"coins": 200, "shuffle": 1}}
const LEVEL_REWARD_DEFAULT := {"coins": 15}
