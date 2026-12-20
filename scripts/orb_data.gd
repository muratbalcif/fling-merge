## All orb level data in one place. Index 0 = level 1.
class_name OrbData

const LEVELS := [
	{"radius": 17.0, "color": Color("#FF5D8F"), "points": 1},
	{"radius": 22.0, "color": Color("#FF9A3C"), "points": 3},
	{"radius": 28.0, "color": Color("#FFD23F"), "points": 6},
	{"radius": 35.0, "color": Color("#3EE6C1"), "points": 10},
	{"radius": 43.0, "color": Color("#4DA8FF"), "points": 15},
	{"radius": 52.0, "color": Color("#A779FF"), "points": 21},
	{"radius": 64.0, "color": Color("#FFD23F"), "points": 50},
]
const MAX_LEVEL := 7
const MAX_MERGE_BONUS := 200  # two level-7 orbs vanish for this

static func get_level(level: int) -> Dictionary:
	return LEVELS[level - 1]

## Special orb types. "weight" = relative spawn chance among specials.
## "level" fixes the size; otherwise a normal spawn level is rolled.
const SPECIALS := {
	"bomb": {"name": "Bomb", "weight": 1.0, "level": 2, "blast_radius": 85.0},
	"rainbow": {"name": "Rainbow", "weight": 1.0, "level": 1},
	"heavy": {"name": "Heavy", "weight": 1.5, "mass_mult": 4.0},
	"bonus": {"name": "Bonus", "weight": 1.5, "bonus": 25},
}
