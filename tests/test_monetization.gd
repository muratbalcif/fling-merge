## Monetization tests (mock providers only: no real ads or store purchases are involved).
extends "res://tests/test_case.gd"

var mon: Node

func _m() -> Node:
	return tree.root.get_node("Monetization")

func _ads() -> MockAdProvider:
	return _m().ads.provider

func _shop() -> MockPurchaseProvider:
	return _m().store.provider

func _settle() -> void:
	await wait_frames(3)

func _fresh(ad: MockAdProvider) -> void:
	_m().use_providers(ad, MockPurchaseProvider.new())
	_m().start()
	await _settle()

func test_ad_init_failure_keeps_game_playable() -> void:
	var ad := MockAdProvider.new()
	ad.init_ok = false
	await _fresh(ad)
	check(not _m().ads.rewarded_available(), "rewarded offered after init failure")
	check(not _m().ads.show_rewarded("continue"), "ad shown after init failure")
	await new_game()
	fling(main.slingshot)
	check(main.slingshot.orb == null, "gameplay blocked by ad failure")

func test_rewarded_unavailable_on_no_fill() -> void:
	var ad := MockAdProvider.new()
	ad.fill = false
	await _fresh(ad)
	check(not _m().ads.rewarded_available(), "offer shown without a loaded ad")
	main.end_game("GAME OVER")
	await _settle()
	check(not main.can_offer_continue(), "continue offered without an ad")

func test_rewarded_completion_grants_once() -> void:
	await _settle()
	var before: int = pr.coins
	var calls := [0]
	check(_m().offer_rewarded("test", func(): calls[0] += 1), "rewarded did not start")
	await _settle()
	check(calls[0] == 1, "reward callback count %d" % calls[0])
	check(_ads().shows == 1, "ad not shown once")
	check(pr.coins == before, "offer_rewarded granted coins by itself")

func test_duplicate_reward_callback_grants_once() -> void:
	_ads().duplicate_reward = true
	await _settle()
	var before: int = pr.coins
	_m().claim_daily_bonus(true)
	await _settle()
	var mult := int(MonetizationConfig.get_value("daily_bonus_ad_multiplier"))
	check(pr.coins - before == int(MonetizationConfig.get_value("daily_bonus_coins")) * mult, "duplicate callback double-granted (%d)" % (pr.coins - before))
	check(not _m().claim_daily_bonus(false), "daily bonus claimed twice")

func test_rewarded_cancel_grants_nothing() -> void:
	_ads().complete = false
	await _settle()
	var before: int = pr.coins
	var res := [null]
	_m().claim_daily_bonus(true, func(e): res[0] = e)
	await _settle()
	check(res[0] == false and pr.coins == before, "reward granted for a cancelled ad")
	check(not _m().daily_bonus_claimed(), "cancelled ad used up the daily bonus")

func test_continue_after_game_over_once() -> void:
	await _settle()
	main.end_game("GAME OVER")
	await _settle()
	check(main.can_offer_continue() and main.ui._ad_button != null, "continue not offered")
	main._on_continue_requested()
	await wait_frames(6)
	check(not gs.is_over and not tree.paused and not main.ui.is_game_over_visible(), "game not resumed")
	main.end_game("GAME OVER")
	await wait_frames(6)  # the next ad reloads
	check(not main.can_offer_continue(), "second continue offered")

func test_double_level_coins_once() -> void:
	await new_game("campaign", Levels.id_for(1))
	await _settle()
	main.mode.merges = 0
	var a = main._spawn(1, Vector2(270, 700))
	var b = main._spawn(1, Vector2(270, 700))
	main._merge(a, b)
	check(gs.is_over and gs.end_info.coins > 0, "level not completed with coins")
	var after_win: int = pr.coins
	main._on_double_requested()
	await _settle()
	check(pr.coins - after_win == gs.end_info.coins, "coins not doubled")
	await wait_frames(6)
	main._on_double_requested()
	await _settle()
	check(pr.coins - after_win == gs.end_info.coins, "double granted twice")

func test_powerup_refill_by_ad() -> void:
	await _settle()
	gs.powerups["slow"] = 0
	var pu: PowerUps = main.powerups
	pu.used = {"slow": PowerUps.DATA.slow.per_game, "bomb": PowerUps.DATA.bomb.per_game}  # free uses spent
	check(pu.can_watch_for("slow") and not pu.can_use("slow"), "ad refill not offered when out of stock")
	check(pu.use("slow"), "ad refill did not start")
	await _settle()
	check(not tree.paused and pu.used.get("slow", 0) == PowerUps.DATA.slow.per_game + 1 and gs.powerups["slow"] == 0, "refilled power-up not used once")
	_ads().complete = false
	gs.powerups["bomb"] = 0
	pu.use("bomb")
	await _settle()
	check(gs.powerups["bomb"] == 0 and not pu.targeting and not tree.paused, "cancelled ad gave a power-up")
	Engine.time_scale = 1.0

