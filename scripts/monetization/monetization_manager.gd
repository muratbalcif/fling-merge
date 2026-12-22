## Autoload "Monetization": wires ads, purchases, consent, rewards and analytics; owns the
## shop save (user://shop.cfg). The game is fully playable if every part is unavailable.
extends Node

signal entitlements_changed

const VERSION := 1
const PROCESSED_LIMIT := 1000

var save_path := "user://shop.cfg"
var consent := ConsentManager.new()
var analytics := Analytics.new()
var ads := AdManager.new()
var store := PurchaseManager.new()
## Local caches. Store restore is authoritative for entitlements; this cache only keeps
## the game usable offline between restores.
var entitlements := {}    # product_id -> true
var processed := {}       # store transaction id -> true (duplicate protection)
var earned_themes := {}   # theme -> true, unlocked with Merge Coins (or owned before themes were locked)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	MonetizationConfig.reload()
	add_child(ads)
	add_child(store)
	load_state()
	if not entitlements.is_empty():
		Progress.load_progress()  # re-validate cosmetic selections now that bundles are known
	use_providers(_make_ad_provider(), _make_purchase_provider())
	consent.changed.connect(save_state)
	get_tree().create_timer(1.0).timeout.connect(start)  # never block startup

## Tests inject configured mocks here.
func use_providers(ad: AdProvider, purchase: PurchaseProvider) -> void:
	analytics.enabled = MonetizationConfig.get_value("analytics_enabled") == true
	ads.setup(ad, consent, analytics, self)
	store.setup(purchase, analytics, self)

func start() -> void:
	store.start()
	if ads.provider is AdMobProvider:
		# Google UMP every launch (it decides whether a form is needed); ads start after it.
		ads.provider.gather_consent(consent.child_directed(), func(state: String):
			consent.state = state
			consent.changed.emit()
			ads.start())
		return
	if consent.state == ConsentManager.UNKNOWN:
		consent.request()
	ads.start()

## Settings → "Review privacy choices": the UMP privacy options form when the SDK requires it.
func review_privacy(done: Callable) -> void:
	if ads.provider is AdMobProvider and ads.provider.privacy_options_required():
		ads.provider.show_privacy_options(func(): start(); done.call())
	else:
		if not ads.provider is AdMobProvider:
			consent.request()
		done.call()

## Native SDKs on device (debug builds use Google's test ad units). Mocks only in debug builds
## without a native SDK (desktop, tests); release builds get the real bridge or nothing.
func _make_ad_provider() -> AdProvider:
	if AdMobProvider.is_available():
		return AdMobProvider.new()
	if MonetizationConfig.is_test_mode():
		return MockAdProvider.new()
	return AdProvider.new()

func _make_purchase_provider() -> PurchaseProvider:
	if AppStoreProvider.is_available():
		return AppStoreProvider.new()
	if MonetizationConfig.is_test_mode():
		return MockPurchaseProvider.new()
	return PurchaseProvider.new()

func is_test_store() -> bool:
	return store.provider is MockPurchaseProvider

# --- Entitlements ------------------------------------------------------------------------

func has_remove_ads() -> bool:
	return entitlements.has("remove_ads")

func add_entitlement(id: String) -> bool:
	if entitlements.has(id):
		return false
	entitlements[id] = true
	var grant: Dictionary = MonetizationConfig.product(id).get("grant", {})
	if id == "remove_ads":
		analytics.log_event("remove_ads_activated")
	for t in _themes_of(grant):
		analytics.log_event("premium_theme_unlocked", {"theme": t})
	save_state()
	entitlements_changed.emit()
	return true

func revoke_entitlement(id: String) -> void:
	if not entitlements.erase(id):
		return
	if not theme_unlocked(GameState.theme_id):
		GameState.theme_id = Themes.DEFAULT
		GameState.save_stats()
	save_state()
	entitlements_changed.emit()

func _themes_of(grant: Dictionary) -> Array:
	var out: Array = grant.get("themes", []).duplicate()
	if grant.has("theme"):
		out.append(grant.theme)
	return out

## Classic is free; others by Merge Coins or purchase (never purchase-only).
func theme_unlocked(theme: String) -> bool:
	if theme == Themes.DEFAULT or earned_themes.has(theme):
		return true
	for id in entitlements:
		if theme in _themes_of(MonetizationConfig.product(id).get("grant", {})):
			return true
	return false

func unlock_theme_with_coins(theme: String) -> bool:
	if theme_unlocked(theme) or not Themes.is_valid(theme):
		return false
	if not Progress.spend(MonetizationConfig.THEME_COIN_PRICE, "theme:" + theme):
		return false
	earned_themes[theme] = true
	save_state()
	entitlements_changed.emit()
	return true

