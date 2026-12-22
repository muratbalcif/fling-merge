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
	# expanded set: every goal reads a real, saved statistic (see Progress.stat_value)
	{"id": "games_1", "name": "First Game", "text": "Finish a game", "stat": "games_played", "target": 1, "coins": 10},
	{"id": "games_25", "name": "Regular", "text": "Play 25 games", "stat": "games_played", "target": 25, "coins": 60},
	{"id": "games_100", "name": "Dedicated", "text": "Play 100 games", "stat": "games_played", "target": 100, "coins": 200},
	{"id": "merges_5000", "name": "Merge Legend", "text": "5,000 total merges", "stat": "total_merges", "target": 5000, "coins": 400},
	{"id": "score_2000", "name": "Score Hunter", "text": "Score 2,000 in one game", "stat": "best_score", "target": 2000, "coins": 120},
	{"id": "score_5000", "name": "Score Champion", "text": "Score 5,000 in one game", "stat": "best_score", "target": 5000, "coins": 250},
	{"id": "stars_30", "name": "Star Collector", "text": "Earn 30 stars", "stat": "total_stars", "target": 30, "coins": 80},
	{"id": "stars_150", "name": "Star Hoarder", "text": "Earn 150 stars", "stat": "total_stars", "target": 150, "coins": 250},
	{"id": "stars_300", "name": "Superstar", "text": "Earn all 300 stars", "stat": "total_stars", "target": 300, "coins": 600},
	{"id": "three_star_10", "name": "Perfectionist", "text": "Get 3 stars on 10 levels", "stat": "three_star_levels", "target": 10, "coins": 100},
	{"id": "special_25", "name": "Special Mixer", "text": "Merge 25 special orbs", "stat": "special_merges", "target": 25, "coins": 80},
	{"id": "discover_10", "name": "Curious", "text": "Discover 10 objects", "stat": "discovered", "target": 10, "coins": 50},
	{"id": "discover_35", "name": "Collector", "text": "Discover all 35 objects", "stat": "discovered", "target": 35, "coins": 300},
	{"id": "theme_complete", "name": "Full Set", "text": "Complete a whole theme", "stat": "themes_completed", "target": 1, "coins": 100},
	{"id": "missions_10", "name": "On a Mission", "text": "Claim 10 daily missions", "stat": "missions_claimed", "target": 10, "coins": 80},
	{"id": "missions_50", "name": "Mission Expert", "text": "Claim 50 daily missions", "stat": "missions_claimed", "target": 50, "coins": 250},
	{"id": "challenges_3", "name": "Challenger", "text": "Complete 3 challenges", "stat": "challenges", "target": 3, "coins": 100},
	{"id": "player_10", "name": "Rising Star", "text": "Reach player level 10", "stat": "player_level", "target": 10, "coins": 150},
]
## Awards page groups, in order: [title, stats shown in it].
const ACHIEVEMENT_GROUPS := [
	["Playing", ["games_played", "best_score"]],
	["Merging", ["total_merges", "special_merges"]],
	["Adventure", ["levels_completed", "three_star_levels", "total_stars", "challenges"]],
	["Collection", ["discovered", "themes_completed"]],
	["Dedication", ["missions_claimed", "player_level"]],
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