func test_interstitial_frequency_cap() -> void:
	MonetizationConfig.set_value("launch_grace_seconds", 0)
	MonetizationConfig.set_value("minimum_interstitial_interval", 0)
	await _settle()
	var ads: AdManager = _m().ads
	for i in 3:
		ads.note_level_completed()
	check(not ads.interstitial_allowed(), "interstitial before 4 games")
	ads.note_level_completed()
	check(ads.interstitial_allowed(), "interstitial not allowed after 4 games")
	check(not ads.interstitial_allowed(false), "interstitial allowed while a modal/gameplay is active")
	check(ads.maybe_show_interstitial("t"), "interstitial did not show")
	await _settle()
	check(ads.levels_since_interstitial == 0 and not ads.interstitial_allowed(), "cap not reset after showing")
	MonetizationConfig.set_value("minimum_interstitial_interval", 180)
	for i in 4:
		ads.note_level_completed()
	await _settle()
	check(not ads.interstitial_allowed(), "minimum interval ignored")
	MonetizationConfig.reload()

func test_interstitial_respects_launch_grace() -> void:
	await _settle()
	for i in 5:
		_m().ads.note_level_completed()
	check(not _m().ads.interstitial_allowed(), "interstitial right after launch")

func test_remove_ads_purchase_and_effects() -> void:
	MonetizationConfig.set_value("launch_grace_seconds", 0)
	MonetizationConfig.set_value("purchase_grace_seconds", 0)
	await _settle()
	_m().store.buy("remove_ads")
	await _settle()
	check(_m().has_remove_ads(), "remove ads not granted")
	for i in 5:
		_m().ads.note_level_completed()
	check(not _m().ads.interstitial_allowed(), "interstitial allowed with Remove Ads")
	check(_m().ads.rewarded_available(), "rewarded ads gone after Remove Ads")
	var results := []
	_m().store.purchase_result.connect(func(_i, s, _msg): results.append(s))
	_m().store.buy("remove_ads")
	await _settle()
	check(results == ["already_owned"], "repeat purchase not prevented: %s" % [results])
	MonetizationConfig.reload()

func test_purchase_cancel_and_failure_grant_nothing() -> void:
	await _settle()
	_shop().next_result = "cancelled"
	_m().store.buy("remove_ads")
	await _settle()
	_shop().next_result = "failed"
	_m().store.buy("remove_ads")
	await _settle()
	_shop().next_result = "pending"
	_m().store.buy("remove_ads")
	await _settle()
	check(not _m().has_remove_ads(), "granted without a completed purchase")

func test_redelivered_transaction_is_finished_again() -> void:
	await _settle()
	var txns := []
	_shop().transaction_updated.connect(func(t): txns.append(t))
	_m().store.buy("remove_ads")
	await _settle()
	var results := []
	_m().store.purchase_result.connect(func(_i, s, _msg): results.append(s))
	_shop().redeliver(txns[0])
	await _settle()
	check(_m().has_remove_ads() and results.is_empty(), "redelivered transaction processed twice")
	check(_shop().finished.count(txns[0].id) == 2, "transaction not finished")

func test_unverified_purchase_not_granted() -> void:
	await _settle()
	_shop().redeliver({"id": "x1", "product_id": "remove_ads", "state": "purchased", "verified": false})
	await _settle()
	check(not _m().has_remove_ads(), "unverified purchase granted")

func test_themes_and_collections_are_free() -> void:
	await _settle()
	pr.coins = 0
	check(MonetizationConfig.PRODUCTS.keys() == ["remove_ads"], "something besides Remove Ads is sold")
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	menu.show_page("themes")
	await wait_frames(2)
	var selects := func(): return menu._page.find_children("*", "Button", true, false).filter(func(b): return b.text == "Select")
	check(selects.call().size() == Themes.ORDER.size() - 1 + Cosmetics.COLLECTIONS.size(), "something is not selectable")
	selects.call()[0].pressed.emit()
	await wait_frames(2)
	check(gs.theme_id == Themes.ORDER[1], "theme not selected for free")
	for n in Cosmetics.COLLECTIONS.size():  # the collections are the last cards
		var left: Array = selects.call()
		left[left.size() - Cosmetics.COLLECTIONS.size() + n].pressed.emit()
		await wait_frames(2)
		var look: Dictionary = Cosmetics.COLLECTIONS[n].look
		check(look.keys().all(func(k): return Cosmetics.selected(k) == look[k]), "collection look not applied")
		check(gs.theme_id == Themes.DEFAULT, "collection not shown on Classic")
		menu._page.find_children("*", "Button", true, false).filter(func(b): return b.text == "Turn off")[0].pressed.emit()
		await wait_frames(2)
		check(look.keys().all(func(k): return Cosmetics.selected(k) == Cosmetics.DEFAULTS[k]), "collection not turned off")
	check(pr.coins == 0, "coins changed")
	menu.free()

