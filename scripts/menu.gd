## Menu hub. Home has the logo, a big PLAY (continues the campaign), shortcuts and a bottom
## nav. Each page is built fresh when opened (current data, one page's nodes at a time).
extends Control

const GAME_SCENE := "res://scenes/Main.tscn"
const PAGES := ["home", "campaign", "modes", "challenges", "missions", "achievements", "rewards",
		"cosmetics", "profile", "settings", "themes", "collection", "shop", "remove_ads"]

var _difficulty := GameState.difficulty
var _safe := MarginContainer.new()
var _scroll := ScrollContainer.new()
var _page := VBoxContainer.new()
var _nav := PanelContainer.new()  # BottomToolbar: outside the scroll so it stays put
var _top := PanelContainer.new()  # TopToolbar: fixed, receives the page's "toolbar" row
var _fade := Control.new()        # Adventure-only soft transition under the TopToolbar
## Bottom nav entries: [icon, caption, page]. Shown on home and on these pages.
const NAV := [["mission", "Missions", "missions"], ["trophy", "Awards", "achievements"],
		["gift", "Collection", "collection"], ["palette", "Style", "cosmetics"], ["settings", "Settings", "settings"]]
var _popup: Control
var current_page := ""
var _campaign_world := -1  # world shown on the campaign page (-1 = the one with the current level)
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
	# MenuRoot > Background, SafeArea > VBox > TopToolbar (fixed) / content (scrolls) / BottomToolbar (fixed)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", Design.S_S)
	_safe.add_child(frame)
	_top.add_theme_stylebox_override("panel", toolbar_box())
	_top.custom_minimum_size = Vector2(0, 60)
	frame.add_child(_top)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var content := Control.new()  # ContentViewport: the only scrolling region
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.clip_contents = true
	frame.add_child(content)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(_scroll)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_fade.custom_minimum_size = Vector2(0, 36)
	_fade.draw.connect(func():  # toolbar surface melting into the campaign world
		var c := Design.BG_TOP
		_fade.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(_fade.size.x, 0), Vector2(_fade.size.x, _fade.size.y), Vector2(0, _fade.size.y)]),
				PackedColorArray([Color(c, 0.85), Color(c, 0.85), Color(c, 0.0), Color(c, 0.0)])))
	content.add_child(_fade)
	_nav.add_theme_stylebox_override("panel", toolbar_box())
	frame.add_child(_nav)
	Monetization.store.purchase_result.connect(_on_purchase_result)
	Monetization.store.restore_result.connect(_on_restore_result)
	Monetization.store.products_updated.connect(_refresh_store_pages)
	Monetization.entitlements_changed.connect(_refresh_store_pages)
	Monetization.ads.availability_changed.connect(_refresh_store_pages)
	Progress.level_up.connect(_celebrate_level_up)
	_celebrate_level_up.call_deferred()  # level-ups earned during the last game
	var start: String = GameState.return_page if GameState.return_page in PAGES else "home"
	GameState.return_page = ""
	var routed := NotificationManager.take_route()  # opened from a notification
	show_page(routed if routed in PAGES else start)
	NotificationManager.changed.connect(_on_notifications_changed)
	if NotificationManager.should_show_prompt():
		_show_notification_prompt.call_deferred()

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

func show_page(page: String, animate := true) -> void:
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
	_lift_toolbar()
	_fade.visible = page == "campaign"
	_build_nav()
	if animate:
		UX.page_in(_page)
		if page != "home":  # home has its own entrance
			UX.stagger_in(_page)

## Shared surface for both fixed toolbars: soft, translucent, rounded, no heavy shadow.
static func toolbar_box() -> StyleBoxFlat:
	var sb := Design.flat(Color(Design.SURFACE, 0.72), Design.R_LG)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.08)
	sb.set_content_margin_all(Design.S_XS)
	sb.content_margin_left = Design.S_S
	sb.content_margin_right = Design.S_S
	return sb

## Moves the page's toolbar row (UIKit.header / home top bar) into the fixed TopToolbar.
func _lift_toolbar() -> void:
	for c in _top.get_children():
		c.queue_free()
	var bar: Control = null
	for c in _page.get_children():
		if c.has_meta("toolbar"):
			bar = c
			break
	_top.visible = bar != null
	if bar:
		_page.remove_child(bar)
		_top.add_child(bar)

## Rebuilds the open page in place (no animation, same scroll position).
func _rebuild_page() -> void:
	var y := _scroll.scroll_vertical
	show_page(current_page, false)
	await get_tree().process_frame
	_scroll.scroll_vertical = y

func _home() -> void:
	show_page("home")

# --- Home ----------------------------------------------------------------------

