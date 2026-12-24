## Menu hub. Home has the logo, a big PLAY (continues the campaign), shortcuts and a bottom
## nav. Each page is built fresh when opened (current data, one page's nodes at a time).
extends Control

const GAME_SCENE := "res://scenes/Main.tscn"
const PAGES := ["home", "campaign", "modes", "challenges", "missions", "achievements", "rewards",
		"cosmetics", "profile", "settings", "themes", "collection", "free_rewards", "remove_ads"]

var _safe := MarginContainer.new()
var _scroll := ScrollContainer.new()
var _page := VBoxContainer.new()
var _nav := PanelContainer.new()  # BottomToolbar: outside the scroll so it stays put
var _top := PanelContainer.new()  # TopToolbar: fixed, receives the page's "toolbar" row
# Adventure only: fixed panel and world cards, map fade, play button dock, sky behind the bars
var _sub := VBoxContainer.new()
var _fade := Control.new()
var _dock := MarginContainer.new()
var _map_bg := Control.new()
var _map_head: Texture2D
static var _map_return := {}  # {world, y, unlocked}: where the map was when a level started
## Bottom nav entries: [icon, caption, page]. Shown on home and on these pages.
const NAV := [["mission", "Missions", "missions"], ["trophy", "Awards", "achievements"],
		["album", "Collection", "collection"], ["shirt", "Style", "cosmetics"], ["gear", "Settings", "settings"]]
var _popup: Control
var current_page := ""
var _menu_bg := MenuBackground.new()
var _home_bg := HomeBackdrop.new()
var _ach_group := 0  # selected achievement category tab
const HOME_BG_PAGES := ["home", "cosmetics", "achievements", "settings", "collection", "modes"]  # pages on the home scenery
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
	add_child(_menu_bg)
	_home_bg.visible = false
	add_child(_home_bg)
	_map_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_bg.draw.connect(func():
		if _map_head:
			MapHud.paint_backdrop(_map_bg, _map_head, _campaign_world, _sub.global_position.y, _sub.get_global_rect().end.y + Design.S_S))
	_sub.item_rect_changed.connect(_map_bg.queue_redraw)
	add_child(_map_bg)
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
	_sub.add_theme_constant_override("separation", Design.S_XS)
	frame.add_child(_sub)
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
	_fade.offset_left = -Design.S_L
	_fade.offset_right = Design.S_L
	_fade.draw.connect(func():  # the violet band melting into the map
		HomeStyle.vgrad(_fade, Rect2(0, 0, _fade.size.x, 40), MapHud.BAND, Color(MapHud.BAND, 0)))
	content.add_child(_fade)
	_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	content.add_child(_dock)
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
		if event.pressed and _touch_id == -1 and _scroll.get_global_rect().has_point(event.position) \
				and not get_tree().get_nodes_in_group("no_page_drag").any(func(n): return n.get_global_rect().has_point(event.position)):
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
	if current_page == "collection":
		_collection_scroll = _scroll.scroll_vertical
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
	for c in _sub.get_children() + _dock.get_children():
		c.queue_free()
	_set_map_layout(page == "campaign")
	call("_build_" + page)
	_lift_toolbar()
	_build_nav()
	if animate:
		UX.page_in(_page)
		if page != "home":  # home has its own entrance
			UX.stagger_in(_page)

