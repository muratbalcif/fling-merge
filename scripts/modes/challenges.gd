## Challenge definitions. Objective keys (all optional, all must be met to win):
##   target_score, merges, min_level  -> goals
##   max_launches, time_limit         -> fail when exhausted
##   danger_grace                     -> seconds above the danger line before failing
## reward: power-up id -> count, granted on first completion only.
## Jar interior: x 160..380, top y 360, danger line y 420, bottom y 840.
class_name Challenges

const LIST := [
	{
		"id": "sharp_shooter", "name": "Sharp Shooter",
		"description": "Reach 100 points within 20 launches.",
		"seed": 1001, "objective": {"target_score": 100, "max_launches": 20},
		"reward": {"undo": 1}, "obstacles": [],
	},
	{
		"id": "big_blue", "name": "Big Blue",
		"description": "Create a level-5 orb. Watch the bumper!",
		"seed": 1002, "objective": {"min_level": 5},
		"reward": {"bomb": 1},
		"obstacles": [{"type": "bumper", "pos": Vector2(270, 600), "radius": 16, "strength": 350}],
	},
	{
		"id": "merge_ten", "name": "Merge Machine",
		"description": "Perform 10 merges around the spinner.",
		"seed": 1003, "objective": {"merges": 10},
		"reward": {"shuffle": 1},
		"obstacles": [{"type": "rotator", "pos": Vector2(270, 580), "size": Vector2(90, 10), "speed": 1.2}],
	},
	{
		"id": "rush_250", "name": "Rush Hour",
		"description": "Reach 250 points within 90 seconds. Break the crates.",
		"seed": 1004, "objective": {"target_score": 250, "time_limit": 90.0},
		"reward": {"slow": 1},
		"obstacles": [
			{"type": "breakable", "pos": Vector2(210, 560), "size": Vector2(44, 14), "health": 3},
			{"type": "breakable", "pos": Vector2(330, 560), "size": Vector2(44, 14), "health": 3},
		],
	},
	{
		"id": "clean_jar", "name": "Clean Jar",
		"description": "Reach 80 points without letting an orb rest above the danger line.",
		"seed": 1005, "objective": {"target_score": 80, "danger_grace": 0.3},
		"reward": {"undo": 1, "bomb": 1, "slow": 1, "shuffle": 1},
		"obstacles": [{"type": "wall", "pos": Vector2(190, 650), "size": Vector2(50, 10), "rotation": 0.5}],
	},
]

static func get_by_id(id: String) -> Dictionary:
	for c in LIST:
		if c.id == id:
			return c
	return {}