func test_restore_and_revocation() -> void:
	await _settle()
	_shop().owned = ["remove_ads", "premium_animal_theme"]  # the theme was sold in an earlier version
	_m().store.restore()
	await _settle()
	check(_m().has_remove_ads(), "restore did not grant")
	gs.theme_id = "animal"
	_shop().owned = []  # refunded
	_m().store.restore()
	await _settle()
	check(not _m().has_remove_ads() and gs.theme_id == "animal", "revocation wrong")

func test_shop_save_load_and_compat() -> void:
	await _settle()
	_m().store.buy("remove_ads")
	await _settle()
	_m().load_state()
	check(_m().has_remove_ads(), "entitlement cache not saved")
	var cfg := ConfigFile.new()
	cfg.set_value("entitlements", "cache", ["remove_ads", "made_up", 7])
	cfg.set_value("transactions", "processed", "not an array")
	cfg.save(_m().save_path)
	_m().load_state()
	check(_m().entitlements.keys() == ["remove_ads"] and _m().processed.is_empty(), "bad shop save not validated")

func test_consent_states() -> void:
	var c := ConsentManager.new()
	check(not c.can_request_ads(), "ads allowed before consent")
	c.request()
	check(c.state == ConsentManager.NOT_REQUIRED and c.can_request_ads(), "test mode consent")
	c.set_personalized(true)
	check(not c.personalized() and c.ad_options().child_directed and c.ad_options().max_rating == "G",
			"child-directed config must never personalize")
	c.from_dict({"state": "bogus"})
	check(c.state == ConsentManager.UNKNOWN, "bad consent state accepted")
	c.from_dict({"state": "declined"})
	check(c.can_request_ads() and not c.personalized(), "declined must mean limited non-personalized ads")

func test_analytics_whitelist() -> void:
	var a := Analytics.new()
	a.log_event("purchase_completed", {"product_id": "x"})
	check(a.events.is_empty(), "analytics logged while disabled")
	a.enabled = true
	a.log_event("purchase_completed", {"product_id": "x", "receipt": "secret", "idfa": "123"})
	a.log_event("not_an_event")
	check(a.events.size() == 1 and a.events[0].params.keys() == ["product_id"], "unsafe analytics data kept")

func test_release_never_uses_mocks() -> void:
	# Headless tests are debug builds; the rule lives in is_test_mode().
	MonetizationConfig.set_value("test_mode", false)
	check(not MonetizationConfig.is_test_mode(), "test_mode=false still test")
	check(not (_m()._make_purchase_provider() is MockPurchaseProvider), "mock store outside test mode")
	MonetizationConfig.reload()

func test_shop_pages_build() -> void:
	await _settle()
	main.free()
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	for p in ["free_rewards", "remove_ads", "settings", "themes", "missions"]:
		menu.show_page(p)
		await tree.process_frame
		check(menu._page.get_child_count() > 1, "page %s empty" % p)
	menu.free()
	await new_game()

func test_preview_unlocks_and_changes_nothing() -> void:
	await _settle()
	pr.coins = 5000
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	var selected: Dictionary = pr.selected.duplicate()
	for page in ["themes", "cosmetics"]:
		menu.show_page(page)
		await wait_frames(2)
		var buttons: Array = menu._page.find_children("*", "Button", true, false).filter(
				func(b): return "Preview" in [b.text, b.tooltip_text])
		check(not buttons.is_empty(), "no preview on " + page)
		for b in buttons:
			b.pressed.emit()
			await wait_frames(2)
			check(is_instance_valid(menu._popup) and menu._popup.find_children("*", "ItemPreview", true, false).size() == 1,
					"preview did not open on " + page)
			menu._close_popup()
	check(Cosmetics.preview.is_empty(), "preview look leaked")
	check(pr.coins == 5000 and pr.selected == selected, "preview changed player state")
	menu.free()
