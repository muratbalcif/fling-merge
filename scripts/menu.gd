## Menu hub. Home has the logo, a big PLAY (continues the campaign), shortcuts and a bottom
## nav. Each page is built fresh when opened (current data, one page's nodes at a time).
extends Control

const GAME_SCENE := "res://scenes/Main.tscn"
const PAGES := ["home", "campaign", "modes", "challenges", "missions", "achievements", "rewards",
		"cosmetics", "profile", "settings", "themes", "collection"]

var _difficulty := GameState.difficulty
var _safe := MarginContainer.new()
var _scroll := ScrollContainer.new()
var _page := VBoxContainer.new()
var _popup: Control
var current_page := ""
# Touch drag-to-scroll: cards and buttons swallow drags, so the menu scrolls itself.
const DRAG_START := 12.0  # px of movement before a touch becomes a scroll
var _touch_id := -1
var _touch_travel := 0.0
var _dragging := false
var _swallow_release := false
var _velocity := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackground.new())
	_safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var insets := UX.safe_insets(get_viewport())
	for side in ["left", "right"]:
		_safe.add_theme_constant_override("margin_" + side, Design.S_L)
	_safe.add_theme_constant_override("margin_top", int(Design.S_M + insets.x))
	_safe.add_theme_constant_override("margin_bottom", int(Design.S_M + insets.y))
	add_child(_safe)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_safe.add_child(_scroll)
	var start: String = GameState.return_page if GameState.return_page in PAGES else "home"
	GameState.return_page = ""
	show_page(start)

func _input(event: InputEvent) -> void:
	if is_instance_valid(_popup):
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_id == -1 and _scroll.get_global_rect().has_point(event.position):
			_touch_id = event.index
			_touch_travel = 0.0
			_dragging = false
			_velocity = 0.0
		elif not event.pressed and event.index == _touch_id:
			_touch_id = -1
			if _dragging:
				_dragging = false
				_swallow_release = true
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _touch_id:
		_touch_travel += absf(event.relative.y)
		if not _dragging and _touch_travel > DRAG_START:
			_dragging = true
		if _dragging:
			_scroll.scroll_vertical -= int(event.relative.y)
			_velocity = -event.relative.y * Engine.get_frames_per_second()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed and (_dragging or _swallow_release):
		# The emulated mouse release (sent just before the touch release) must not click a button.
		_swallow_release = false
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		get_viewport().set_input_as_handled()

## Fling inertia after a drag.
func _process(delta: float) -> void:
	if _dragging or absf(_velocity) < 20.0:
		return
	_scroll.scroll_vertical += int(_velocity * delta)
	_velocity = lerpf(_velocity, 0.0, minf(1.0, 5.0 * delta))

func show_page(page: String) -> void:
	current_page = page
	_close_popup()
	if is_instance_valid(_page):
		_page.queue_free()
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", Design.S_M)
	_scroll.add_child(_page)
	_scroll.scroll_vertical = 0
	_velocity = 0.0
	call("_build_" + page)
	UX.page_in(_page)

func _home() -> void:
	show_page("home")

# --- Home ----------------------------------------------------------------------