## The adventure map runs to the screen edges, under the play button and the home indicator;
## every other page scrolls between the margins.
func _set_map_layout(on: bool) -> void:
	for c: Control in [_sub, _fade, _dock, _map_bg]:
		c.visible = on
	(_scroll.get_parent() as Control).clip_contents = not on
	_scroll.offset_left = -_safe.get_theme_constant("margin_left") if on else 0
	_scroll.offset_right = _safe.get_theme_constant("margin_right") if on else 0
	_scroll.offset_bottom = _safe.get_theme_constant("margin_bottom") if on else 0
	if not on:
		_map_head = null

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
	_top.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if current_page in ["home", "campaign"] else toolbar_box())
	_home_bg.visible = current_page in HOME_BG_PAGES
	_menu_bg.visible = not _home_bg.visible and not _map_bg.visible
	_home_bg.veil = 0.0 if current_page == "home" else 0.72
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
	_page.add_theme_constant_override("separation", Design.S_S)  # home must fit one screen
	var top := HomeStyle.status_bar(show_page.bind("profile"), show_page.bind("remove_ads"), show_page.bind("free_rewards"))
	top.set_meta("toolbar", true)
	_page.add_child(top)
	var logo := Logo.new()
	logo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	logo.size_flags_stretch_ratio = 4.0
	_page.add_child(logo)
	# PLAY is the free Classic game (no finish target); stars live in Adventure.
	var play := HomeStyle.play_button(_start.bind("classic", ""))
	_page.add_child(play)
	play.ready.connect(func(): UX.pulse(play, 0.025, 1.8))
	_page.add_child(HomeStyle.best_pill())
	_page.add_child(HomeStyle.difficulty_pill(show_page.bind("modes")))
	_page.add_child(_flex(0.15))
	var open_modes := GameModeRegistry.MODES.filter(func(m): return GameModeRegistry.is_unlocked(m.id)).size()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_S + 2)
	var cards := [
		HomeStyle.feature_card("campaign", "Adventure", "%d / %d" % [Progress.levels_completed(), Levels.COUNT], show_page.bind("campaign")),
		HomeStyle.feature_card("modes", "Game Modes", L.t("%d open") % open_modes, show_page.bind("modes")),
		HomeStyle.feature_card("themes", "Themes", Themes.info(GameState.theme_id).name, show_page.bind("themes")),
	]
	for i in cards.size():
		row.add_child(cards[i])
		UX.pop_in(cards[i], 0.08 + i * 0.07, 0.85)
	_page.add_child(row)
	_page.add_child(_flex(0.5))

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
	_nav.visible = current_page in ["home", "modes"] or NAV.any(func(it): return it[2] == current_page)
	if not _nav.visible:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_XS)
	for it in NAV:
		var badge := Progress.open_missions() if it[2] == "missions" else 0
		var dot: bool = it[2] == "collection" and Progress.new_discoveries() > 0
		var page: String = it[2]
		# on home, Missions is highlighted while missions are waiting (call to action)
		var hot: bool = current_page == page or (current_page == "home" and page == "missions" and badge > 0)
		row.add_child(HomeWidgets.nav_item(it[0], it[1], hot, badge, dot,
				func(): show_page("home" if current_page == page else page)))
	_nav.add_child(row)

# --- Game modes ---------------------------------------------------------------------

func _build_modes() -> void:
	UIKit.header(_page, "Game Modes", _home, "gamepad")
	_page.add_child(ModesPage.difficulty_picker(_show_difficulty_info))
	for m in GameModeRegistry.MODES:
		_page.add_child(ModesPage.mode_card(m, _start_mode))
	_page.add_child(UIKit.button(L.t("Theme: %s  ›") % L.t(Themes.info(GameState.theme_id).name),
			show_page.bind("themes"), 56))
	_page.add_child(UIKit.button(L.t("Challenges   %d/%d ✓") % [GameState.challenges_completed.size(),
			Challenges.LIST.size()], show_page.bind("challenges"), 60, "GoldButton"))

func _show_difficulty_info() -> void:
	var box := _open_modal()
	box.add_child(UIKit.title("Difficulty"))
	for id in Difficulty.PROFILES:
		var d: Dictionary = Difficulty.PROFILES[id]
		box.add_child(UIKit.label(L.t("%s: points ×%s") % [L.t(d.name), str(d.score_mult)], 17))
	box.add_child(UIKit.label("It also changes which objects come and how often special ones appear, and the goals of Challenges.", 15, UIKit.DIM))
	box.add_child(UIKit.label("Adventure, Merge Board and Target Hunt have their own difficulty.", 15, UIKit.GOLD))
	box.add_child(UIKit.button("Close", _close_popup, 56, "PrimaryButton"))

