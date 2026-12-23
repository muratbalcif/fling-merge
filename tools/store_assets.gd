## Dev tool: renders App Store / Google Play assets from the real game scenes.
## godot --path . res://tools/StoreAssets.tscn -- <out dir> <art dir> <set index>
## Runs as a scene (not --script) so autoloads exist before game classes compile.
## Run once per set; set 0 also renders the icons and the feature graphic.
## <art dir>: 1024 px theme sprites (python3 tools/gen_theme_art.py output, full size).
## Uses a throwaway demo save (never touches the player's save files).
extends Node

const BASE_H := 844.0  # the game's design height (project viewport 390x844, stretch expand)
## [file, page or scene, caption, subcaption]
const SHOTS := [
	["01_gameplay", "game", "Fling. Merge. Grow!", "Aim, launch and watch fruit combine"],
	["02_modes", "modes", "7 Ways to Play", "Fruit Rain, Merge Board, Conveyor & more"],
	["03_adventure", "campaign", "100 Adventure Levels", "Earn up to 3 stars on every level"],
	["04_board", "board", "Merge Board Puzzles", "Drag, match and chain big combos"],
	["05_themes", "themes", "Cute Themes to Collect", "Fruit, drinks, sweets and animals"],
	["06_profile", "profile", "Level Up Your Profile", "XP, awards, avatars and titles"],
]
## Turkish captions, same order as SHOTS (pass "tr" as the 4th arg).
const SHOTS_TR := [
	["Fırlat. Birleştir. Büyüt!", "Nişan al, fırlat, meyveleri birleştir"],
	["7 Farklı Oyun Modu", "Meyve Yağmuru, Birleştirme Tahtası ve fazlası"],
	["100 Macera Bölümü", "Her bölümde 3 yıldız topla"],
	["Birleştirme Bulmacaları", "Sürükle, eşleştir, dev kombolar yap"],
	["Sevimli Temalar", "Meyveler, içecekler, tatlılar ve hayvanlar"],
	["Profilini Geliştir", "XP, ödüller, avatarlar ve unvanlar"],
]
const TAGLINE := {"en": "Fling it. Merge it. Collect them all!", "tr": "Fırlat, birleştir, hepsini topla!"}
## [folder, width, height]
const SETS := [["appstore_6.9in", 1290, 2796], ["googleplay_phone", 1080, 1920]]

var out := ""
var lang := "en"
var art := ""
var _tex := {}

func _ready() -> void:
	await get_tree().process_frame  # root is still adding its children during _ready
	var args := OS.get_cmdline_user_args()
	out = args[0]
	art = args[1]
	var only := int(args[2]) if args.size() > 2 else 0
	lang = args[3] if args.size() > 3 else "en"
	var sfx := "" if lang == "en" else "_" + lang
	_demo_state()
	L.apply(lang)  # in-game UI in the caption language too
	if only == 0:
		# icons are the hand-made design in assets/icons now; _icons() would overwrite them
		await _feature_graphic()
	for s in [SETS[only]]:
		var dir: String = out.path_join(s[0] + sfx)
		DirAccess.make_dir_recursive_absolute(dir)
		for i in SHOTS.size():
			var shot: Array = SHOTS[i]
			var cap: Array = SHOTS_TR[i] if lang == "tr" else [shot[2], shot[3]]
			var raw := await _raw_screen(shot[1], s[1], s[2])
			var img := await _marketing(raw, cap[0], cap[1], s[1], s[2])
			img.convert(Image.FORMAT_RGB8)  # stores reject alpha in screenshots
			img.save_png(dir.path_join(shot[0] + ".png"))
			print("ok ", s[0], " ", shot[0])
	get_tree().quit()

# --- Demo save -----------------------------------------------------------------------