func _build_home() -> void:
	var top := HBoxContainer.new()
	var prof := DrawButton.icon("profile", Vector2(52, 52), "", "Profile")
	prof.pressed.connect(show_page.bind("profile"))
	top.add_child(prof)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(UIKit.coin_pill(show_page.bind("rewards")))
	_page.add_child(top)
	_page.add_child(Logo.new())

	var next := _next_level_index()
	var play := UIKit.button("PLAY", _start_level.bind(Levels.id_for(next)), 78, "PrimaryButton")
	play.add_theme_font_size_override("font_size", 34)
	_page.add_child(play)
	_page.add_child(UIKit.label("Level %d · %s" % [next, Levels.WORLDS[(next - 1) / Levels.PER_WORLD].name],
			UIKit.SIZE_SMALL, UIKit.DIM))
	play.ready.connect(func(): UX.pulse(play, 0.03, 1.6))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_M)
	for it in [["map", "Campaign", "campaign"], ["modes", "Game Modes", "modes"], ["palette", "Themes", "themes"]]:
		var b := DrawButton.icon(it[0], Vector2(0, 96), "", it[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(show_page.bind(it[2]))
		row.add_child(b)
	_page.add_child(row)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(spacer)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", Design.S_S)
	for it in [["mission", "Missions", "missions"], ["trophy", "Awards", "achievements"],
			["gift", "Collection", "collection"], ["profile", "Style", "cosmetics"], ["settings", "Settings", "settings"]]:
		var b := DrawButton.icon(it[0], Vector2(0, 76), "", it[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(show_page.bind(it[2]))
		if it[2] == "missions":
			b.set_badge(Progress.claimable_missions())
		nav.add_child(b)
	_page.add_child(nav)

func _next_level_index() -> int:
	for n in range(1, Levels.COUNT + 1):
		if Progress.is_unlocked(n) and Progress.level_stars(Levels.id_for(n)) == 0:
			return n
	return mini(Progress.unlocked, Levels.COUNT)

# --- Game modes ---------------------------------------------------------------------

func _build_modes() -> void:
	UIKit.header(_page, "Game Modes", _home)
	var b := GameState.bests
	for m in [["Classic", "The original. Don't cross the line!", "classic", b.classic, "star"],
			["Time Attack", "Score big in 2 minutes", "time_attack", b.time_attack, "slow"],
			["Relax", "No line, no timer", "relax", b.relax, "palette"]]:
		var card := UIKit.card(_page)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Design.S_M)
		row.add_child(UIKit.icon(m[4], 40))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UIKit.label(m[0], 22, Design.TEXT, false))
		col.add_child(UIKit.label(m[1], UIKit.SIZE_SMALL, UIKit.DIM, false))
		row.add_child(col)
		var play := DrawButton.icon("play", Vector2(64, 64), "PrimaryButton", "")
		play.tooltip_text = "Play " + m[0]
		play.pressed.connect(_start.bind(m[2], ""))
		row.add_child(play)
		card.add_child(row)
		card.add_child(UIKit.label("Best %d" % m[3], UIKit.SIZE_SMALL, UIKit.GOLD, false))
	_page.add_child(UIKit.button("Theme: %s  ›" % Themes.info(GameState.theme_id).name,
			show_page.bind("themes"), 56))
	_page.add_child(UIKit.button("Challenges   %d/%d ✓" % [GameState.challenges_completed.size(),
			Challenges.LIST.size()], show_page.bind("challenges"), 60, "GoldButton"))
	_page.add_child(UIKit.label("Difficulty", UIKit.SIZE_SMALL, UIKit.DIM))
	var drow := HBoxContainer.new()
	var group := ButtonGroup.new()
	for id in Difficulty.PROFILES:
		var t := Button.new()
		t.text = Difficulty.PROFILES[id].name
		t.toggle_mode = true
		t.button_group = group
		t.button_pressed = id == _difficulty
		t.theme_type_variation = "PrimaryButton" if id == _difficulty else ""
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.custom_minimum_size = Vector2(0, 52)
		t.pressed.connect(func():
			_difficulty = id
			show_page("modes"))
		drow.add_child(t)
	_page.add_child(drow)

# --- Campaign map -----------------------------------------------------------------

func _build_campaign() -> void:
	UIKit.header(_page, "Campaign", _home)
	_page.add_child(UIKit.label("★ %d / %d" % [Progress.total_stars(), Levels.COUNT * 3], UIKit.SIZE_BODY, UIKit.GOLD))
	var current: Control
	for w in Levels.WORLDS.size():
		var mw := MapWorld.new()
		mw.setup(w)
		mw.level_pressed.connect(_show_level_popup)
		_page.add_child(mw)
		if mw.current_button:
			current = mw.current_button
	if current:
		await get_tree().process_frame  # wait for layout, then jump to the current level
		await get_tree().process_frame
		if is_instance_valid(current):
			_scroll.ensure_control_visible(current)

func _show_level_popup(n: int) -> void:
	var cfg := Levels.get_by_index(n)
	_close_popup()
	_popup = ColorRect.new()
	(_popup as ColorRect).color = Design.SCRIM
	_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_popup)
	UX.fade_in(_popup, 0.15)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "ModalPanel"
	panel.custom_minimum_size = Vector2(310, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Design.S_S)
	panel.add_child(box)
	var head := HBoxContainer.new()
	var world_l := UIKit.label("%s · Level %d" % [Levels.WORLDS[cfg.world].name, n], UIKit.SIZE_SMALL,
			Levels.WORLDS[cfg.world].color.lightened(0.3), false)
	world_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(world_l)
	var close := DrawButton.icon("close", Vector2(48, 48), "", "Close")
	close.pressed.connect(_close_popup)
	head.add_child(close)
	box.add_child(head)
	box.add_child(UIKit.title(cfg.name))
	var stars := Progress.level_stars(cfg.id)
	var srow := HBoxContainer.new()
	srow.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		srow.add_child(UIKit.icon("star" if i < stars else "star_empty", 40, Design.GOLD if i < stars else Color(1, 1, 1, 0.5)))
	box.add_child(srow)
	var goal := UIKit.card(box, Color(0, 0, 0, 0.25))
	goal.add_child(UIKit.label("GOAL", UIKit.SIZE_SMALL, UIKit.DIM))
	goal.add_child(UIKit.label(cfg.description, 20))
	var t: Dictionary = cfg.stars
	goal.add_child(UIKit.label("★★ ≤%d launches   ★★★ ≤%d" % [t.two.max_launches, t.three.max_launches], UIKit.SIZE_SMALL, UIKit.DIM))
	if not cfg.obstacles.is_empty() or not cfg.specials.is_empty():
		var extras: Array = cfg.obstacles.map(func(o): return o.type) + cfg.specials
		goal.add_child(UIKit.label("New: " + ", ".join(extras), UIKit.SIZE_SMALL, UIKit.DIM))
	var best: int = Progress.levels.get(cfg.id, {}).get("score", 0)
	if best > 0:
		box.add_child(UIKit.label("Best score %d" % best, UIKit.SIZE_SMALL, UIKit.GOLD))
	box.add_child(UIKit.button("PLAY", _start_level.bind(cfg.id), 64, "PrimaryButton"))
	UX.pop_in(panel, 0.0, 0.8)

func _close_popup() -> void:
	if is_instance_valid(_popup):
		_popup.queue_free()
	_popup = null

func _start_level(id: String) -> void:
	GameState.start("campaign", id, Levels.get_by_id(id).difficulty)
	get_tree().change_scene_to_file(GAME_SCENE)

# --- Challenges ------------------------------------------------------------------

func _build_challenges() -> void:
	UIKit.header(_page, "Challenges", show_page.bind("modes"))
	for c in Challenges.LIST:
		var done: bool = c.id in GameState.challenges_completed
		var card := UIKit.card(_page, Color(Design.SUCCESS, 0.18) if done else Color(0, 0, 0, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Design.S_M)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UIKit.label(("✓ " if done else "") + c.name, 20, Design.TEXT, false))
		var d := UIKit.label(c.description, UIKit.SIZE_SMALL, UIKit.DIM)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(d)
		var reward := ", ".join(c.reward.keys().map(func(k): return "%s x%d" % [PowerUps.DATA[k].name, c.reward[k]]))
		col.add_child(UIKit.label("%s + %d coins" % [reward, Progress.CHALLENGE_COINS], UIKit.SIZE_SMALL, UIKit.GOLD, false))
		row.add_child(col)
		var play := DrawButton.icon("play", Vector2(60, 60), "PrimaryButton", "")
		play.tooltip_text = "Play " + c.name
		play.pressed.connect(_start.bind("challenge", c.id))
		row.add_child(play)
		card.add_child(row)

# --- Missions ----------------------------------------------------------------------

func _build_missions() -> void:
	UIKit.header(_page, "Daily Missions", _home)
	_page.add_child(UIKit.label("New missions every day", UIKit.SIZE_SMALL, UIKit.DIM))
	for m in Progress.missions():
		var def := Progress.mission_def(m.id)
		var done: bool = m.progress >= def.target
		var box := UIKit.card(_page)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Design.S_M)
		row.add_child(UIKit.icon("mission", 32, Design.SUCCESS if done else Design.TEXT_DIM))
		var t := UIKit.label(def.text, UIKit.SIZE_BODY, Design.TEXT, false)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		row.add_child(UIKit.label("%d/%d" % [m.progress, def.target], UIKit.SIZE_SMALL, UIKit.DIM, false))
		box.add_child(row)
		var bar := ProgressBar.new()
		bar.max_value = def.target
		bar.value = m.progress
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		box.add_child(bar)
		var reward := "%d coins" % def.reward.coins
		for k in def.reward:
			if k != "coins":
				reward += " + %s" % PowerUps.DATA[k].name
		var text := "Claimed ✓" if m.claimed else ("Claim  " + reward if done else reward)
		var b := UIKit.button(text, _claim.bind(m.id), 52, "GoldButton" if done and not m.claimed else "")
		b.disabled = m.claimed or not done
		box.add_child(b)

