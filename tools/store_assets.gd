## Dev tool: renders App Store / Google Play assets from the real game scenes.
## godot --path . res://tools/StoreAssets.tscn -- <out dir> <art dir> <set index>
## Runs as a scene (not --script) so autoloads exist before game classes compile.
## Run once per set; set 0 also renders the icons and the feature graphic.
## <art dir>: 1024 px theme sprites (python3 tools/gen_theme_art.py output, full size).
## Uses a throwaway demo save (never touches the player's save files).
extends Node

const BASE_H := 844.0  # the game's design height (project viewport 390x844, stretch expand)
## [file, page or scene, background top, background bottom, two mascots peeking from behind the phone]
const SHOTS := [
	["01_gameplay", "game", "#FF6FA8", "#7A1E8E", ["strawberry", "orange"]],
	["02_adventure", "campaign", "#4DA0FF", "#4A2BB8", ["banana", "grapes"]],
	["03_modes", "modes", "#A56BFF", "#3A1C9C", ["pineapple", "apple"]],
	["04_collection", "collection", "#FF8A6B", "#A02468", ["grapes", "strawberry"]],
	["05_board", "board", "#35C9A0", "#14507E", ["orange", "pineapple"]],
	["06_themes", "themes", "#FFB03E", "#C23A6E", ["apple", "banana"]],
	["07_awards", "achievements", "#8C7BFF", "#2E1C8C", ["strawberry", "pineapple"]],
	["08_home", "home", "#F56FB8", "#4B2BB0", ["banana", "orange"]],
]
## Captions, same order as SHOTS.
const CAPTIONS := {
	"en": [
		["Fling. Merge. Grow!", "Aim, launch and watch fruit combine"],
		["100 Adventure Levels", "Five worlds, 3 stars on every level"],
		["7 Ways to Play", "Pick a mode, pick your difficulty"],
		["Discover Them All", "35 cute characters to collect"],
		["Merge Board Puzzles", "Drag, match and fill the board"],
		["Change the Theme", "Fruit, drinks, sweets and animals"],
		["Earn Every Award", "Level up as you play"],
		["Merge and Relax", "Daily missions and rewards"],
	],
	"tr": [
		["Fırlat. Birleştir. Büyüt!", "Nişan al, fırlat, meyveleri birleştir"],
		["100 Macera Bölümü", "Beş dünya, her bölümde 3 yıldız"],
		["7 Farklı Oyun Modu", "Modunu ve zorluğunu seç"],
		["Hepsini Keşfet", "Toplanacak 35 sevimli karakter"],
		["Birleştirme Tahtası", "Sürükle, eşleştir, tahtayı doldur"],
		["Temanı Değiştir", "Meyveler, içecekler, tatlılar, hayvanlar"],
		["Bütün Ödülleri Kazan", "Oynadıkça seviye atla"],
		["Birleştir ve Rahatla", "Günlük görevler ve ödüller"],
	],
}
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
			var raw := await _raw_screen(shot[1], s[1], s[2])
			var img := await _marketing(raw, CAPTIONS[lang][i], shot, s[1], s[2])
			img.convert(Image.FORMAT_RGB8)  # stores reject alpha in screenshots
			img.save_png(dir.path_join(shot[0] + ".png"))
			print("ok ", s[0], " ", shot[0])
	get_tree().quit()

# --- Demo save -----------------------------------------------------------------------