func _demo_state() -> void:
	var gs = get_tree().root.get_node("GameState")
	var pr = get_tree().root.get_node("Progress")
	gs.save_path = "user://store_demo_save.cfg"
	pr.save_path = "user://store_demo_progress.cfg"
	gs.games_played = 86
	gs.total_merges = 2140
	gs.total_score = 48200
	gs.bests.classic = 1840
	gs.bests.time_attack = 1210
	gs.intro_done = true
	gs.onboarding_done = true
	gs.reduced_motion = true  # final values in shots (no count-up or fill animations mid-way)
	gs.theme_id = "fruit"
	for id in ["classic", "fruit_rain", "board", "conveyor", "time_attack"]:
		var s: Dictionary = gs.mode_stat(id)
		s.played = 12
		s.best = gs.bests.get(id, 900)
		s.level = 5
	for n in range(1, 19):
		pr.levels[Levels.id_for(n)] = {"stars": 3 if n % 3 else 2, "score": 300 + n * 20}
	pr.unlocked = 19
	pr.coins = 1250
	for t in ["fruit", "drink", "sweet", "animal"]:
		for l in range(1, 6 if t != "fruit" else 8):
			pr.discovered[Themes.object_id(t, l)] = true
	pr.collection_seen = pr.discovered.size()
	for a in ["first_merge", "first_level", "merges_100", "merges_1000", "first_three_star", "levels_10", "high_score"]:
		pr.achievements[a] = true
	pr.xp = 2350
	pr.player_name = "Mia"
	pr._refresh_cosmetics()
	pr.selected.avatar = "avatar_watermelon"
	pr.selected.frame = "frame_gold"
	pr.selected.title = "title_explorer"
	pr.check_achievements()  # award now so the menu has no level-up popup to show
	pr.pending_level_ups = []

# --- Rendering helpers -----------------------------------------------------------------

func _viewport(w: int, h: int, logical := Vector2i.ZERO) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if logical != Vector2i.ZERO:
		vp.size_2d_override = logical
		vp.size_2d_override_stretch = true
	get_tree().root.add_child(vp)
	return vp

func _grab(vp: SubViewport, frames := 6) -> Image:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img