func _claim(id: String) -> void:
	if Progress.claim_mission(id):
		Audio.play("reward")
		show_page("missions")

# --- Achievements ---------------------------------------------------------------------

func _build_achievements() -> void:
	UIKit.header(_page, "Achievements", _home)
	_page.add_child(UIKit.label("%d / %d unlocked" % [Progress.achievements.size(), ProgressData.ACHIEVEMENTS.size()], UIKit.SIZE_SMALL, UIKit.DIM))
	for def in ProgressData.ACHIEVEMENTS:
		var got: bool = Progress.achievements.has(def.id)
		var box := UIKit.card(_page, Color(Design.GOLD, 0.16) if got else Color(0, 0, 0, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Design.S_M)
		row.add_child(UIKit.icon("trophy" if got else "lock", 36, Design.GOLD if got else Color(1, 1, 1, 0.4)))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UIKit.label(def.name, UIKit.SIZE_BODY, Design.GOLD if got else Design.TEXT, false))
		var v := mini(Progress.stat_value(def.stat), def.target)
		col.add_child(UIKit.label("%s · %d/%d" % [def.text, v, def.target], UIKit.SIZE_SMALL, UIKit.DIM, false))
		row.add_child(col)
		row.add_child(UIKit.label("+%d" % def.coins, UIKit.SIZE_SMALL, UIKit.GOLD, false))
		box.add_child(row)