func _demo_state() -> void:
	var gs = get_tree().root.get_node("GameState")
	var pr = get_tree().root.get_node("Progress")
	gs.save_path = "user://store_demo_save_%d.cfg" % OS.get_process_id()  # sets render in parallel
	pr.save_path = "user://store_demo_progress_%d.cfg" % OS.get_process_id()
	var nm = get_tree().root.get_node("NotificationManager")
	nm.settings_path = "user://store_demo_notify_%d.cfg" % OS.get_process_id()
	nm.prompt_shown = true  # no permission question over the shots
	gs.games_played = 86
	gs.total_merges = 2140
	gs.total_score = 48200
	gs.bests.classic = 1840
	gs.bests.merge({"time_attack": 1210, "relax": 1520, "fruit_rain": 2130, "conveyor": 980, "board": 640, "target_hunt": 410}, true)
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
	vp.msaa_2d = Viewport.MSAA_4X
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
			var sling = main.slingshot
			sling.dragging = true  # caught mid-aim, with the flight preview
			sling.pull = Vector2(-20, 74).limit_length(sling.MAX_PULL)
			sling.orb.global_position = sling.to_global(sling._anchor + sling.pull)
			sling._update_visuals()
		"board":
			gs.start("board", "", "normal")
			gs.mode_id = "board"
			var board = load("res://scenes/Board.tscn").instantiate()
			vp.add_child(board)
			_play_board(board)
		_:
			gs.return_page = what
			var menu: Control = load("res://scenes/Menu.tscn").instantiate()
			menu.theme = Design.theme()  # the app theme lives on the main window, not on SubViewports
			vp.add_child(menu)
			if what == "themes":  # past Classic, to the illustrated themes
				for i in 10:
					await get_tree().process_frame
				menu._scroll.scroll_vertical = 498
	var img := await _grab(vp, 45)
	get_tree().paused = false
	return img

## Plays real moves (fixed seed): brings equal fruit together until the board looks busy.
func _play_board(board) -> void:
	var m: BoardModel = board.model
	var before: Array = board.find_children("*", "Label", true, false)
	m.setup(m.n, 21, 5)
	for turn in 60:
		if m.fruit_cells().size() >= 15 and m.score > 200:
			break
		var done := false
		for a in m.fruit_cells():
			for b in m.fruit_cells():
				if done or a == b or m.cells[a] != m.cells[b]:
					continue
				for to in m.neighbors(b):
					if not done and m.is_free(to) and board.try_move(a, to):
						done = true
		if not done and (m.free_cells().is_empty() or not board.try_move(m.fruit_cells()[0], m.free_cells()[0])):
			break
	for l in board.find_children("*", "Label", true, false):
		if l not in before:
			l.visible = false  # combo pop-ups of all those moves at once
	board._refresh()
	board._grid.queue_redraw()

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