func _art(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = ImageTexture.create_from_image(Image.load_from_file(art.path_join(name + ".png")))
	return _tex[name]

## Logical size for a pixel size: the game's 844-high design, width by aspect (expand).
func _logical(w: int, h: int) -> Vector2i:
	return Vector2i(roundi(BASE_H * w / h), int(BASE_H))

# --- Raw in-game screens -------------------------------------------------------------

func _raw_screen(what: String, w: int, h: int) -> Image:
	var vp := _viewport(w, h, _logical(w, h))
	var gs = get_tree().root.get_node("GameState")
	match what:
		"game":
			gs.start("classic", "", "normal")
			var main = load("res://scenes/Main.tscn").instantiate()
			vp.add_child(main)
			while not main.is_node_ready() or main.jar == null:
				await get_tree().process_frame
			await get_tree().process_frame
			_pile(main)
			gs.score = 1260  # a mid-game score to match the pile
			gs.score_changed.emit(gs.score)
			for i in 150:  # let the pile settle
				await get_tree().physics_frame
		"board":
			gs.start("board", "", "normal")
			gs.mode_id = "board"
			var board = load("res://scenes/Board.tscn").instantiate()
			vp.add_child(board)
		_:
			gs.return_page = what
			var menu: Control = load("res://scenes/Menu.tscn").instantiate()
			menu.theme = Design.theme()  # the app theme lives on the main window, not on SubViewports
			vp.add_child(menu)
	var img := await _grab(vp, 45)
	get_tree().paused = false
	return img

## A believable mid-game jar: a few rows of fruit, bigger ones lower down.
func _pile(main) -> void:
	var jar: Node2D = main.jar
	var bottom: Vector2 = jar.global_position + Vector2(0, Jar.HEIGHT - 70)  # origin = jar top center
	var rows := [[6, 4], [3, 5, 2], [1, 4, 3], [2, 6]]  # no equal neighbours: nothing merges away
	for r in rows.size():
		var row: Array = rows[r]
		for i in row.size():
			var x := (i - (row.size() - 1) / 2.0) * 66.0
			main._spawn(row[i], bottom + Vector2(x, -r * 78.0))

# --- Marketing frames -----------------------------------------------------------------

func _marketing(raw: Image, title: String, sub: String, w: int, h: int) -> Image:
	var vp := _viewport(w, h)
	var k := w / 1290.0  # layout scale
	var bg := Control.new()
	bg.size = Vector2(w, h)
	var shot := ImageTexture.create_from_image(raw)
	bg.draw.connect(func():
		Design.draw_vgradient(bg, Rect2(Vector2.ZERO, bg.size), Color("#5B2BC4"), Color("#1A0B52"))
		var c := Vector2(w / 2.0, h * 0.12)
		for i in 16:  # soft rays behind the caption
			var a := TAU * i / 16.0
			var d := Vector2(cos(a), sin(a))
			var n := d.orthogonal() * 0.12
			bg.draw_colored_polygon(PackedVector2Array([c, c + (d + n) * h, c + (d - n) * h]), Color(1, 1, 1, 0.04 if i % 2 else 0.015))
		var f := Design.bold_font()
		var fs := int(96 * k)
		bg.draw_string_outline(f, Vector2(0, h * 0.085 + 10 * k), title, HORIZONTAL_ALIGNMENT_CENTER, w, fs, int(26 * k), Design.OUTLINE)
		bg.draw_string(f, Vector2(0, h * 0.085), title, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Design.TEXT)
		bg.draw_string(f, Vector2(0, h * 0.085 + 92 * k), sub, HORIZONTAL_ALIGNMENT_CENTER, w, int(46 * k), Design.GOLD)
		# phone: screenshot with a rounded dark bezel, tilted a touch for energy
		var sh := h * 0.80
		var sw := sh * float(raw.get_width()) / raw.get_height()
		var pos := Vector2((w - sw) / 2.0, h * 0.165)
		var bez := 22.0 * k
		var outer := Rect2(pos - Vector2(bez, bez), Vector2(sw, sh) + Vector2(bez, bez) * 2)
		bg.draw_style_box(Design.flat(Color(0, 0, 0, 0.35), int(90 * k)), Rect2(outer.position + Vector2(0, 26 * k), outer.size))
		bg.draw_style_box(Design.flat(Color("#120838"), int(90 * k)), outer)
		var sb := StyleBoxTexture.new()
		sb.texture = shot
		bg.draw_texture_rect(shot, Rect2(pos, Vector2(sw, sh)), false)
		# rounded screen corners: paint the bezel color over the corners
		_round_corners(bg, Rect2(pos, Vector2(sw, sh)), 70.0 * k, Color("#120838"))
	)
	vp.add_child(bg)
	return await _grab(vp, 3)

func _round_corners(ci: CanvasItem, r: Rect2, rad: float, col: Color) -> void:
	for corner in 4:
		var cx := r.position.x + (rad if corner % 2 == 0 else r.size.x - rad)
		var cy := r.position.y + (rad if corner < 2 else r.size.y - rad)
		var sx := -1.0 if corner % 2 == 0 else 1.0
		var sy := -1.0 if corner < 2 else 1.0
		var pts := PackedVector2Array([Vector2(cx + sx * rad, cy + sy * rad)])
		for i in 13:
			var a := i / 12.0 * PI / 2
			pts.append(Vector2(cx + sx * cos(a) * rad, cy + sy * sin(a) * rad))
		ci.draw_colored_polygon(pts, col)

# --- Icon and feature graphic -----------------------------------------------------------

## Shared icon art: two matching fruits flung together, merging into a bigger one on a warm burst.
func _icon_art(ci: Control, s: float) -> void:
	Design.draw_vgradient(ci, Rect2(0, 0, s, s), Color("#FF8A3D"), Color("#D6246E"))
	var c := Vector2(s * 0.5, s * 0.6)
	for i in 16:
		var a := TAU * i / 16.0
		var d := Vector2(cos(a), sin(a))
		var n := d.orthogonal() * 0.12
		ci.draw_colored_polygon(PackedVector2Array([c, c + (d + n) * s * 1.2, c + (d - n) * s * 1.2]), Color(1, 1, 1, 0.12 if i % 2 else 0.04))
	ci.draw_circle(c, s * 0.34, Color(1, 0.95, 0.6, 0.35))
	ci.draw_circle(c, s * 0.27, Color(1, 1, 1, 0.25))
	# speed trails behind the two incoming fruits
	for side in [-1.0, 1.0]:
		for k in 3:
			var y := s * (0.17 + k * 0.05)
			var x0: float = s * 0.5 + side * s * (0.44 - k * 0.03)
			ci.draw_line(Vector2(x0, y), Vector2(x0 + side * s * 0.09, y - s * 0.02), Color(1, 1, 1, 0.7), s * 0.02, true)
	ci.draw_texture_rect(_art("fruit_6"), Rect2(c - Vector2(s, s) * 0.29, Vector2(s, s) * 0.58), false)
	ci.draw_texture_rect(_art("fruit_5"), Rect2(Vector2(s * 0.06, s * 0.06), Vector2(s, s) * 0.27), false)
	ci.draw_texture_rect(_art("fruit_5"), Rect2(Vector2(s * 0.67, s * 0.06), Vector2(s, s) * 0.27), false)
	for p in [Vector2(0.5, 0.2), Vector2(0.84, 0.5), Vector2(0.16, 0.52), Vector2(0.8, 0.86)]:
		_sparkle(ci, p * s, s * 0.035)

func _sparkle(ci: CanvasItem, at: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := PI / 4 * i - PI / 2
		var rr := r if i % 2 == 0 else r * 0.3
		pts.append(at + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.95))

func _icons() -> void:
	for spec in [["icon_appstore_1024.png", 1024], ["icon_googleplay_512.png", 512]]:
		var vp := _viewport(spec[1], spec[1])
		var c := Control.new()
		c.size = Vector2(spec[1], spec[1])
		var s: float = spec[1]
		c.draw.connect(func(): _icon_art(c, s))
		vp.add_child(c)
		var img := await _grab(vp, 3)
		img.convert(Image.FORMAT_RGB8)  # App Store icons must have no alpha
		img.save_png(out.path_join(spec[0]))
		print("ok ", spec[0])

## The menu logo's look (candy letters, 3D extrusion, outline), drawn at one size.
func _logo_text(ci: CanvasItem, word: String, y: float, fs: int, candy: bool) -> void:
	var f := Design.bold_font()
	var cols := [Color("#FF5D8F"), Color("#FF9A3C"), Color("#FFD23F"), Color("#3EE6C1"), Color("#4DA8FF")]
	var total := 0.0
	for ch in word:
		total += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 3
	var x := (1024 - total) / 2.0
	for i in word.length():
		var col: Color = cols[i % cols.size()] if candy else Color("#FFF1D6")
		var p := Vector2(x, y)
		var ch := word[i]
		ci.draw_string_outline(f, p + Vector2(0, 14), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, Color(0, 0, 0, 0.35))
		for d in range(9, 0, -1):
			ci.draw_string_outline(f, p + Vector2(0, d), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, Design.OUTLINE)
			ci.draw_string(f, p + Vector2(0, d), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.darkened(0.55))
		ci.draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, Color("#2A1366"))
		ci.draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.darkened(0.12))
		ci.draw_string(f, p + Vector2(0, -3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.08))
		ci.draw_string(f, p + Vector2(-1, -6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.22))
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 3

