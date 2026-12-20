## Menu hub. Each screen is a page built fresh when opened (always shows current data,
## and only one page's nodes exist at a time).
extends Control

const GAME_SCENE := "res://scenes/Main.tscn"
const PAGES := ["home", "campaign", "challenges", "missions", "achievements", "rewards", "cosmetics", "profile"]

var _difficulty := GameState.difficulty
var _scroll := ScrollContainer.new()
var _page := VBoxContainer.new()
var _popup: Control
var current_page := ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#1B1446")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(_scroll)
	var start: String = GameState.return_page if GameState.return_page in PAGES else "home"
	GameState.return_page = ""
	show_page(start)

func show_page(page: String) -> void:
	current_page = page
	_close_popup()
	if is_instance_valid(_page):
		_page.queue_free()
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 12)
	_scroll.add_child(_page)
	_scroll.scroll_vertical = 0
	call("_build_" + page)
	UIKit.fade_in(_page)

func _home() -> void:
	show_page("home")

# --- Home ----------------------------------------------------------------------

func _build_home() -> void:
	_page.add_child(UIKit.label("FLING MERGE", 34))
	_page.add_child(UIKit.label("● %d Merge Coins" % Progress.coins, UIKit.SIZE_BODY, UIKit.GOLD))
	var done := Progress.levels_completed()
	_page.add_child(UIKit.button("Campaign   %d/%d   ★%d" % [done, Levels.COUNT, Progress.total_stars()],
			show_page.bind("campaign"), 60))
	var b := GameState.bests
	_page.add_child(UIKit.button("Classic   (best %d)" % b.classic, _start.bind("classic", "")))
	_page.add_child(UIKit.button("Time Attack   (best %d)" % b.time_attack, _start.bind("time_attack", "")))
	_page.add_child(UIKit.button("Relax   (best %d)" % b.relax, _start.bind("relax", "")))
	_page.add_child(UIKit.button("Challenges   (%d/%d)" % [GameState.challenges_completed.size(),
			Challenges.LIST.size()], show_page.bind("challenges")))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var claim := Progress.claimable_missions()
	grid.add_child(UIKit.button("Missions" + (" (%d!)" % claim if claim > 0 else ""), show_page.bind("missions"), 48))
	grid.add_child(UIKit.button("Achievements %d/%d" % [Progress.achievements.size(), ProgressData.ACHIEVEMENTS.size()],
			show_page.bind("achievements"), 48))
	grid.add_child(UIKit.button("Cosmetics", show_page.bind("cosmetics"), 48))
	grid.add_child(UIKit.button("Rewards", show_page.bind("rewards"), 48))
	grid.add_child(UIKit.button("Profile", show_page.bind("profile"), 48))
	_page.add_child(grid)

	_page.add_child(UIKit.label("Difficulty (Classic / Time Attack / Relax / Challenges)", UIKit.SIZE_SMALL, UIKit.DIM))
	var row := HBoxContainer.new()
	var group := ButtonGroup.new()
	for id in Difficulty.PROFILES:
		var t := Button.new()
		t.text = Difficulty.PROFILES[id].name
		t.toggle_mode = true
		t.button_group = group
		t.button_pressed = id == _difficulty
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.custom_minimum_size = Vector2(0, 40)
		t.pressed.connect(func(): _difficulty = id)
		row.add_child(t)
	_page.add_child(row)

	var audio := HBoxContainer.new()
	audio.add_child(UIKit.label("Sound", UIKit.SIZE_SMALL, UIKit.DIM, false))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = GameState.volume
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.drag_ended.connect(func(_c): Audio.set_volume(slider.value))
	audio.add_child(slider)
	var mute := CheckButton.new()
	mute.text = "Mute"
	mute.button_pressed = GameState.muted
	mute.toggled.connect(Audio.set_muted)
	audio.add_child(mute)
	_page.add_child(audio)

# --- Campaign map -----------------------------------------------------------------