# --- Rewards (wallet) -------------------------------------------------------------------

func _build_rewards() -> void:
	UIKit.header(_page, "Rewards", _home)
	var hero := HBoxContainer.new()
	hero.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_child(UIKit.icon("coin", 44))
	var bal := UIKit.label("%d" % Progress.coins, 38, Design.TEXT, false)
	hero.add_child(bal)
	_page.add_child(hero)
	_page.add_child(UIKit.label("Earn coins from levels, stars, missions, achievements and challenges.", UIKit.SIZE_SMALL, UIKit.DIM))
	var box := UIKit.card(_page)
	var recent := Progress.history.slice(-30)
	recent.reverse()
	if recent.is_empty():
		box.add_child(UIKit.label("No rewards yet. Play a level!", UIKit.SIZE_SMALL, UIKit.DIM))
	for h in recent:
		UIKit.stat_row(box, _event_name(str(h.event)), "%+d" % h.coins)

func _event_name(e: String) -> String:
	var parts := e.split(":")
	match parts[0]:
		"level": return "Cleared level %d" % parts[1].trim_prefix("L").to_int()
		"star": return "Star %s on level %d" % [parts[2], parts[1].trim_prefix("L").to_int()]
		"stars_milestone": return "%s stars milestone" % parts[1]
		"mission": return "Mission: " + Progress.mission_def(parts[2]).get("text", parts[2])
		"ach": return "Achievement"
		"challenge": return "Challenge: " + Challenges.get_by_id(parts[1]).get("name", parts[1])
		"cosmetic": return "Bought " + Cosmetics.get_item(parts[1]).get("name", parts[1])
	return e

