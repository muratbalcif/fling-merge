## Monetization settings (config/monetization.cfg) and the product catalog.
## Prices are never stored here: they always come from the store.
class_name MonetizationConfig

const PATH := "res://config/monetization.cfg"
const PRODUCTION_PATH := "res://config/monetization.production.cfg"

const DEFAULTS := {
	"ads_enabled": true, "rewarded_ads_enabled": true, "interstitial_ads_enabled": true,
	"purchases_enabled": true, "analytics_enabled": false, "test_mode": true,
	"interstitial_frequency_cap": 3, "minimum_interstitial_interval": 180,
	"launch_grace_seconds": 90, "purchase_grace_seconds": 120,
	"child_directed": true, "max_ad_content_rating": "G",
	"continue_per_game": 1, "double_level_coins": true, "daily_bonus_coins": 50,
	"daily_bonus_ad_multiplier": 3, "powerup_ads_per_day": 3,
}

## Remove Ads is the only thing sold: themes and collections are free, coins are earned by playing.
const PRODUCTS := {
	"remove_ads": {"type": "non_consumable", "name": "Remove Ads", "description": "No more interstitial ads. Optional reward ads stay available.", "grant": {"entitlement": "remove_ads"}},
}

static var _values := {}
static var _units := {}

static func reload() -> void:
	_values = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for section in cfg.get_sections():
			for key in cfg.get_section_keys(section):
				if DEFAULTS.has(key) and typeof(cfg.get_value(section, key)) == typeof(DEFAULTS[key]):
					_values[key] = cfg.get_value(section, key)
	_units = {}
	if is_test_mode():
		for key in cfg.get_section_keys("test_ad_units") if cfg.has_section("test_ad_units") else []:
			_units[key] = str(cfg.get_value("test_ad_units", key))
	else:
		var prod := ConfigFile.new()
		if prod.load(PRODUCTION_PATH) == OK and prod.has_section("production_ad_units"):
			for key in prod.get_section_keys("production_ad_units"):
				_units[key] = str(prod.get_value("production_ad_units", key))

static func get_value(key: String) -> Variant:
	if _values.is_empty():
		reload()
	return _values.get(key, DEFAULTS.get(key))

static func set_value(key: String, v: Variant) -> void:  # tests / debug only
	if _values.is_empty():
		reload()
	_values[key] = v

## Test mode is never honored in release builds: they always use production units.
static func is_test_mode() -> bool:
	return bool(_values.get("test_mode", true)) and OS.is_debug_build()

## Ad unit for "rewarded"/"interstitial" on this platform ("" when not configured).
static func ad_unit(format: String) -> String:
	if _values.is_empty():
		reload()
	var platform := "ios" if OS.get_name() == "iOS" else "android"
	return _units.get("%s_%s" % [platform, format], "")

static func product(id: String) -> Dictionary:
	return PRODUCTS.get(id, {})