func _build_campaign() -> void:
	UIKit.header(_page, "Campaign", _home)
	var current_btn: Button
	for w in Levels.WORLDS.size():
		var world: Dictionary = Levels.WORLDS[w]
		var prog := Progress.world_progress(w)
		var box := UIKit.card(_page, Color(world.color, 0.18))
		box.add_child(UIKit.label(world.name, 22, world.color))
		box.add_child(UIKit.label("%d/%d levels   ★ %d/%d" % [prog.done, Levels.PER_WORLD, prog.stars,
				Levels.PER_WORLD * 3], UIKit.SIZE_SMALL, UIKit.DIM))
		var bar := ProgressBar.new()
		bar.max_value = Levels.PER_WORLD
		bar.value = prog.done
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		box.add_child(bar)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		box.add_child(grid)
		for i in Levels.PER_WORLD:
			var n := w * Levels.PER_WORLD + i + 1
			var id := Levels.id_for(n)
			var b := Button.new()
			b.custom_minimum_size = Vector2(56, 56)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 13)
			var stars := Progress.level_stars(id)
			if not Progress.is_unlocked(n):
				b.text = "%d\n—" % n
				b.disabled = true
			elif stars > 0:
				b.text = "%d\n%s" % [n, UIKit.stars_text(stars)]
			else:
				b.text = "%d\nPLAY" % n  # the current level
				b.add_theme_color_override("font_color", UIKit.GOLD)
				current_btn = b
			b.pressed.connect(_show_level_popup.bind(n))
			grid.add_child(b)
	if current_btn:
		await get_tree().process_frame  # wait for layout, then jump to the current level
		if is_instance_valid(current_btn):
			_scroll.ensure_control_visible(current_btn)

func _show_level_popup(n: int) -> void:
	var cfg := Levels.get_by_index(n)
	var obj: Dictionary = cfg.objective
	_close_popup()
	_popup = ColorRect.new()
	(_popup as ColorRect).color = Color(0, 0, 0, 0.6)
	_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_popup)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup.add_child(center)
	var box := UIKit.card(center, Color("#2A2160"))
	box.custom_minimum_size = Vector2(300, 0)
	box.add_child(UIKit.label("Level %d" % n, UIKit.SIZE_SMALL, Levels.WORLDS[cfg.world].color))
	box.add_child(UIKit.label(cfg.name, UIKit.SIZE_TITLE))
	box.add_child(UIKit.label(UIKit.stars_text(Progress.level_stars(cfg.id)), 30, UIKit.GOLD))
	box.add_child(UIKit.label("Goal: " + cfg.description))
	var t: Dictionary = cfg.stars
	box.add_child(UIKit.label("★★ in ≤%d launches   ★★★ in ≤%d" % [t.two.max_launches, t.three.max_launches],
			UIKit.SIZE_SMALL, UIKit.DIM))
	if not cfg.obstacles.is_empty():
		box.add_child(UIKit.label("Obstacles: " + ", ".join(cfg.obstacles.map(func(o): return o.type)),
				UIKit.SIZE_SMALL, UIKit.DIM))
	if not cfg.specials.is_empty():
		box.add_child(UIKit.label("Special orbs: " + ", ".join(cfg.specials), UIKit.SIZE_SMALL, UIKit.DIM))
	var best: int = Progress.levels.get(cfg.id, {}).get("score", 0)
	if best > 0:
		box.add_child(UIKit.label("Best score %d" % best, UIKit.SIZE_SMALL, UIKit.DIM))
	box.add_child(UIKit.button("Play", _start_level.bind(cfg.id)))
	box.add_child(UIKit.button("Close", _close_popup, 44))
	UIKit.fade_in(_popup)

func _close_popup() -> void:
	if is_instance_valid(_popup):
		_popup.queue_free()
	_popup = null

func _start_level(id: String) -> void:
	GameState.start("campaign", id, Levels.get_by_id(id).difficulty)
	get_tree().change_scene_to_file(GAME_SCENE)

# --- Challenges ------------------------------------------------------------------

func _build_challenges() -> void:
	UIKit.header(_page, "Challenges", _home)
	for c in Challenges.LIST:
		var mark := "✓ " if c.id in GameState.challenges_completed else ""
		var reward := ", ".join(c.reward.keys().map(func(k): return "%s x%d" % [PowerUps.DATA[k].name, c.reward[k]]))
		var b := UIKit.button("%s%s\n%s\nReward: %s + %d coins" % [mark, c.name, c.description, reward,
				Progress.CHALLENGE_COINS], _start.bind("challenge", c.id), 96)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_page.add_child(b)

# --- Missions ----------------------------------------------------------------------