# --- Cosmetics ----------------------------------------------------------------------

func _build_cosmetics() -> void:
	UIKit.header(_page, "Style", _home)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(UIKit.coin_pill(show_page.bind("rewards")))
	_page.add_child(top)
	for type in Cosmetics.TYPES:
		var box := UIKit.card(_page)
		box.add_child(UIKit.label(Cosmetics.TYPES[type], 20, Design.TEXT, false))
		for it in Cosmetics.ITEMS:
			if it.type != type:
				continue
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", Design.S_S)
			row.add_child(_cosmetic_preview(it))
			var name_l := UIKit.label(it.name, UIKit.SIZE_BODY, Design.TEXT, false)
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_l)
			var b := Button.new()
			b.custom_minimum_size = Vector2(128, 48)
			var u: Dictionary = it.unlock
			if Cosmetics.selected(type) == it.id:
				b.text = "✓ Using"
				b.disabled = true
			elif Progress.is_owned(it.id):
				b.text = "Use"
				b.theme_type_variation = "PrimaryButton"
				b.pressed.connect(func():
					Progress.select_cosmetic(it.id)
					show_page("cosmetics"))
			elif u.has("coins"):
				b.text = "● %d" % u.coins
				b.theme_type_variation = "GoldButton"
				b.disabled = Progress.coins < u.coins
				b.pressed.connect(func():
					if Progress.buy_cosmetic(it.id):
						Audio.play("coin")
						show_page("cosmetics"))
			else:
				b.text = "★ %d" % u.stars if u.has("stars") else "Award"
				b.disabled = true
			row.add_child(b)
			box.add_child(row)