func _start_mode(id: String, level: int) -> void:
	GameModes.start(get_tree(), id, level, GameState.chosen_difficulty)

# --- Campaign map -----------------------------------------------------------------

func _build_campaign() -> void:
	_page.add_child(MapHud.title_bar(_home, _show_map_info))
	var back := _map_return
	_map_return = {}
	var returned: bool = _campaign_world < 0 and not back.is_empty()
	if _campaign_world < 0:
		_campaign_world = clampi((Progress.unlocked - 1) / Levels.PER_WORLD, 0, Levels.WORLDS.size() - 1)
		if returned and back.unlocked == Progress.unlocked:
			_campaign_world = back.world  # nothing new opened: back to the level just played
	var w := _campaign_world
	_map_head = load("res://assets/ui/map/head_%d.png" % w)
	_map_bg.queue_redraw()
	_sub.add_child(MapHud.progress_panel(w, _show_map_info))
	_sub.add_child(MapHud.world_row(w, _pick_world))
	var mw := MapWorld.new()
	mw.setup(w)
	mw.level_pressed.connect(_show_level_popup)
	_page.add_child(mw)
	var next := Progress.unlocked  # the open level without stars; none once everything is beaten
	if not Progress.is_unlocked(w * Levels.PER_WORLD + 1):
		_dock.add_child(MapHud.locked_note(w * Levels.PER_WORLD))
	elif Progress.level_stars(Levels.id_for(next)) == 0:
		_dock.add_child(MapHud.play_button(next, _start_level.bind(Levels.id_for(next))))
	await get_tree().process_frame  # the map has its size only after layout
	await get_tree().process_frame
	if not is_instance_valid(mw) or mw.is_queued_for_deletion():
		return
	var target := int(mw.size.y)  # start of the world, at the bottom (the scroll clamps it)
	if mw.current_button:
		target = int(mw.current_button.position.y + MapWorld.NODE / 2 - _scroll.size.y * 0.5)
	if not (returned and back.world == w):
		_scroll.scroll_vertical = target
		return
	_scroll.scroll_vertical = back.y
	if back.unlocked != Progress.unlocked and not UX.reduced_motion():  # travel to the new level
		mw.create_tween().tween_property(_scroll, "scroll_vertical", target, 0.8) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	elif back.unlocked != Progress.unlocked:
		_scroll.scroll_vertical = target

func _pick_world(w: int) -> void:
	if w != _campaign_world:
		_campaign_world = w
		show_page("campaign")

