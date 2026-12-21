## Merge-object themes. Pure data + lookups: the merge engine only compares (theme, level),
## so a new theme is one more DATA entry (and its sprites), with no change to merge logic.
## Physics radius and score come from OrbData per level; themes only change visuals and sound.
class_name Themes

const DEFAULT := "classic"
const ORDER := ["classic", "fruit", "drink", "sweet", "animal"]
const ART_DIR := "res://assets/themes/"

## Per theme: name, tagline, background gradient, accent, background decor, particle sprite,
## merge sound event, and 7 objects (name, color for effects, visual scale vs. physics radius).
const DATA := {
	"classic": {
		"name": "Classic", "tagline": "The original numbered orbs",
		"bg": ["#2A1F6E", "#120A3A"], "accent": "#FFC93C", "decor": "dots",
		"particle": "", "sound": "merge",
		"objects": [["Orb 1", "", 1.0], ["Orb 2", "", 1.0], ["Orb 3", "", 1.0], ["Orb 4", "", 1.0],
				["Orb 5", "", 1.0], ["Orb 6", "", 1.0], ["Orb 7", "", 1.0]],
	},
	"fruit": {
		"name": "Fruit Merge", "tagline": "Juicy fruits, from berry to melon",
		"bg": ["#FF7A6B", "#6E1846"], "accent": "#FFE066", "decor": "leaves",
		"particle": "drop", "sound": "merge_fruit",
		"objects": [["Strawberry", "#FF3B5C", 1.22], ["Grapes", "#8E4CE0", 1.22], ["Orange", "#FF9A1F", 1.18],
				["Apple", "#E8303A", 1.2], ["Banana", "#FFD93B", 1.2], ["Pineapple", "#FFC23A", 1.22],
				["Watermelon", "#3FBF4A", 1.2]],
	},
	"drink": {
		"name": "Drink Merge", "tagline": "Sip, fizz and pop",
		"bg": ["#38C6E8", "#12306E"], "accent": "#FF7AA8", "decor": "bubbles",
		"particle": "bubble", "sound": "merge_drink",
		"objects": [["Water", "#7FD3FF", 1.22], ["Juice", "#FF9A2F", 1.22], ["Lemonade", "#FFE45C", 1.22],
				["Soda", "#FF4058", 1.22], ["Milkshake", "#FF8FC8", 1.24], ["Bubble Tea", "#D9A06B", 1.24],
				["Special Drink", "#A779FF", 1.24]],
	},
	"sweet": {
		"name": "Sweet Merge", "tagline": "A bakery full of treats",
		"bg": ["#FF9CCB", "#6A1F6E"], "accent": "#FFF1A8", "decor": "sprinkles",
		"particle": "sprinkle", "sound": "merge_sweet",
		"objects": [["Candy", "#FF5FA8", 1.18], ["Cookie", "#D99A55", 1.16], ["Donut", "#FF7DB5", 1.16],
				["Cupcake", "#FFB3D9", 1.22], ["Ice Cream", "#8FF0C8", 1.22], ["Cake", "#FF6FA8", 1.2],
				["Mega Cake", "#A779FF", 1.24]],
	},
	"animal": {
		"name": "Animal Merge", "tagline": "Cute critters to collect",
		"bg": ["#7BD96A", "#165B4A"], "accent": "#FFD23F", "decor": "paws",
		"particle": "heart", "sound": "merge_animal",
		"objects": [["Cat", "#FFB15C", 1.18], ["Rabbit", "#F5F0FF", 1.22], ["Panda", "#FAFAFF", 1.18],
				["Fox", "#FF7A2F", 1.2], ["Bear", "#A8673A", 1.18], ["Lion", "#FFC23A", 1.2],
				["Starhorn", "#E8DCFF", 1.24]],
	},
}

static var _tex := {}

static func is_valid(theme: String) -> bool:
	return DATA.has(theme)

static func info(theme: String) -> Dictionary:
	return DATA.get(theme, DATA[DEFAULT])

static func object_id(theme: String, level: int) -> String:
	return "%s_%d" % [theme, level]

## Full object definition for (theme, level).
static func object(theme: String, level: int) -> Dictionary:
	var t := info(theme)
	var lvl := clampi(level, 1, OrbData.MAX_LEVEL)
	var o: Array = t.objects[lvl - 1]
	var color: Color = OrbData.get_level(lvl).color if o[1] == "" else Color(o[1])
	return {
		"id": object_id(theme, lvl), "theme": theme, "name": o[0], "level": lvl,
		"texture": "" if theme == DEFAULT else "%s%s/%s.png" % [ART_DIR, theme, object_id(theme, lvl)],
		"radius": OrbData.get_level(lvl).radius, "scale": o[2], "color": color,
		"particle": t.particle, "sound": t.sound,
	}

## The object two matching objects merge into; empty at the top level.
static func next_object(theme: String, level: int) -> Dictionary:
	return {} if level >= OrbData.MAX_LEVEL else object(theme, level + 1)

static func all_ids() -> Array:
	var out := []
	for t in ORDER:
		for l in range(1, OrbData.MAX_LEVEL + 1):
			out.append(object_id(t, l))
	return out

## Cached sprite (null for Classic, which is drawn in code).
static func texture(theme: String, level: int) -> Texture2D:
	if theme == DEFAULT or not DATA.has(theme):
		return null
	var key := object_id(theme, level)
	if not _tex.has(key):
		_tex[key] = load(object(theme, level).texture)
	return _tex[key]

static func particle_texture(theme: String) -> Texture2D:
	var p: String = info(theme).particle
	if p == "":
		return null
	var key := "p_" + p
	if not _tex.has(key):
		_tex[key] = load("%sparticles/%s.png" % [ART_DIR, p])
	return _tex[key]

## Background: theme gradient with its decor pattern (deterministic, drawn once).
static func draw_background(ci: CanvasItem, rect: Rect2, theme: String) -> void:
	var t := info(theme)
	Design.draw_vgradient(ci, rect, Color(t.bg[0]), Color(t.bg[1]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(theme)
	var col := Color(1, 1, 1, 0.07)
	for i in 70:
		var p := rect.position + Vector2(rng.randf() * rect.size.x, rng.randf() * rect.size.y)
		var s := rng.randf_range(6, 16)
		var a := rng.randf() * TAU
		match t.decor:
			"leaves":
				ci.draw_set_transform(p, a, Vector2(1.0, 0.45))
				ci.draw_circle(Vector2.ZERO, s, col)
				ci.draw_set_transform(Vector2.ZERO)
			"bubbles":
				ci.draw_arc(p, s, 0, TAU, 20, col, 2.5, true)
			"sprinkles":
				var d := Vector2(cos(a), sin(a)) * s * 0.6
				ci.draw_line(p - d, p + d, Color(Color.from_hsv(rng.randf(), 0.5, 1.0), 0.16), 5.0, true)
			"paws":
				ci.draw_circle(p, s * 0.55, col)
				for k in 3:
					ci.draw_circle(p + Vector2((k - 1) * s * 0.55, -s * 0.75), s * 0.22, col)
			_:
				ci.draw_circle(p, 1.5, Color(1, 1, 1, 0.05))