## Tiny preview swatch for an item.
func _cosmetic_preview(it: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(44, 44)
	c.draw.connect(_draw_cosmetic.bind(c, it))
	return c

func _draw_cosmetic(ci: Control, it: Dictionary) -> void:
	var m := ci.size / 2
	match it.type:
		"orb":
			var col: Color = OrbData.get_level(4).color
			match it.id:
				"orb_pastel": col = col.lerp(Color.WHITE, 0.4)
				"orb_neon": col = Color.from_hsv(col.h, 1, 1)
			ci.draw_circle(m, 18, col.darkened(0.3))
			ci.draw_circle(m, 15, col)
			ci.draw_circle(m + Vector2(-6, -6), 4, Color(1, 1, 1, 0.8))
		"jar":
			ci.draw_polyline(PackedVector2Array([m + Vector2(-14, -16), m + Vector2(-14, 10), m + Vector2(14, 10), m + Vector2(14, -16)]),
					Color("#FFD23F") if it.id == "jar_gold" else Color(1, 1, 1, 0.7), 4)
		"bg":
			var b := Color("#3A1B3F") if it.id == "bg_sunset" else Color("#1B1446")
			Design.draw_vgradient(ci, Rect2(4, 4, 36, 36), b.lightened(0.25), b.darkened(0.3))
		"trail":
			if it.id == "trail_sparkle":
				for i in 4:
					ci.draw_circle(m + Vector2(-14 + i * 8, 8 - i * 5), 2 + i, Color(1, 0.95, 0.7, 0.3 + i * 0.2))
			else:
				ci.draw_circle(m, 8, Color(1, 1, 1, 0.5))

# --- Profile -----------------------------------------------------------------------

func _build_profile() -> void:
	UIKit.header(_page, "Profile", _home)
	var box := UIKit.card(_page)
	UIKit.stat_row(box, "Games played", str(GameState.games_played))
	UIKit.stat_row(box, "Total merges", str(GameState.total_merges))
	UIKit.stat_row(box, "Total score", str(GameState.total_score))
	UIKit.stat_row(box, "Levels completed", "%d/%d" % [Progress.levels_completed(), Levels.COUNT])
	UIKit.stat_row(box, "Total stars", "%d/%d" % [Progress.total_stars(), Levels.COUNT * 3])
	UIKit.stat_row(box, "Achievements", "%d/%d" % [Progress.achievements.size(), ProgressData.ACHIEVEMENTS.size()])
	UIKit.stat_row(box, "Merge Coins", str(Progress.coins))
	UIKit.stat_row(box, "Best Classic", str(GameState.bests.classic))
	UIKit.stat_row(box, "Best Time Attack", str(GameState.bests.time_attack))
	var cos := UIKit.card(_page)
	cos.add_child(UIKit.label("Unlocked styles", 20, Design.TEXT, false))
	for id in Progress.owned:
		var it := Cosmetics.get_item(id)
		cos.add_child(UIKit.label("%s — %s" % [Cosmetics.TYPES[it.type], it.name], UIKit.SIZE_SMALL, UIKit.DIM, false))

# --- Settings ------------------------------------------------------------------------

func _build_settings() -> void:
	UIKit.header(_page, "Settings", _home)
	var box := UIKit.card(_page)
	box.add_child(UIKit.label("Volume", UIKit.SIZE_SMALL, UIKit.DIM, false))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = GameState.volume
	slider.custom_minimum_size = Vector2(0, 40)
	slider.drag_ended.connect(func(_c): Audio.set_volume(slider.value))
	box.add_child(slider)
	_toggle(box, "Sound", not GameState.muted, func(v): Audio.set_muted(not v))
	_toggle(box, "Vibration", GameState.haptics, func(v):
		GameState.haptics = v
		GameState.save_stats())
	_toggle(box, "Reduced motion", GameState.reduced_motion, func(v):
		GameState.reduced_motion = v
		GameState.save_stats())
	_page.add_child(UIKit.button("Replay tutorial", func():
		GameState.onboarding_done = false
		GameState.save_stats()
		_start_level(Levels.id_for(1)), 56))

func _toggle(parent: Control, text: String, on: bool, cb: Callable) -> void:
	var t := CheckButton.new()
	t.text = text
	t.button_pressed = on
	t.custom_minimum_size = Vector2(0, Design.TOUCH_MIN)
	t.toggled.connect(cb)
	parent.add_child(t)

# --- Themes ------------------------------------------------------------------------------

## Every theme is free; selection only changes visuals and sounds (scores and levels are shared).
func _build_themes() -> void:
	UIKit.header(_page, "Themes", _home)
	_page.add_child(UIKit.label("Pick the objects you merge. All themes are free.", UIKit.SIZE_SMALL, UIKit.DIM))
	for id in Themes.ORDER:
		var t := Themes.info(id)
		var box := UIKit.card(_page, Color(t.bg[1]).lerp(Design.SURFACE, 0.35))
		var head := HBoxContainer.new()
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UIKit.label(t.name, 22, Color(t.accent), false))
		col.add_child(UIKit.label(t.tagline, UIKit.SIZE_SMALL, UIKit.DIM, false))
		head.add_child(col)
		var prog := Progress.theme_progress(id)
		head.add_child(UIKit.label("%d/%d" % [prog.found, prog.total], UIKit.SIZE_SMALL, UIKit.DIM, false))
		box.add_child(head)
		box.add_child(theme_preview(id))
		var chosen: bool = GameState.theme_id == id
		var b := UIKit.button("✓ Selected" if chosen else "Select", func():
			GameState.theme_id = id
			GameState.save_stats()
			Audio.play("reward")
			show_page("themes"), 52, "" if chosen else "PrimaryButton")
		b.disabled = chosen
		box.add_child(b)