func _show_map_info() -> void:
	var box := _open_modal()
	box.add_child(UIKit.title("How Adventure works"))
	box.add_child(UIKit.label("Win a level to open the next one.", 17))
	box.add_child(UIKit.label("The fewer launches you use, the more stars you earn, up to 3 per level.", 17))
	box.add_child(UIKit.label(L.t("Every %d stars pays %d coins automatically.") % [Progress.STAR_MILESTONE, Progress.STAR_MILESTONE_COINS], 17, UIKit.GOLD))
	box.add_child(UIKit.button("Close", _close_popup, 56, "PrimaryButton"))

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
	_map_return = {"world": _campaign_world, "y": _scroll.scroll_vertical, "unlocked": Progress.unlocked}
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
	UIKit.header(_page, "Achievements", _home, "trophy")
	Progress.check_achievements()  # new awards already earned by existing saves unlock here
	StylePages.build_achievements(_page, self, clampi(_ach_group, 0, ProgressData.ACHIEVEMENT_GROUPS.size() - 1))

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
	UIKit.header(_page, "Style", _home, "palette")
	StylePages.build_style(_page, self)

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
	UIKit.header(_page, "Settings", _home, "gear")
	var av := SettingsPage.section(_page, "sound", "Sound & visuals")
	SettingsPage.switch_row(av, "sound", "Sound", not GameState.muted, func(v): Audio.set_muted(not v))
	SettingsPage.switch_row(av, "vibration", "Vibration", GameState.haptics, func(v):
		GameState.haptics = v
		GameState.save_stats())
	SettingsPage.switch_row(av, "motion", "Reduced motion", GameState.reduced_motion, func(v):
		GameState.reduced_motion = v
		GameState.save_stats())
	SettingsPage.slider_row(av, "sound", "Volume", GameState.volume, func(v):  # heard while dragging, saved once
		GameState.volume = v
		Audio.apply_settings(), Audio.set_volume)
	SettingsPage.language_selector(SettingsPage.section(_page, "globe", "Language", false), GameState.language, func(code):
		GameState.language = code
		GameState.save_stats()
		L.apply(code)
		_rebuild_page())
	_notifications_card()
	_privacy_card()
	SettingsPage.action(_page, "replay", "Show intro again", func():
		GameState.intro_done = false
		GameState.save_stats()
		get_tree().change_scene_to_file("res://scenes/Intro.tscn"), true)
	SettingsPage.action(_page, "tutorial", "Replay tutorial", func():
		GameState.onboarding_done = false
		GameState.save_stats()
		_start_level(Levels.id_for(1)), true)
	const BOT := "res://bot/phone_bot.gd"  # debug builds only; release exports leave res://bot out
	if OS.is_debug_build() and ResourceLoader.exists(BOT) and load(BOT).available():
		_page.add_child(UIKit.button("Bot: play and record", load(BOT).switch.bind(true), 56))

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

var _permission_shown := false  # permission state the open Settings page was built with

## The switches and the time update themselves; only a permission change needs new content.
func _on_notifications_changed() -> void:
	if current_page == "settings" and NotificationManager.has_permission() != _permission_shown:
		_rebuild_page()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_on_notifications_changed()  # back from the system settings

func _notifications_card() -> void:
	var nm = NotificationManager
	_permission_shown = nm.has_permission()
	var box := SettingsPage.section(_page, "bell_gold", "Notifications")
	if not nm.provider.is_available():
		box.add_child(UIKit.label("Notifications aren't supported on this device.", UIKit.SIZE_SMALL, UIKit.DIM))
		return
	if not _permission_shown:
		box.add_child(UIKit.label("Notifications are turned off for this game in your phone's settings." if nm.permission_denied
				else "Reminders need your permission. We only ask when you tap the button.", UIKit.SIZE_SMALL, Design.GOLD, false))
		SettingsPage.action(box, "bell", "Open phone settings" if nm.permission_denied else "Allow", nm.request_permission)
	var kinds := VBoxContainer.new()  # hidden while reminders are off
	SettingsPage.switch_row(box, "bell", "Enable Notifications", nm.notifications_enabled, func(v):
		nm.set_enabled(v)
		kinds.visible = v)
	kinds.add_theme_constant_override("separation", 0)
	kinds.visible = nm.notifications_enabled
	box.add_child(kinds)
	for k in [["calendar", "Daily Mission Reminders", nm.daily_mission_enabled, "daily_mission"],
			["history", "Comeback Reminders", nm.comeback_enabled, "comeback"],
			["layers", "Collection Reminders", nm.collection_enabled, "collection"]]:
		SettingsPage.switch_row(kinds, k[0], k[1], k[2], func(v): nm.set_kind_enabled(k[3], v))
	# half-hour steps between 09:00 and 20:30 (quiet hours are never offered)
	var at := func(d: int) -> int: return nm.preferred_hour * 60 + nm.preferred_minute + d * 30
	SettingsPage.time_row(kinds, "clock", "Reminder Time",
			func() -> String: return "%02d:%02d" % [nm.preferred_hour, nm.preferred_minute],
			func(d: int) -> bool: return at.call(d) >= nm.MIN_HOUR * 60 and at.call(d) <= nm.MAX_HOUR * 60 + 30,
			func(d: int): nm.set_time(at.call(d) / 60, at.call(d) % 60))