func _build_missions() -> void:
	UIKit.header(_page, "Daily Missions", _home)
	_page.add_child(UIKit.label("New missions every day (%s)" % Progress.daily.date, UIKit.SIZE_SMALL, UIKit.DIM))
	for m in Progress.missions():
		var def := Progress.mission_def(m.id)
		var box := UIKit.card(_page)
		box.add_child(UIKit.label(def.text, UIKit.SIZE_BODY, Color.WHITE, false))
		var bar := ProgressBar.new()
		bar.max_value = def.target
		bar.value = m.progress
		box.add_child(bar)
		var reward := "%d coins" % def.reward.coins
		for k in def.reward:
			if k != "coins":
				reward += " + %s x%d" % [PowerUps.DATA[k].name, def.reward[k]]
		var done: bool = m.progress >= def.target
		var label := "Claimed" if m.claimed else ("Claim " + reward if done else reward)
		var b := UIKit.button(label, _claim.bind(m.id), 44)
		b.disabled = m.claimed or not done
		box.add_child(b)

func _claim(id: String) -> void:
	if Progress.claim_mission(id):
		show_page("missions")

# --- Achievements ---------------------------------------------------------------------

func _build_achievements() -> void:
	UIKit.header(_page, "Achievements", _home)
	for def in ProgressData.ACHIEVEMENTS:
		var got: bool = Progress.achievements.has(def.id)
		var box := UIKit.card(_page, Color(UIKit.GOLD, 0.15) if got else UIKit.CARD)
		box.add_child(UIKit.label(("★ " if got else "") + def.name, UIKit.SIZE_BODY,
				UIKit.GOLD if got else UIKit.DIM, false))
		var v := mini(Progress.stat_value(def.stat), def.target)
		box.add_child(UIKit.label("%s   %d/%d   +%d coins" % [def.text, v, def.target, def.coins],
				UIKit.SIZE_SMALL, UIKit.DIM, false))

# --- Rewards (wallet) -------------------------------------------------------------------

func _build_rewards() -> void:
	UIKit.header(_page, "Rewards", _home)
	_page.add_child(UIKit.label("● %d Merge Coins" % Progress.coins, 26, UIKit.GOLD))
	_page.add_child(UIKit.label("Earn coins from levels, stars, missions, achievements and challenges.",
			UIKit.SIZE_SMALL, UIKit.DIM))
	var box := UIKit.card(_page)
	var recent := Progress.history.slice(-30)
	recent.reverse()
	if recent.is_empty():
		box.add_child(UIKit.label("No rewards yet", UIKit.SIZE_SMALL, UIKit.DIM))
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
	UIKit.header(_page, "Cosmetics", _home)
	_page.add_child(UIKit.label("● %d Merge Coins" % Progress.coins, UIKit.SIZE_BODY, UIKit.GOLD))
	for type in Cosmetics.TYPES:
		var box := UIKit.card(_page)
		box.add_child(UIKit.label(Cosmetics.TYPES[type], UIKit.SIZE_BODY, Color.WHITE, false))
		for it in Cosmetics.ITEMS:
			if it.type != type:
				continue
			var row := HBoxContainer.new()
			var name_l := UIKit.label(it.name, UIKit.SIZE_BODY, Color.WHITE, false)
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_l)
			var b := Button.new()
			b.custom_minimum_size = Vector2(130, 40)
			var u: Dictionary = it.unlock
			if Cosmetics.selected(type) == it.id:
				b.text = "Selected"
				b.disabled = true
			elif Progress.is_owned(it.id):
				b.text = "Select"
				b.pressed.connect(func():
					Progress.select_cosmetic(it.id)
					show_page("cosmetics"))
			elif u.has("coins"):
				b.text = "Buy ● %d" % u.coins
				b.disabled = Progress.coins < u.coins
				b.pressed.connect(func():
					if Progress.buy_cosmetic(it.id):
						show_page("cosmetics"))
			else:
				b.text = "★ %d needed" % u.stars if u.has("stars") else "Achievement"
				b.disabled = true
			row.add_child(b)
			box.add_child(row)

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
	cos.add_child(UIKit.label("Unlocked cosmetics", UIKit.SIZE_BODY, Color.WHITE, false))
	for id in Progress.owned:
		var it := Cosmetics.get_item(id)
		cos.add_child(UIKit.label("%s — %s" % [Cosmetics.TYPES[it.type], it.name], UIKit.SIZE_SMALL, UIKit.DIM, false))

# --- Start a run ---------------------------------------------------------------------

func _start(mode: String, challenge: String) -> void:
	GameState.start(mode, challenge, _difficulty)
	get_tree().change_scene_to_file(GAME_SCENE)
