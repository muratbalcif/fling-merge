## Cosmetic items. Purely visual: nothing here touches physics or scoring.
## unlock: {} = free, {coins: n} = buy; earned automatically: {stars: n}, {achievement: id},
## {level: n} (player level), {discover: object id} (collection).
## Profile items (avatar, frame, title) only change the profile look; the Style page lists TYPES.
class_name Cosmetics

const TYPES := {"orb": "Orb Skins", "jar": "Jar Themes", "bg": "Backgrounds", "trail": "Trails"}
const PROFILE_TYPES := {"avatar": "Avatars", "frame": "Frames", "title": "Titles"}
const DEFAULTS := {"orb": "orb_default", "jar": "jar_default", "bg": "bg_default", "trail": "trail_none",
		"avatar": "avatar_default", "frame": "frame_none", "title": "title_rookie"}
const ITEMS := [
	{"id": "orb_default", "type": "orb", "name": "Classic", "unlock": {}},
	{"id": "orb_pastel", "type": "orb", "name": "Pastel", "unlock": {"coins": 150}},
	{"id": "orb_neon", "type": "orb", "name": "Neon", "unlock": {}},
	{"id": "jar_default", "type": "jar", "name": "Glass", "unlock": {}},
	{"id": "jar_gold", "type": "jar", "name": "Gold Rim", "unlock": {}},
	{"id": "bg_default", "type": "bg", "name": "Night", "unlock": {}},
	{"id": "bg_sunset", "type": "bg", "name": "Sunset", "unlock": {}},
	{"id": "trail_none", "type": "trail", "name": "None", "unlock": {}},
	{"id": "trail_sparkle", "type": "trail", "name": "Sparkle", "unlock": {}},
	# Profile. Avatars: art = [theme, level] (a collection object) or "" (person icon).
	{"id": "avatar_default", "type": "avatar", "name": "Player", "unlock": {}, "art": ""},
	{"id": "avatar_orange", "type": "avatar", "name": "Orange", "unlock": {"discover": "fruit_3"}, "art": ["fruit", 3]},
	{"id": "avatar_cupcake", "type": "avatar", "name": "Cupcake", "unlock": {"discover": "sweet_4"}, "art": ["sweet", 4]},
	{"id": "avatar_soda", "type": "avatar", "name": "Soda", "unlock": {"discover": "drink_4"}, "art": ["drink", 4]},
	{"id": "avatar_fox", "type": "avatar", "name": "Fox", "unlock": {"discover": "animal_4"}, "art": ["animal", 4]},
	{"id": "avatar_watermelon", "type": "avatar", "name": "Watermelon", "unlock": {"level": 10}, "art": ["fruit", 7]},
	{"id": "frame_none", "type": "frame", "name": "Simple", "unlock": {}, "color": "#FF4F8B"},
	{"id": "frame_mint", "type": "frame", "name": "Mint", "unlock": {"level": 3}, "color": "#3EE6C1"},
	{"id": "frame_gold", "type": "frame", "name": "Gold", "unlock": {"level": 8}, "color": "#FFC93C"},
	{"id": "frame_rainbow", "type": "frame", "name": "Rainbow", "unlock": {"stars": 60}, "color": "rainbow"},
	{"id": "title_rookie", "type": "title", "name": "Rookie", "unlock": {}},
	{"id": "title_merge_fan", "type": "title", "name": "Merge Fan", "unlock": {"achievement": "merges_100"}},
	{"id": "title_explorer", "type": "title", "name": "Explorer", "unlock": {"achievement": "levels_10"}},
	{"id": "title_perfectionist", "type": "title", "name": "Perfectionist", "unlock": {"achievement": "first_three_star"}},
	{"id": "title_high_scorer", "type": "title", "name": "High Scorer", "unlock": {"achievement": "high_score"}},
	{"id": "title_legend", "type": "title", "name": "Legend", "unlock": {"achievement": "levels_100"}},
]

## Free ready-made looks on the Themes page: several cosmetics applied together.
const COLLECTIONS := [
	{"name": "Golden Collection", "description": "Gold Rim jar + Sunset background", "look": {"jar": "jar_gold", "bg": "bg_sunset"}},
	{"name": "Rainbow Collection", "description": "Neon orbs + Sparkle trail", "look": {"orb": "orb_neon", "trail": "trail_sparkle"}},
]

const RAINBOW := [Color("#FF5D8F"), Color("#FF9A3C"), Color("#FFD23F"), Color("#3EE6C1"), Color("#4DA8FF"), Color("#A779FF")]

## Player avatar with its frame (selected items unless ids are given). Used by home and profile.
static func draw_avatar(ci: CanvasItem, c: Vector2, r: float, avatar_id := "", frame_id := "") -> void:
	var av := get_item(avatar_id if avatar_id != "" else selected("avatar"))
	var fr := get_item(frame_id if frame_id != "" else selected("frame"))
	ci.draw_circle(c + Vector2(0, r * 0.1), r, Color(0, 0, 0, 0.3))
	var ring: String = fr.get("color", "#FF4F8B")
	if ring == "rainbow":
		for i in RAINBOW.size():
			ci.draw_arc(c, r * 0.92, TAU * i / 6.0, TAU * (i + 1) / 6.0, 10, RAINBOW[i], r * 0.18)
	else:
		ci.draw_circle(c, r, Color(ring))
		ci.draw_circle(c - Vector2(0, r * 0.06), r * 0.92, Color(ring).lightened(0.25))
	ci.draw_circle(c, r * 0.8, Design.SECONDARY)
	ci.draw_circle(c - Vector2(0, r * 0.1), r * 0.68, Design.SECONDARY.lightened(0.12))
	var art: Variant = av.get("art", "")
	if art is Array:
		HomeWidgets.draw_object(ci, c, r * 0.6, art[1], art[0])
	else:
		Icons.draw(ci, "profile", c, r, Design.TEXT)

static func title_name() -> String:
	return get_item(selected("title")).get("name", "Rookie")

## How an item unlocks, for locked rows ("Level 8", "60 stars", "Find Cupcake", achievement name).
static func unlock_text(it: Dictionary) -> String:
	var u: Dictionary = it.unlock
	if u.has("level"):
		return L.t("Lv %d") % u.level
	if u.has("stars"):
		return "★ %d" % u.stars
	if u.has("coins"):
		return "● %d" % u.coins
	if u.has("discover"):
		return L.t("Find %s") % L.t(str(it.name))
	if u.has("achievement"):
		for a in ProgressData.ACHIEVEMENTS:
			if a.id == u.achievement:
				return a.name
	return "Locked"

static func get_item(id: String) -> Dictionary:
	for it in ITEMS:
		if it.id == id:
			return it
	return {}

## Looks forced while an ItemPreview draws (type -> id); empty the rest of the time.
static var preview := {}

static func selected(type: String) -> String:
	if preview.has(type):
		return preview[type]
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