func _build_home() -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", Design.S_S)
	top.set_meta("toolbar", true)
	top.add_child(HomeWidgets.avatar(show_page.bind("profile")))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(HomeWidgets.round_icon("gift", "Shop", show_page.bind("shop"), Design.SECONDARY))
	top.add_child(UIKit.coin_pill(show_page.bind("shop")))
	_page.add_child(top)
	_page.add_child(_flex(1.0))
	_page.add_child(Logo.new())
	_page.add_child(_flex(0.6))

	# PLAY is the free Classic game (no finish target); stars live in Adventure.
	var play := HomeWidgets.play_button(_start.bind("classic", ""))
	_page.add_child(play)
	var best: int = GameState.bests.classic
	_page.add_child(UIKit.label(L.t("Classic · Best %d") % best if best > 0 else "Classic · No goal, just merge!",
			UIKit.SIZE_BODY, Design.TEXT_DIM))
	play.ready.connect(func(): UX.pulse(play, 0.025, 1.8))

	var open_modes := GameModeRegistry.MODES.filter(func(m): return GameModeRegistry.is_unlocked(m.id)).size()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_M)
	var cards := [
		HomeWidgets.category_card("campaign", "Adventure", "%d / %d" % [Progress.levels_completed(), Levels.COUNT], show_page.bind("campaign")),
		HomeWidgets.category_card("modes", "Game Modes", L.t("%d open") % open_modes, show_page.bind("modes")),
		HomeWidgets.category_card("themes", "Themes", Themes.info(GameState.theme_id).name, show_page.bind("themes")),
	]
	for i in cards.size():
		row.add_child(cards[i])
		UX.pop_in(cards[i], 0.08 + i * 0.07, 0.85)
	_page.add_child(row)
	_page.add_child(_flex(1.2))

## Spacer that shares the leftover height on tall screens (no dead band above the nav).
func _flex(ratio: float) -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c

## Bottom nav bar: rebuilt per page so the active item and badges are current.
func _build_nav() -> void:
	for c in _nav.get_children():
		c.queue_free()
	_nav.visible = current_page == "home" or NAV.any(func(it): return it[2] == current_page)
	if not _nav.visible:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_XS)
	for it in NAV:
		var badge := Progress.open_missions() if it[2] == "missions" else 0
		var dot: bool = it[2] == "collection" and Progress.new_discoveries() > 0
		var page: String = it[2]
		row.add_child(HomeWidgets.nav_item(it[0], it[1], current_page == page, badge, dot,
				func(): show_page("home" if current_page == page else page)))
	_nav.add_child(row)

# --- Game modes ---------------------------------------------------------------------