func cosmetic_entitled(cosmetic_id: String) -> bool:
	for id in entitlements:
		if cosmetic_id in MonetizationConfig.product(id).get("grant", {}).get("cosmetics", []):
			return true
	return false

# --- Rewarded placements (all optional; rewards only after the SDK reward callback) --------------

## Shows a rewarded ad and calls on_earned once if (and only if) the reward was confirmed.
func offer_rewarded(placement: String, on_earned: Callable, on_done := Callable()) -> bool:
	if not ads.show_rewarded(placement):
		return false
	var handler := func(p: String, earned: bool) -> void:
		if p != placement:
			return
		if earned:
			on_earned.call()
		if on_done.is_valid():
			on_done.call(earned)
	ads.rewarded_finished.connect(handler, CONNECT_ONE_SHOT)
	return true

func daily_bonus_claimed() -> bool:
	return Progress.claimed.has("daily_bonus:" + Progress.today())

## Claims today's bonus (once per day). with_ad multiplies it after a confirmed reward.
func claim_daily_bonus(with_ad: bool, on_done := Callable()) -> bool:
	if daily_bonus_claimed():
		return false
	var base := int(MonetizationConfig.get_value("daily_bonus_coins"))
	var event := "daily_bonus:" + Progress.today()
	if not with_ad:
		var ok := RewardManager.grant_ad_reward(event, {"coins": base})
		if on_done.is_valid():
			on_done.call(ok)
		return ok
	var mult := int(MonetizationConfig.get_value("daily_bonus_ad_multiplier"))
	return offer_rewarded("daily_bonus", func(): RewardManager.grant_ad_reward(event, {"coins": base * mult}), on_done)

func powerup_ads_left() -> int:
	var used := 0
	for i in int(MonetizationConfig.get_value("powerup_ads_per_day")):
		if Progress.claimed.has("ad_powerup:%s:%d" % [Progress.today(), i]):
			used += 1
	return int(MonetizationConfig.get_value("powerup_ads_per_day")) - used

## +1 power-up (deterministic pick per slot, so a repeated callback can't change or double it).
func watch_for_powerup(on_done := Callable()) -> bool:
	var slot := int(MonetizationConfig.get_value("powerup_ads_per_day")) - powerup_ads_left()
	if powerup_ads_left() <= 0:
		return false
	var event := "ad_powerup:%s:%d" % [Progress.today(), slot]
	var keys: Array = PowerUps.DATA.keys()
	var pick: String = keys[abs(hash(event)) % keys.size()]
	return offer_rewarded("extra_powerup", func(): RewardManager.grant_ad_reward(event, {pick: 1}), on_done)

# --- Save -------------------------------------------------------------------------------------

func load_state() -> void:
	entitlements = {}
	processed = {}
	earned_themes = {}
	ads.levels_since_interstitial = 0
	consent.from_dict({})
	var cfg := ConfigFile.new()
	var err := cfg.load(save_path)
	if err != OK:
		# First run with locked themes: players who already played keep every theme they had.
		if GameState.games_played > 0:
			for t in Themes.ORDER:
				if t != Themes.DEFAULT:
					earned_themes[t] = true
		return
	for id in _arr(cfg, "entitlements", "cache"):
		if MonetizationConfig.product(str(id)).get("type") == "non_consumable":
			entitlements[str(id)] = true
	for id in _arr(cfg, "transactions", "processed"):
		processed[str(id)] = true
	for t in _arr(cfg, "themes", "earned"):
		if Themes.is_valid(str(t)):
			earned_themes[str(t)] = true
	var c: Variant = cfg.get_value("consent", "state", {})
	consent.from_dict(c if typeof(c) == TYPE_DICTIONARY else {})
	var n: Variant = cfg.get_value("ads", "levels_since_interstitial", 0)
	ads.levels_since_interstitial = maxi(int(n), 0) if typeof(n) == TYPE_INT else 0

func save_state() -> void:
	var keys := processed.keys()
	if keys.size() > PROCESSED_LIMIT:
		for k in keys.slice(0, keys.size() - PROCESSED_LIMIT):
			processed.erase(k)
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("entitlements", "cache", entitlements.keys())
	cfg.set_value("transactions", "processed", processed.keys())
	cfg.set_value("themes", "earned", earned_themes.keys())
	cfg.set_value("consent", "state", consent.to_dict())
	cfg.set_value("ads", "levels_since_interstitial", ads.levels_since_interstitial)
	if cfg.save(save_path) != OK:
		push_warning("could not save shop state")

func _arr(cfg: ConfigFile, s: String, k: String) -> Array:
	var v: Variant = cfg.get_value(s, k, [])
	return v if typeof(v) == TYPE_ARRAY else []