func _feature_graphic() -> void:
	var vp := _viewport(1024, 500)
	var c := Control.new()
	c.size = Vector2(1024, 500)
	c.draw.connect(func():
		Design.draw_vgradient(c, Rect2(0, 0, 1024, 500), Color("#5B2BC4"), Color("#1A0B52"))
		var ctr := Vector2(512, 250)
		for i in 18:
			var a := TAU * i / 18.0
			var d := Vector2(cos(a), sin(a))
			var n := d.orthogonal() * 0.1
			c.draw_colored_polygon(PackedVector2Array([ctr, ctr + (d + n) * 1100, ctr + (d - n) * 1100]), Color(1, 1, 1, 0.05 if i % 2 else 0.015))
		var fruits := [["fruit_1", Vector2(70, 300), 150], ["fruit_3", Vector2(150, 70), 140], ["fruit_6", Vector2(800, 60), 160],
				["fruit_4", Vector2(860, 290), 150], ["sweet_4", Vector2(20, 120), 110], ["animal_4", Vector2(900, 190), 100]]
		for fr in fruits:
			c.draw_texture_rect(_art(fr[0]), Rect2(fr[1], Vector2(fr[2], fr[2])), false)
		_logo_text(c, "FLING", 150.0, 88, true)
		_logo_text(c, "MERGE", 262.0, 104, false))
	vp.add_child(c)
	var tag := Label.new()
	tag.text = TAGLINE[lang]
	tag.add_theme_font_override("font", Design.bold_font())
	tag.add_theme_font_size_override("font_size", 30)
	tag.add_theme_color_override("font_color", Design.GOLD)
	tag.add_theme_color_override("font_outline_color", Design.OUTLINE)
	tag.add_theme_constant_override("outline_size", 10)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(0, 400)
	tag.size = Vector2(1024, 50)
	vp.add_child(tag)
	var img := await _grab(vp, 6)
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out.path_join("feature_graphic_googleplay_1024x500%s.png" % ("" if lang == "en" else "_" + lang)))
	print("ok feature graphic")