func _build_modes() -> void:
	UIKit.header(_page, "Game Modes", _home)
	for m in GameModeRegistry.MODES:
		_mode_card(m)
	_page.add_child(UIKit.button(L.t("Theme: %s  ›") % L.t(Themes.info(GameState.theme_id).name),
			show_page.bind("themes"), 56))
	_page.add_child(UIKit.button(L.t("Challenges   %d/%d ✓") % [GameState.challenges_completed.size(),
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

## One card per registered mode: art, name, description, progress, lock state, play buttons.
func _mode_card(m: Dictionary) -> void:
	var accent := Color(m.color)
	var card := UIKit.toy_card(_page, accent)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_M)
	row.add_child(ModeArt.new(m.art, accent))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := UIKit.label(m.name, 22, Design.TEXT, false)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(name)
	var desc := UIKit.label(m.desc, UIKit.SIZE_SMALL, Design.TEXT, false)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(desc)
	var st := GameState.mode_stat(m.id)
	var levels := GameModeRegistry.level_count(m.id)
	var prog := L.t("Best %d") % GameState.bests.get(m.id, st.best)
	if levels > 0:
		prog += L.t("  ·  Level %d/%d") % [mini(st.level, levels), levels]
	var chip := PanelContainer.new()
	chip.theme_type_variation = "ChipPanel"
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.add_child(UIKit.label(prog, UIKit.SIZE_SMALL, Design.GOLD, false))
	col.add_child(chip)
	row.add_child(col)
	card.add_child(row)
	if not GameModeRegistry.is_unlocked(m.id):
		var need := int(m.unlock_games) - GameState.games_played
		var lock := UIKit.button(L.t("Locked · play 1 more game") if need == 1 else L.t("Locked · play %d more games") % need, func(): pass, 52)
		lock.disabled = true
		card.add_child(lock)
		return
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", Design.S_S)
	if m.id != "target_hunt":
		btns.add_child(UIKit.button("Play" if levels == 0 else "Endless", _start_mode.bind(m.id, 0), 56, "LightButton"))
	if levels > 0:
		var n := mini(st.level, levels)
		btns.add_child(UIKit.button(L.t("Level %d ▶") % n, _start_mode.bind(m.id, n), 56, "PrimaryButton"))
	card.add_child(btns)

func _start_mode(id: String, level: int) -> void:
	GameModes.start(get_tree(), id, level, _difficulty)

# --- Campaign map -----------------------------------------------------------------

func _build_campaign() -> void:
	UIKit.header(_page, "Adventure", _home)
	var cur_world := clampi((Progress.unlocked - 1) / Levels.PER_WORLD, 0, Levels.WORLDS.size() - 1)
	if _campaign_world < 0:
		_campaign_world = cur_world
	# world selector: one small chip per world (art, short name, lock / done badge)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	for w in Levels.WORLDS.size():
		chips.add_child(_world_chip(w))
	_page.add_child(chips)
	_page.add_child(MapWorld.header_card(_campaign_world))
	var mw := MapWorld.new()
	mw.setup(_campaign_world)
	mw.level_pressed.connect(_show_level_popup)
	_page.add_child(mw)
	var current := mw.current_button
	if current:
		await get_tree().process_frame  # wait for layout, then center the current level
		await get_tree().process_frame
		if is_instance_valid(current) and is_instance_valid(_scroll):
			var y := current.global_position.y - _page.global_position.y
			_scroll.scroll_vertical = int(y - _scroll.size.y * 0.45)

func _world_chip(w: int) -> DrawButton:
	var tex_path := "res://assets/ui/worlds/world_%d.png" % w
	var tex: Texture2D = load(tex_path) if ResourceLoader.exists(tex_path) else null
	var col: Color = Levels.WORLDS[w].color
	var open: bool = Progress.is_unlocked(w * Levels.PER_WORLD + 1)
	var done: bool = Progress.world_progress(w).done >= Levels.PER_WORLD
	var sel := w == _campaign_world
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, 78)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = L.t(Levels.WORLDS[w].name)
	b.painter = func(ci: Control, sz: Vector2):
		var sb := Design.flat(Design.SURFACE.lerp(col, 0.4 if sel else 0.12), Design.R_MD)
		sb.set_border_width_all(2 if sel else 1)
		sb.border_color = Design.GOLD if sel else Color(1, 1, 1, 0.08)
		ci.draw_style_box(sb, Rect2(Vector2.ZERO, sz))
		if tex:
			ci.draw_texture_rect(tex, Rect2((sz.x - 44) / 2, 6, 44, 44), false, Color.WHITE if open else Color(1, 1, 1, 0.45))
		var name := L.t(Levels.WORLDS[w].name).get_slice(" ", 0)
		var fs := 11
		while fs > 8 and Design.bold_font().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > sz.x - 6:
			fs -= 1  # long names (Gökkuşağı) shrink to fit the chip
		ci.draw_string(Design.bold_font(), Vector2(0, 68), name, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, Design.TEXT if open else Design.TEXT_MUTED)
		if not open:
			Icons.draw(ci, "lock", Vector2(sz.x - 11, 12), 12, Color(1, 1, 1, 0.7))
		elif done:
			ci.draw_circle(Vector2(sz.x - 11, 12), 8, Color("#4DBB5A"))
			ci.draw_string(Design.bold_font(), Vector2(sz.x - 19, 16), "✓", HORIZONTAL_ALIGNMENT_CENTER, 16, 11, Color.WHITE)
	b.pressed.connect(func():
		_campaign_world = w
		_rebuild_page())
	return b

func _show_level_popup(n: int) -> void:
	var cfg := Levels.get_by_index(n)
	var box := _open_modal()
	box.add_theme_constant_override("separation", Design.S_S)
	var head := HBoxContainer.new()
	var world_l := UIKit.label(L.t("%s · Level %d") % [L.t(Levels.WORLDS[cfg.world].name), n], UIKit.SIZE_SMALL,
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
	var goal := UIKit.plain_card(box, Color(0, 0, 0, 0.25))
	goal.add_child(UIKit.label("GOAL", UIKit.SIZE_SMALL, UIKit.DIM))
	goal.add_child(UIKit.label(cfg.description, 20))
	var t: Dictionary = cfg.stars
	goal.add_child(UIKit.label(L.t("★★ ≤%d launches   ★★★ ≤%d") % [t.two.max_launches, t.three.max_launches], UIKit.SIZE_SMALL, UIKit.DIM))
	if not cfg.obstacles.is_empty() or not cfg.specials.is_empty():
		var extras: Array = cfg.obstacles.map(func(o): return o.type) + cfg.specials
		goal.add_child(UIKit.label(L.t("New: %s") % ", ".join(extras), UIKit.SIZE_SMALL, UIKit.DIM))
	var best: int = Progress.levels.get(cfg.id, {}).get("score", 0)
	if best > 0:
		box.add_child(UIKit.label(L.t("Best score %d") % best, UIKit.SIZE_SMALL, UIKit.GOLD))
	box.add_child(UIKit.button("PLAY", _start_level.bind(cfg.id), 64, "PrimaryButton"))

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
		col.add_child(UIKit.label(("✓ " if done else "") + L.t(c.name), 20, Design.TEXT, false))
		var d := UIKit.label(c.description, UIKit.SIZE_SMALL, UIKit.DIM)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(d)
		var reward := ", ".join(c.reward.keys().map(func(k): return "%s x%d" % [L.t(PowerUps.DATA[k].name), c.reward[k]]))
		col.add_child(UIKit.label(L.t("%s + %d coins") % [reward, Progress.CHALLENGE_COINS], UIKit.SIZE_SMALL, UIKit.GOLD, false))
		row.add_child(col)
		var play := DrawButton.icon("play", Vector2(60, 60), "PrimaryButton", "")
		play.tooltip_text = L.t("Play %s") % L.t(c.name)
		play.pressed.connect(_start.bind("challenge", c.id))
		row.add_child(play)
		card.add_child(row)

# --- Missions ----------------------------------------------------------------------

func _build_missions() -> void:
	UIKit.header(_page, "Daily Missions", _home)
	_free_rewards_card()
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
		var reward := L.t("%d coins") % def.reward.coins
		for k in def.reward:
			if k != "coins":
				reward += " + %s" % L.t(PowerUps.DATA[k].name)
		var text := "Claimed ✓" if m.claimed else (L.t("Claim  %s") % reward if done else reward)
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
	Progress.check_achievements()  # new awards already earned by existing saves unlock here
	_page.add_child(UIKit.label(L.t("%d / %d unlocked") % [Progress.achievements.size(), ProgressData.ACHIEVEMENTS.size()], UIKit.SIZE_SMALL, UIKit.DIM))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	bar.max_value = ProgressData.ACHIEVEMENTS.size()
	bar.value = Progress.achievements.size()
	_page.add_child(bar)
	for g in ProgressData.ACHIEVEMENT_GROUPS:
		var defs := ProgressData.ACHIEVEMENTS.filter(func(d): return d.stat in g[1])
		var done := defs.filter(func(d): return Progress.achievements.has(d.id)).size()
		var head := HBoxContainer.new()
		var t := UIKit.label(g[0], 20, Design.TEXT, false)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		head.add_child(UIKit.label("%d/%d" % [done, defs.size()], UIKit.SIZE_SMALL, UIKit.DIM, false))
		_page.add_child(head)
		for def in defs:
			_achievement_card(def)

func _achievement_card(def: Dictionary) -> void:
	var got: bool = Progress.achievements.has(def.id)
	var box := UIKit.card(_page, Color(Design.GOLD, 0.16) if got else Color(0, 0, 0, 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_M)
	row.add_child(UIKit.icon("trophy" if got else "lock", 36, Design.GOLD if got else Color(1, 1, 1, 0.4)))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(UIKit.label(def.name, UIKit.SIZE_BODY, Design.GOLD if got else Design.TEXT, false))
	var v := mini(Progress.stat_value(def.stat), def.target)
	col.add_child(UIKit.label("%s · %d/%d" % [L.t(def.text), v, def.target], UIKit.SIZE_SMALL, UIKit.DIM, false))
	if not got:
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 6)
		pb.max_value = def.target
		pb.value = v
		col.add_child(pb)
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
		"level": return L.t("Cleared level %d") % parts[1].trim_prefix("L").to_int()
		"star": return L.t("Star %s on level %d") % [parts[2], parts[1].trim_prefix("L").to_int()]
		"stars_milestone": return L.t("%s stars milestone") % parts[1]
		"mission": return L.t("Mission: %s") % L.t(Progress.mission_def(parts[2]).get("text", parts[2]))
		"ach": return "Achievement"
		"challenge": return L.t("Challenge: %s") % L.t(Challenges.get_by_id(parts[1]).get("name", parts[1]))
		"cosmetic": return L.t("Bought %s") % L.t(Cosmetics.get_item(parts[1]).get("name", parts[1]))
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
	Progress.check_achievements()  # awards whose goal was met outside a game event
	UIKit.header(_page, "PROFILE", _home)
	ProfilePage.build(_page, show_page, _edit_name, _rebuild_page)

## Modal shell (scrim + centered panel); returns the panel's content stack.
func _open_modal(width := 310) -> VBoxContainer:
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
	panel.custom_minimum_size = Vector2(width, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Design.S_M)
	panel.add_child(box)
	UX.pop_in(panel, 0.0, 0.8)
	return box

func _edit_name() -> void:
	var box := _open_modal()
	box.add_child(UIKit.title("Your Name"))
	var input := LineEdit.new()
	input.text = Progress.player_name
	input.max_length = 16
	input.custom_minimum_size = Vector2(0, 52)
	input.select_all_on_focus = true
	box.add_child(input)
	box.add_child(UIKit.label("Only shown on this device.", UIKit.SIZE_SMALL, Design.TEXT_DIM))
	var save := func():
		if Progress.set_player_name(input.text):
			_close_popup()
			_rebuild_page()
	input.text_submitted.connect(func(_t): save.call())
	box.add_child(UIKit.button("Save", save, 56, "PrimaryButton"))
	box.add_child(UIKit.button("Cancel", _close_popup, 48, "FlatButton"))
	input.grab_focus.call_deferred()

## Celebrates queued player level-ups (earned in a game or right here), one modal for all.
func _celebrate_level_up(_level := 0, _reward := {}) -> void:
	if Progress.pending_level_ups.is_empty() or is_instance_valid(_popup):
		return
	var lvl: int = Progress.pending_level_ups.max()
	var coins := 0
	for l in Progress.pending_level_ups:
		coins += int(Progress.level_reward(l).get("coins", 0))
	Progress.pending_level_ups.clear()
	var box := _open_modal()
	var burst := Control.new()
	burst.custom_minimum_size = Vector2(0, 130)
	var t := [0.0]
	burst.draw.connect(func():
		var c := burst.size / 2
		for i in 12:  # rays
			var ang: float = TAU * i / 12.0 + t[0]
			burst.draw_line(c, c + Vector2(cos(ang), sin(ang)) * 64, Color(Design.GOLD, 0.35), 6)
		burst.draw_circle(c, 46, Design.PRIMARY)
		burst.draw_circle(c - Vector2(0, 3), 40, Design.PRIMARY.lightened(0.2))
		burst.draw_string(Design.bold_font(), c + Vector2(-46, 14), str(lvl), HORIZONTAL_ALIGNMENT_CENTER, 92, 40, Design.TEXT))
	if not UX.reduced_motion():
		burst.create_tween().set_loops().tween_method(func(v): t[0] = v; burst.queue_redraw(), 0.0, TAU / 12.0, 1.0)
	box.add_child(burst)
	box.add_child(UIKit.title("LEVEL UP!"))
	box.add_child(UIKit.label(L.t("You reached Level %d") % lvl, UIKit.SIZE_BODY, Design.TEXT_DIM))
	if coins > 0:
		box.add_child(UIKit.label(L.t("+%d coins") % coins, 22, Design.GOLD))
	Audio.play("challenge_complete")
	box.add_child(UIKit.button("Great!", func():
		_close_popup()
		if current_page in ["home", "profile"]:
			_rebuild_page(), 56, "PrimaryButton"))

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
	_language_row(box)
	_notifications_card()
	_privacy_card()
	_page.add_child(UIKit.button("Show intro again", func():
		GameState.intro_done = false
		GameState.save_stats()
		get_tree().change_scene_to_file("res://scenes/Intro.tscn"), 56))
	_page.add_child(UIKit.button("Replay tutorial", func():
		GameState.onboarding_done = false
		GameState.save_stats()
		_start_level(Levels.id_for(1)), 56))

# --- Notifications -------------------------------------------------------------------------

## Our own explanation first; the OS dialog only after "Enable Notifications".
func _show_notification_prompt() -> void:
	if is_instance_valid(_popup):
		return
	NotificationManager.mark_prompt_shown()
	var box := _open_modal()
	box.add_child(UIKit.title("Don't Miss Your Rewards!"))
	box.add_child(UIKit.label("Let us remind you about daily missions and new things to play.", UIKit.SIZE_BODY, UIKit.DIM))
	box.add_child(UIKit.button("Enable Notifications", func():
		_close_popup()
		NotificationManager.request_permission(), 56, "PrimaryButton"))
	box.add_child(UIKit.button("Not Now", _close_popup, 48, "FlatButton"))

func _on_notifications_changed() -> void:
	if current_page == "settings":
		_rebuild_page()

func _notifications_card() -> void:
	var nm = NotificationManager
	var box := UIKit.card(_page)
	box.add_child(UIKit.label("NOTIFICATIONS", UIKit.SIZE_SMALL, UIKit.DIM, false))
	if not nm.provider.is_available():
		box.add_child(UIKit.label("Notifications aren't supported on this device.", UIKit.SIZE_SMALL, UIKit.DIM))
		return
	if not nm.has_permission():
		var row := HBoxContainer.new()
		var l := UIKit.label("Notification permission not granted", UIKit.SIZE_SMALL, Design.GOLD, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(l)
		var allow := UIKit.button("Allow", nm.request_permission, 44, "PrimaryButton")
		allow.size_flags_horizontal = Control.SIZE_SHRINK_END
		allow.custom_minimum_size.x = 120
		row.add_child(allow)
		box.add_child(row)
	_toggle(box, "Enable Notifications", nm.notifications_enabled, func(v): nm.set_enabled(v))
	if not nm.notifications_enabled:
		return
	_toggle(box, "Daily Mission Reminders", nm.daily_mission_enabled, func(v): nm.set_kind_enabled("daily_mission", v))
	_toggle(box, "Comeback Reminders", nm.comeback_enabled, func(v): nm.set_kind_enabled("comeback", v))
	_toggle(box, "Collection Reminders", nm.collection_enabled, func(v): nm.set_kind_enabled("collection", v))
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", Design.S_S)
	var tl := UIKit.label("Reminder Time", UIKit.SIZE_BODY, Design.TEXT, false)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_row.add_child(tl)
	# half-hour steps between 09:00 and 20:30 (quiet hours are never offered)
	var step := func(d: int):
		var m: int = clampi(nm.preferred_hour * 60 + nm.preferred_minute + d * 30, nm.MIN_HOUR * 60, nm.MAX_HOUR * 60 + 30)
		nm.set_time(m / 60, m % 60)
	for part in [["−", -1], ["", 0], ["+", 1]]:
		if part[1] == 0:
			time_row.add_child(UIKit.label("%02d:%02d" % [nm.preferred_hour, nm.preferred_minute], 22, Design.GOLD, false))
			continue
		var b := UIKit.button(part[0], step.bind(part[1]), 44)
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.custom_minimum_size.x = 52
		time_row.add_child(b)
	box.add_child(time_row)

func _language_row(parent: Control) -> void:
	parent.add_child(UIKit.label("Language", UIKit.SIZE_SMALL, UIKit.DIM, false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for code in L.LANGS:
		var b := UIKit.button(L.LANG_NAMES[code], func():
			GameState.language = code
			GameState.save_stats()
			L.apply(code)
			_rebuild_page(), 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 17)
		b.disabled = GameState.language == code
		row.add_child(b)
	parent.add_child(row)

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
	_page.add_child(UIKit.label("Pick the objects you merge. Unlock themes with Merge Coins you earn by playing.", UIKit.SIZE_SMALL, UIKit.DIM))
	for id in Themes.ORDER:
		var t := Themes.info(id)
		var tc := theme_color(id)
		var chosen_now: bool = GameState.theme_id == id
		var box := UIKit.toy_card(_page, tc)
		# brighter, juicier card than the calm default; the chosen theme glows gold
		var sb: StyleBoxFlat = Design.card_box(Design.SURFACE.lerp(tc, 0.5), Design.S_M + 2)
		sb.border_color = Design.GOLD if chosen_now else tc.lightened(0.2)
		sb.set_border_width_all(3 if chosen_now else 2)
		sb.shadow_color = Color(Design.GOLD if chosen_now else tc, 0.45)
		sb.shadow_size = 14 if chosen_now else 8
		box.get_parent().add_theme_stylebox_override("panel", sb)
		box.add_child(_theme_scene(id))
		var head := HBoxContainer.new()
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UIKit.label(t.name, 26, Color.WHITE, false))
		col.add_child(UIKit.label(t.tagline, UIKit.SIZE_SMALL, Design.TEXT, false))
		head.add_child(col)
		var prog := Progress.theme_progress(id)
		var pc := PanelContainer.new()
		pc.theme_type_variation = "ChipPanel"
		pc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		pc.add_child(UIKit.label("%d%%" % prog.percent, UIKit.SIZE_SMALL, Design.GOLD, false))
		head.add_child(pc)
		if chosen_now and not GameState.reduced_motion:
			pc.pivot_offset = Vector2(24, 14)
			var tw := pc.create_tween().set_loops()
			tw.tween_property(pc, "scale", Vector2(1.12, 1.12), 0.5).set_trans(Tween.TRANS_SINE)
			tw.tween_property(pc, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
		box.add_child(head)
		box.add_child(CharacterStrip.new(id))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		bar.max_value = prog.total
		bar.value = prog.found
		box.add_child(bar)
		if not Monetization.theme_unlocked(id):
			_theme_unlock_row(box, id)
			continue
		var chosen: bool = GameState.theme_id == id
		var b := UIKit.button("✓ Selected" if chosen else "Select", func():
			GameState.theme_id = id
			GameState.save_stats()
			Audio.play("reward")
			_rebuild_page(), 52, "LightButton" if chosen else "PrimaryButton")
		b.disabled = chosen
		box.add_child(b)

## Live banner on top of a theme card: the theme's own animated scenery (sky, hills,
## decorations, floating characters) at full brightness.
func _theme_scene(id: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 120)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := MenuBackground.new()
	bg.theme_id = id
	bg.dim = 0.0
	c.add_child(bg)
	return c

## Bright card color per theme (the scenery's sky, "classic" gets the brand violet).
static func theme_color(id: String) -> Color:
	return {"fruit": Color("#FF7A5C"), "drink": Color("#22B8E0"), "sweet": Color("#F06AB0"),
			"animal": Color("#4DBB5A")}.get(id, Color("#7C5CFF"))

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
	Progress.mark_collection_seen()
	UIKit.header(_page, "Collection", _home)
	var total := 0
	for id in Themes.ORDER:
		total += Progress.theme_progress(id).found
	var all := Themes.ORDER.size() * OrbData.MAX_LEVEL
	_page.add_child(UIKit.label(L.t("%d / %d discovered") % [total, all], UIKit.SIZE_BODY, UIKit.GOLD))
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
		var tc := theme_color(id)
		var chosen_now: bool = GameState.theme_id == id
		var box := UIKit.toy_card(_page, tc)
		# brighter, juicier card than the calm default; the chosen theme glows gold
		var sb: StyleBoxFlat = Design.card_box(Design.SURFACE.lerp(tc, 0.5), Design.S_M + 2)
		sb.border_color = Design.GOLD if chosen_now else tc.lightened(0.2)
		sb.set_border_width_all(3 if chosen_now else 2)
		sb.shadow_color = Color(Design.GOLD if chosen_now else tc, 0.45)
		sb.shadow_size = 14 if chosen_now else 8
		box.get_parent().add_theme_stylebox_override("panel", sb)
		box.add_child(_theme_scene(id))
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
	cell.add_child(UIKit.label(L.t("Lv %d") % l, 11, UIKit.DIM))
	return cell

# --- Shop ------------------------------------------------------------------------------------

var _shop_status: Label
var _store_msg := ""

func _build_shop() -> void:
	UIKit.header(_page, "Shop", _home)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(UIKit.coin_pill(show_page.bind("rewards")))
	_page.add_child(top)
	_store_banner()
	_free_rewards_card()
	# Remove Ads
	var ra := UIKit.card(_page)
	ra.add_child(UIKit.label("Remove Ads", 20, Design.TEXT, false))
	ra.add_child(UIKit.label("Owned ✓" if Monetization.has_remove_ads() else "One-time purchase. No more interstitial ads.",
			UIKit.SIZE_SMALL, Design.SUCCESS if Monetization.has_remove_ads() else UIKit.DIM, false))
	ra.add_child(UIKit.button("Details", show_page.bind("remove_ads"), 48))
	# Coins (consumable)
	var coins := UIKit.card(_page)
	coins.add_child(UIKit.label("Merge Coins", 20, Design.TEXT, false))
	coins.add_child(UIKit.label("Consumable: can be bought again. Coins are also earned by playing.", UIKit.SIZE_SMALL, UIKit.DIM, false))
	for id in ["merge_coins_500", "merge_coins_1200", "merge_coins_3000", "merge_coins_7000", "merge_coins_15000"]:
		_product_row(coins, id, "coin")
	# Themes + collections (one-time)
	var themes := UIKit.card(_page)
	themes.add_child(UIKit.label("Themes & Collections", 20, Design.TEXT, false))
	themes.add_child(UIKit.label("One-time purchases. Cosmetic only: no gameplay advantage.", UIKit.SIZE_SMALL, UIKit.DIM, false))
	for id in ["premium_fruit_theme", "premium_drink_theme", "premium_sweet_theme", "premium_animal_theme",
			"legendary_collection", "golden_collection", "rainbow_collection"]:
		_product_row(themes, id, "palette")
	_page.add_child(UIKit.button("Restore Purchases", _user_restore, 52))

## Store status line: test store, unavailable store, and the last purchase message.
func _store_banner() -> void:
	if Monetization.is_test_store():
		_page.add_child(UIKit.label("TEST STORE (debug build): purchases are simulated, no money is charged.", UIKit.SIZE_SMALL, Design.GOLD))
	elif not Monetization.store.available:
		_page.add_child(UIKit.label("Store unavailable right now. Everything else works as usual.", UIKit.SIZE_SMALL, UIKit.DIM))
	_shop_status = UIKit.label(_store_msg, UIKit.SIZE_BODY, Design.TEXT)
	_shop_status.visible = _store_msg != ""
	_page.add_child(_shop_status)

func _product_row(parent: Control, id: String, icon: String) -> void:
	var p := MonetizationConfig.product(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_S)
	row.add_child(UIKit.icon(icon, 30))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := UIKit.label(p.name, UIKit.SIZE_BODY, Design.TEXT, false)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(n)
	var d := UIKit.label(p.description, 12, UIKit.DIM, false)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(d)
	row.add_child(col)
	row.add_child(_buy_button(id))
	parent.add_child(row)

## Price button: the store's own price text, ownership, busy and unavailable states.
func _buy_button(id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(100, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 16)
	var st := Monetization.store
	if st.owns(id) or (id.begins_with("premium_") and Monetization.theme_unlocked(MonetizationConfig.product(id).grant.theme)):
		b.text = "✓ Owned"
		b.disabled = true
	elif st.busy.has(id):
		b.text = "…"
		b.disabled = true
	elif st.price_text(id) == "":
		b.text = "N/A"
		b.tooltip_text = "Not available in the store yet"
		b.disabled = true
	else:
		b.text = st.price_text(id)
		b.theme_type_variation = "PrimaryButton"
		b.pressed.connect(func():
			_store_msg = "Contacting store…"
			st.buy(id)
			_refresh_store_pages())
	return b

func _on_purchase_result(_id: String, state: String, message: String) -> void:
	_store_msg = message
	if state == "purchased":
		Audio.play("reward")
	_refresh_store_pages()

## Only a restore the player asked for shows a message (the startup sync is silent).
var _restore_requested := false

func _user_restore() -> void:
	_restore_requested = true
	_store_msg = "Restoring…"
	Monetization.store.restore()
	_refresh_store_pages()

func _on_restore_result(ok: bool, count: int) -> void:
	if not _restore_requested:
		_refresh_store_pages()
		return
	_restore_requested = false
	_store_msg = (L.t("Restored %d purchase(s).") % count if count > 0 else "Nothing to restore.") if ok \
			else "Restore failed. Check your connection and try again."
	_refresh_store_pages()

## Rebuild the open store-related page, keeping the scroll position.
func _refresh_store_pages() -> void:
	if current_page in ["shop", "remove_ads", "themes", "missions", "settings"] and not is_instance_valid(_popup):
		_rebuild_page()

# --- Remove Ads -----------------------------------------------------------------------------

func _build_remove_ads() -> void:
	UIKit.header(_page, "Remove Ads", show_page.bind("shop"))
	_store_banner()
	var box := UIKit.card(_page)
	var owned := Monetization.has_remove_ads()
	box.add_child(UIKit.title("Owned ✓" if owned else "Play without interruptions"))
	for line in ["No interstitial ads between levels", "No banner ads, now or in future updates",
			"Optional reward ads stay available (only if you choose them)", "One-time payment, restorable on new devices"]:
		box.add_child(UIKit.label("•  " + line, UIKit.SIZE_BODY, Design.TEXT, false))
	if owned:
		box.add_child(UIKit.label("Thank you for supporting Fling Merge!", UIKit.SIZE_BODY, Design.SUCCESS))
	else:
		var b := _buy_button("remove_ads")
		b.custom_minimum_size = Vector2(0, 60)
		box.add_child(b)
	_page.add_child(UIKit.button("Restore Purchases", _user_restore, 52))

# --- Free rewards (rewarded ads are optional and clearly labelled) -----------------------------

func _free_rewards_card() -> void:
	var box := UIKit.card(_page)
	box.add_child(UIKit.label("Free rewards", 20, Design.TEXT, false))
	var base := int(MonetizationConfig.get_value("daily_bonus_coins"))
	if Monetization.daily_bonus_claimed():
		box.add_child(UIKit.label("Daily bonus claimed ✓ Come back tomorrow!", UIKit.SIZE_SMALL, Design.SUCCESS, false))
	else:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", Design.S_S)
		row.add_child(UIKit.button(L.t("Claim %d coins") % base, func():
			Monetization.claim_daily_bonus(false)
			Audio.play("coin")
			show_page(current_page), 52, "GoldButton"))
		if Monetization.ads.rewarded_available():
			var mult := int(MonetizationConfig.get_value("daily_bonus_ad_multiplier"))
			row.add_child(UIKit.button(L.t("AD ▶ Watch to claim %d") % (base * mult), func():
				Monetization.claim_daily_bonus(true, func(_e): _refresh_store_pages()), 52))
		box.add_child(row)
	var left := Monetization.powerup_ads_left()
	if left > 0 and Monetization.ads.rewarded_available():
		box.add_child(UIKit.button(L.t("AD ▶ +1 power-up (%d left today)") % left, func():
			Monetization.watch_for_powerup(func(_e): _refresh_store_pages()), 50))
	elif left > 0:
		box.add_child(UIKit.label("Reward ads aren't available right now.", UIKit.SIZE_SMALL, UIKit.DIM, false))

# --- Theme unlock ------------------------------------------------------------------------------

func _theme_unlock_row(box: Control, id: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_S)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var price := MonetizationConfig.THEME_COIN_PRICE
	var coin_b := UIKit.button(L.t("Unlock ● %d") % price, func():
		if Monetization.unlock_theme_with_coins(id):
			Audio.play("reward")
		_rebuild_page(), 52, "GoldButton")
	coin_b.disabled = Progress.coins < price
	row.add_child(coin_b)
	var buy := _buy_button("premium_%s_theme" % id)
	row.add_child(buy)
	box.add_child(row)

# --- Privacy & purchases (Settings) -------------------------------------------------------------

func _privacy_card() -> void:
	var box := UIKit.card(_page)
	box.add_child(UIKit.label("Privacy & ads", 20, Design.TEXT, false))
	var c := Monetization.consent
	if c.child_directed():
		box.add_child(UIKit.label("Ads are child-safe and never personalized. We don't ask to track you.", UIKit.SIZE_SMALL, UIKit.DIM, false))
	else:
		_toggle(box, "Personalized ads", c.personalized_choice, func(v): c.set_personalized(v))
	var status := {"obtained": "Consent given", "declined": "Limited ads only", "not_required": "Not required here",
			"unknown": "Ads off until consent can be requested"}
	UIKit.stat_row(box, "Ad consent", status.get(c.state, c.state))
	box.add_child(UIKit.button("Review privacy choices", func():
		Monetization.review_privacy(_refresh_store_pages), 48))
	UIKit.stat_row(box, "Remove Ads", "Owned ✓" if Monetization.has_remove_ads() else "Not owned")
	box.add_child(UIKit.button("Restore Purchases", _user_restore, 48))

# --- Start a run ---------------------------------------------------------------------

func _start(mode: String, challenge: String) -> void:
	GameState.start(mode, challenge, _difficulty)
	get_tree().change_scene_to_file(GAME_SCENE)