# --- Themes ------------------------------------------------------------------------------

## Every theme is free; selection only changes visuals and sounds (scores and levels are shared).
func _build_themes() -> void:
	UIKit.header(_page, "Themes", _home)
	_page.add_child(UIKit.label("Pick the objects you merge. Every theme and collection is free: switch any time.", UIKit.SIZE_SMALL, UIKit.DIM))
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
		var chosen: bool = GameState.theme_id == id
		var b := UIKit.button("✓ Selected" if chosen else "Select", func():
			GameState.theme_id = id
			GameState.save_stats()
			Audio.play("reward")
			_rebuild_page(), 52, "LightButton" if chosen else "PrimaryButton")
		b.disabled = chosen
		box.add_child(b)
		if not chosen:
			box.add_child(UIKit.button("Preview", _open_preview.bind(t.name, id), 48))
	_page.add_child(UIKit.title("Collections"))
	for c in Cosmetics.COLLECTIONS:
		_collection_card(c)

## A collection dresses up the Classic theme (orb skins and backgrounds only show there).
func _collection_card(c: Dictionary) -> void:
	var look: Dictionary = c.look
	var active: bool = GameState.theme_id == Themes.DEFAULT and look.keys().all(func(k): return Cosmetics.selected(k) == look[k])
	var box := UIKit.toy_card(_page, Design.GOLD if active else theme_color(Themes.DEFAULT))
	box.add_child(UIKit.label(c.name, 22, Color.WHITE, false))
	box.add_child(UIKit.label(c.description, UIKit.SIZE_SMALL, Design.TEXT, false))
	box.add_child(UIKit.button("Turn off" if active else "Select", func():
		for k in look:
			Progress.select_cosmetic(Cosmetics.DEFAULTS[k] if active else look[k])
		GameState.theme_id = Themes.DEFAULT
		GameState.save_stats()
		Audio.play("reward")
		_rebuild_page(), 52, "LightButton" if active else "PrimaryButton"))
	if not active:
		box.add_child(UIKit.button("Preview", _open_preview.bind(c.name, Themes.DEFAULT, look), 48))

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

var _collection_scroll := 0  # the album reopens where the player left it

func _build_collection() -> void:
	Progress.mark_collection_seen()
	UIKit.header(_page, "Collection", _home, "album")
	var ids := CollectionPage.order()
	var found := 0
	for id in ids:
		found += Progress.theme_progress(id).found
	CollectionPage.progress_card(_page, found, ids.size() * OrbData.MAX_LEVEL)
	for id in ids:
		CollectionPage.category_card(_page, id, Progress.theme_progress(id), Progress.is_discovered)
	_restore_collection_scroll.call_deferred()

func _restore_collection_scroll() -> void:
	var y := _collection_scroll
	await get_tree().process_frame  # the page has its height only after layout
	if current_page == "collection":
		_scroll.scroll_vertical = y

# --- Shop ------------------------------------------------------------------------------------

var _shop_status: Label
var _store_msg := ""

func _build_free_rewards() -> void:
	UIKit.header(_page, "Free rewards", _home)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(UIKit.coin_pill(show_page.bind("rewards")))
	_page.add_child(top)
	_free_rewards_card()

## Store status line: test store, unavailable store, and the last purchase message.
func _store_banner() -> void:
	if Monetization.is_test_store():
		_page.add_child(UIKit.label("TEST STORE (debug build): purchases are simulated, no money is charged.", UIKit.SIZE_SMALL, Design.GOLD))
	elif not Monetization.store.available:
		_page.add_child(UIKit.label("Store unavailable right now. Everything else works as usual.", UIKit.SIZE_SMALL, UIKit.DIM))
	_shop_status = UIKit.label(_store_msg, UIKit.SIZE_BODY, Design.TEXT)
	_shop_status.visible = _store_msg != ""
	_page.add_child(_shop_status)

