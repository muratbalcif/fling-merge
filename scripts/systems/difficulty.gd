## Difficulty profiles. "normal" reproduces the original Classic balance.
class_name Difficulty

const DEFAULT := "normal"
const PROFILES := {
	"easy": {"name": "Easy", "level_weights": [3.0, 2.0, 1.0], "special_chance": 0.12,
			"score_mult": 0.8, "target_mult": 0.75},
	"normal": {"name": "Normal", "level_weights": [1.0, 1.0, 1.0], "special_chance": 0.08,
			"score_mult": 1.0, "target_mult": 1.0},
	"hard": {"name": "Hard", "level_weights": [1.0, 1.0, 1.5], "special_chance": 0.05,
			"score_mult": 1.25, "target_mult": 1.25},
}

static func get_profile(id: String) -> Dictionary:
	return PROFILES.get(id, PROFILES[DEFAULT])
