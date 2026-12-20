## Cosmetic items. Purely visual: nothing here touches physics or scoring.
## unlock: {} = free, {coins: n} = buy, {stars: n} / {achievement: id} = earned automatically.
class_name Cosmetics

const TYPES := {"orb": "Orb Skins", "jar": "Jar Themes", "bg": "Backgrounds", "trail": "Trails"}
const DEFAULTS := {"orb": "orb_default", "jar": "jar_default", "bg": "bg_default", "trail": "trail_none"}
const ITEMS := [
	{"id": "orb_default", "type": "orb", "name": "Classic", "unlock": {}},
	{"id": "orb_pastel", "type": "orb", "name": "Pastel", "unlock": {"coins": 150}},
	{"id": "orb_neon", "type": "orb", "name": "Neon", "unlock": {"stars": 30}},
	{"id": "jar_default", "type": "jar", "name": "Glass", "unlock": {}},
	{"id": "jar_gold", "type": "jar", "name": "Gold Rim", "unlock": {"achievement": "levels_10"}},
	{"id": "bg_default", "type": "bg", "name": "Night", "unlock": {}},
	{"id": "bg_sunset", "type": "bg", "name": "Sunset", "unlock": {"coins": 200}},
	{"id": "trail_none", "type": "trail", "name": "None", "unlock": {}},
	{"id": "trail_sparkle", "type": "trail", "name": "Sparkle", "unlock": {"stars": 15}},
]

static func get_item(id: String) -> Dictionary:
	for it in ITEMS:
		if it.id == id:
			return it
	return {}

static func selected(type: String) -> String:
	return Progress.selected.get(type, DEFAULTS[type])

static func orb_color(c: Color) -> Color:
	match selected("orb"):
		"orb_pastel":
			return c.lerp(Color.WHITE, 0.4)
		"orb_neon":
			return Color.from_hsv(c.h, 1.0, 1.0)
	return c

static func jar_color() -> Color:
	return Color("#FFD23F") if selected("jar") == "jar_gold" else Color(1, 1, 1, 0.55)

static func bg_color() -> Color:
	return Color("#3A1B3F") if selected("bg") == "bg_sunset" else Color("#1B1446")

static func has_trail() -> bool:
	return selected("trail") == "trail_sparkle"