func _marketing(raw: Image, cap: Array, shot: Array, w: int, h: int) -> Image:
	var vp := _viewport(w, h)
	var k := w / 1290.0  # layout scale
	var bg := Control.new()
	bg.size = Vector2(w, h)
	var tex := ImageTexture.create_from_image(raw)
	var heroes: Array = shot[4].map(func(n): return load("res://assets/ui/home/hero_%s.png" % n))
	bg.draw.connect(func():
		var top := Color(shot[2])
		var low := Color(shot[3])
		Design.draw_vgradient(bg, Rect2(Vector2.ZERO, bg.size), top, low)
		var c := Vector2(w / 2.0, h * 0.12)
		for i in 16:  # soft rays behind the caption
			var a := TAU * i / 16.0
			var d := Vector2(cos(a), sin(a))
			var n := d.orthogonal() * 0.12
			bg.draw_colored_polygon(PackedVector2Array([c, c + (d + n) * h, c + (d - n) * h]), Color(1, 1, 1, 0.09 if i % 2 else 0.03))
		for q: Vector3 in [Vector3(0.05, 0.035, 26), Vector3(0.95, 0.045, 32), Vector3(0.045, 0.145, 20), Vector3(0.955, 0.15, 22),
				Vector3(0.05, 0.6, 24), Vector3(0.95, 0.3, 26), Vector3(0.955, 0.9, 22), Vector3(0.045, 0.93, 26)]:
			_sparkle(bg, Vector2(q.x * w, q.y * h), q.z * k)
		var f := Design.bold_font()
		var fs := int(108 * k)
		while f.get_string_size(cap[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w * 0.9:
			fs -= 2
		var y := h * 0.078
		var ink := low.darkened(0.45)
		bg.draw_string_outline(f, Vector2(0, y + 9 * k), cap[0], HORIZONTAL_ALIGNMENT_CENTER, w, fs, int(30 * k), ink)
		bg.draw_string_outline(f, Vector2(0, y), cap[0], HORIZONTAL_ALIGNMENT_CENTER, w, fs, int(24 * k), ink)
		bg.draw_string(f, Vector2(0, y), cap[0], HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color.WHITE)
		var ss := int(52 * k)
		while f.get_string_size(cap[1], HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x > w * 0.9:
			ss -= 1
		var sy := y + 100 * k
		bg.draw_string_outline(f, Vector2(0, sy), cap[1], HORIZONTAL_ALIGNMENT_CENTER, w, ss, int(14 * k), ink)
		bg.draw_string(f, Vector2(0, sy), cap[1], HORIZONTAL_ALIGNMENT_CENTER, w, ss, Color("#FFE27A"))
		var sh := h * 0.82
		var sw := sh * float(raw.get_width()) / raw.get_height()
		var pos := Vector2((w - sw) / 2.0, h * 0.15)
		# mascots lean out from behind the phone, so they never cover the game
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var hs := 330.0 * k
			bg.draw_set_transform(Vector2(w / 2.0 + side * (sw / 2.0 + 30 * k), h * (0.77 if i == 0 else 0.44)), side * 0.3)
			var t: Texture2D = heroes[i]
			var sz := Vector2(hs, hs * t.get_height() / t.get_width())
			bg.draw_texture_rect(t, Rect2(-sz / 2, sz), false)
		bg.draw_set_transform(Vector2.ZERO)
		var screen := Rect2(pos, Vector2(sw, sh))
		var bez := 20.0 * k
		_rounded(bg, Rect2(screen.position + Vector2(0, 26 * k), screen.size).grow(bez + 6 * k), 98 * k, Color(0, 0, 0, 0.3))
		_rounded(bg, screen.grow(bez + 5 * k), 97 * k, Color("#D9CCFF"))
		_rounded(bg, screen.grow(bez), 92 * k, Color("#120838"))
		_rounded(bg, screen, 72 * k, Color.WHITE, tex))
	vp.add_child(bg)
	return await _grab(vp, 4)

## Smooth rounded rectangle, optionally filled with a picture.
func _rounded(ci: CanvasItem, r: Rect2, rad: float, col: Color, tex: Texture2D = null) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for q in 4:
		var o := Vector2(r.end.x - rad if q in [0, 3] else r.position.x + rad, r.end.y - rad if q < 2 else r.position.y + rad)
		for i in 33:
			var p := o + Vector2.from_angle(PI / 2 * (q + i / 32.0)) * rad
			pts.append(p)
			uvs.append((p - r.position) / r.size)
	ci.draw_colored_polygon(pts, col, uvs, tex)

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

## Home scenery with the real logo sign and mascots.
func _feature_graphic() -> void:
	var vp := _viewport(1024, 500)
	var c := Control.new()
	c.size = Vector2(1024, 500)
	var arts := {}
	for n in ["scene", "logo", "hero_strawberry", "hero_orange", "hero_banana", "hero_grapes", "hero_pineapple", "hero_apple"]:
		arts[n] = load("res://assets/ui/home/%s.png" % n)
	c.draw.connect(func():
		var sc: Texture2D = arts.scene
		var sh := 1024.0 * sc.get_height() / sc.get_width()
		c.draw_texture_rect(sc, Rect2(0, -sh * 0.32, 1024, sh), false)
		for q in [["hero_orange", 135, 175, 170, -0.1], ["hero_pineapple", 120, 375, 175, 0.08], ["hero_banana", 885, 165, 175, 0.1],
				["hero_grapes", 905, 370, 175, -0.06], ["hero_strawberry", 512, 82, 170, 0.0], ["logo", 512, 285, 470, 0.0]]:
			var t: Texture2D = arts[q[0]]
			var sz := Vector2(q[3], q[3] * float(t.get_height()) / t.get_width())
			c.draw_set_transform(Vector2(q[1], q[2]), q[4])
			c.draw_texture_rect(t, Rect2(-sz / 2, sz), false)
		c.draw_set_transform(Vector2.ZERO))
	vp.add_child(c)
	var tag := Label.new()
	tag.text = TAGLINE[lang]
	tag.add_theme_font_override("font", Design.bold_font())
	tag.add_theme_font_size_override("font_size", 34)
	tag.add_theme_color_override("font_color", Design.GOLD)
	tag.add_theme_color_override("font_outline_color", Design.OUTLINE)
	tag.add_theme_constant_override("outline_size", 10)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(0, 440)
	tag.size = Vector2(1024, 50)
	vp.add_child(tag)
	var img := await _grab(vp, 6)
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out.path_join("feature_graphic_googleplay_1024x500%s.png" % ("" if lang == "en" else "_" + lang)))
	print("ok feature graphic")