## Preview strip: theme background with its 7 objects, smallest to largest.
static func theme_preview(id: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 78)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		Themes.draw_background(c, Rect2(Vector2.ZERO, c.size), id)
		var step := c.size.x / 7.0
		for l in range(1, 8):
			var r := 13.0 + l * 2.2
			Orb.draw_orb(c, Vector2(step * (l - 0.5), c.size.y / 2.0 + 4), minf(r, step * 0.42), l, "", id))
	return c

# --- Collection book ------------------------------------------------------------------------

func _build_collection() -> void:
	UIKit.header(_page, "Collection", _home)
	var total := 0
	for id in Themes.ORDER:
		total += Progress.theme_progress(id).found
	var all := Themes.ORDER.size() * OrbData.MAX_LEVEL
	_page.add_child(UIKit.label("%d / %d discovered" % [total, all], UIKit.SIZE_BODY, UIKit.GOLD))
	var bar := ProgressBar.new()
	bar.max_value = all
	bar.value = total
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	_page.add_child(bar)
	_page.add_child(UIKit.label("Merge to discover new objects in each theme.", UIKit.SIZE_SMALL, UIKit.DIM))
	for id in Themes.ORDER:
		var t := Themes.info(id)
		var prog := Progress.theme_progress(id)
		var box := UIKit.card(_page)
		var head := HBoxContainer.new()
		var name_l := UIKit.label(t.name, 20, Color(t.accent), false)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name_l)
		head.add_child(UIKit.label("%d%%" % prog.percent, UIKit.SIZE_BODY, Design.TEXT if prog.percent < 100 else UIKit.GOLD, false))
		box.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", Design.S_S)
		grid.add_theme_constant_override("v_separation", Design.S_S)
		for l in range(1, OrbData.MAX_LEVEL + 1):
			grid.add_child(_collection_cell(id, l))
		box.add_child(grid)

## One book entry: discovered = object + name; locked = dark silhouette + "???". Level shown either way.
func _collection_cell(id: String, l: int) -> Control:
	var found := Progress.is_discovered(id, l)
	var def := Themes.object(id, l)
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 0)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(0, 62)
	pic.draw.connect(func():
		pic.draw_style_box(Design.flat(Color(0, 0, 0, 0.25), Design.R_MD), Rect2(Vector2.ZERO, pic.size))
		var at := pic.size / 2.0
		if found:
			Orb.draw_orb(pic, at, 21, l, "", id)
		else:
			var tex := Themes.texture(id, l)
			if tex:
				pic.draw_texture_rect(tex, Rect2(at - Vector2(25, 25), Vector2(50, 50)), false, Color(0, 0, 0, 0.55))
			else:
				pic.draw_circle(at, 21, Color(0, 0, 0, 0.45))
			Icons.draw(pic, "lock", at, 20, Color(1, 1, 1, 0.55)))
	cell.add_child(pic)
	var n := UIKit.label(def.name if found else "???", 12, Design.TEXT if found else UIKit.DIM)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	n.clip_text = true
	cell.add_child(n)
	cell.add_child(UIKit.label("Lv %d" % l, 11, UIKit.DIM))
	return cell

# --- Start a run ---------------------------------------------------------------------

func _start(mode: String, challenge: String) -> void:
	GameState.start(mode, challenge, _difficulty)
	get_tree().change_scene_to_file(GAME_SCENE)