## Price button: the store's own price text, ownership, busy and unavailable states.
func _buy_button(id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(100, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 16)
	var st := Monetization.store
	if st.owns(id):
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
	if current_page in ["free_rewards", "remove_ads", "missions", "settings"] and not is_instance_valid(_popup):
		_rebuild_page()

# --- Remove Ads -----------------------------------------------------------------------------

func _build_remove_ads() -> void:
	UIKit.header(_page, "Remove Ads", _home)
	_store_banner()
	var box := UIKit.card(_page)
	var owned := Monetization.has_remove_ads()
	box.add_child(UIKit.title("Owned ✓" if owned else "Play without interruptions"))
	for line in ["No interstitial ads between levels", "No banner ads, now or in future updates",
			"Optional reward ads stay available (only if you choose them)", "One-time payment, restorable on new devices"]:
		box.add_child(UIKit.label("•  " + L.t(line), UIKit.SIZE_BODY, Design.TEXT, false))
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
			row.add_child(UIKit.button(L.t("AD › Watch to claim %d") % (base * mult), func():
				Monetization.claim_daily_bonus(true, func(_e): _refresh_store_pages()), 52))
		box.add_child(row)
	var left := Monetization.powerup_ads_left()
	if left > 0 and Monetization.ads.rewarded_available():
		box.add_child(UIKit.button(L.t("AD › +1 power-up (%d left today)") % left, func():
			Monetization.watch_for_powerup(func(_e): _refresh_store_pages()), 50))
	elif left > 0:
		box.add_child(UIKit.label("Reward ads aren't available right now.", UIKit.SIZE_SMALL, UIKit.DIM, false))

# --- Preview ------------------------------------------------------------------------------------

## Shows a theme or a cosmetic look in a small live scene. Nothing is selected or unlocked.
func _open_preview(title: String, theme: String, look := {}) -> void:
	var box := _open_modal(330)
	box.add_child(UIKit.title(title))
	box.add_child(ItemPreview.new(theme, look))
	if look.has("orb") or look.has("bg"):  # the other themes bring their own objects and background
		box.add_child(UIKit.label("Orb skins and backgrounds show in the Classic theme.", UIKit.SIZE_SMALL, UIKit.DIM))
	box.add_child(UIKit.button("Close", _close_popup, 48, "FlatButton"))

# --- Privacy & purchases (Settings) -------------------------------------------------------------

func _privacy_card() -> void:
	var box := SettingsPage.section(_page, "privacy", "Privacy & ads")
	box.add_theme_constant_override("separation", Design.S_S)
	var c := Monetization.consent
	if c.child_directed():
		box.add_child(UIKit.label("Ads are child-safe and never personalized. We don't ask to track you.", UIKit.SIZE_SMALL, UIKit.DIM, false))
	else:
		SettingsPage.switch_row(box, "consent", "Personalized ads", c.personalized_choice, func(v): c.set_personalized(v))
	var status := {"obtained": "Consent given", "declined": "Limited ads only", "not_required": "Not required here",
			"unknown": "Ads off until consent can be requested"}
	SettingsPage.value_row(box, "consent", "Ad consent", status.get(c.state, c.state))
	if Monetization.has_remove_ads():
		SettingsPage.value_row(box, "no_ads", "Remove Ads", "Owned ✓")
	SettingsPage.action(box, "shield", "Review privacy choices", func():
		Monetization.review_privacy(_refresh_store_pages))
	if not Monetization.has_remove_ads():
		SettingsPage.action(box, "no_ads", "Remove Ads", show_page.bind("remove_ads"))
	SettingsPage.action(box, "cart", "Restore Purchases", _user_restore).disabled = _restore_requested
	if _store_msg != "":  # result of the restore (or last purchase)
		box.add_child(UIKit.label(_store_msg, UIKit.SIZE_SMALL, Design.GOLD))

# --- Start a run ---------------------------------------------------------------------

func _start(mode: String, challenge: String) -> void:
	GameState.start(mode, challenge, GameState.chosen_difficulty)
	get_tree().change_scene_to_file(GAME_SCENE)
