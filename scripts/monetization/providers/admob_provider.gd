## AdMob via the Poing Studios "AdMob" plugin v5.1.0 (addons/admob, MIT). Uses only that
## plugin's GDScript API (MobileAds, RewardedAdLoader, InterstitialAdLoader, UMP classes),
## read from its source. Available only where its native singleton exists (iOS/Android export).
class_name AdMobProvider
extends AdProvider

const SINGLETON := "PoingGodotAdMob"

var _ads := {}  # format -> RewardedAd / InterstitialAd (one loaded ad per format)
var options_personalized := false

func provider_name() -> String:
	return "admob"

static func is_available() -> bool:
	return Engine.has_singleton(SINGLETON)

func initialize(options: Dictionary) -> void:
	var rc := RequestConfiguration.new()
	if options.get("child_directed", true):
		rc.tag_for_child_directed_treatment = RequestConfiguration.TagForChildDirectedTreatment.TRUE
		rc.tag_for_under_age_of_consent = RequestConfiguration.TagForUnderAgeOfConsent.TRUE
	rc.max_ad_content_rating = str(options.get("max_rating", "G"))
	options_personalized = options.get("personalized", false) == true
	MobileAds.set_request_configuration(rc)
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_status): initialized.emit(true)
	MobileAds.initialize(listener)

func is_loaded(format: String) -> bool:
	return _ads.has(format)

func load_ad(format: String, unit_id: String) -> void:
	var req := AdRequest.new()
	if not options_personalized:
		req.extras = {"npa": "1"}  # non-personalized ads
	if format == "rewarded":
		var cb := RewardedAdLoadCallback.new()
		cb.on_ad_loaded = func(ad: RewardedAd): _on_ad_ready(format, ad)
		cb.on_ad_failed_to_load = func(e: LoadAdError): ad_load_failed.emit(format, str(e.message) if e else "load_failed")
		RewardedAdLoader.new().load(unit_id, req, cb)
	elif format == "interstitial":
		var cb := InterstitialAdLoadCallback.new()
		cb.on_ad_loaded = func(ad: InterstitialAd): _on_ad_ready(format, ad)
		cb.on_ad_failed_to_load = func(e: LoadAdError): ad_load_failed.emit(format, str(e.message) if e else "load_failed")
		InterstitialAdLoader.new().load(unit_id, req, cb)
	else:
		ad_load_failed.emit(format, "unsupported_format")

func _on_ad_ready(format: String, ad) -> void:
	var fs := FullScreenContentCallback.new()
	fs.on_ad_showed_full_screen_content = func(): ad_shown.emit(format)
	fs.on_ad_failed_to_show_full_screen_content = func(e: AdError):
		_drop(format)
		ad_failed_to_show.emit(format, str(e.message) if e else "show_failed")
	fs.on_ad_dismissed_full_screen_content = func():
		_drop(format)
		ad_closed.emit(format)
	ad.full_screen_content_callback = fs
	_ads[format] = ad
	ad_loaded.emit(format)

func show_ad(format: String) -> void:
	var ad = _ads.get(format)
	if ad == null:
		ad_failed_to_show.emit.call_deferred(format, "not_loaded")
		return
	if format == "rewarded":
		var l := OnUserEarnedRewardListener.new()
		l.on_user_earned_reward = func(_item): user_earned_reward.emit(format)  # SDK-confirmed reward
		ad.show(l)
	else:
		ad.show()

func _drop(format: String) -> void:
	var ad = _ads.get(format)
	_ads.erase(format)
	if ad:
		ad.destroy.call_deferred()

## Google UMP consent (same plugin). done(state) gets a ConsentManager state string.
func gather_consent(under_age: bool, done: Callable) -> void:
	var params := ConsentRequestParameters.new()
	params.tag_for_under_age_of_consent = under_age
	var info := UserMessagingPlatform.consent_information
	var finish := func():
		match info.get_consent_status():
			ConsentInformation.ConsentStatus.OBTAINED: done.call(ConsentManager.OBTAINED)
			ConsentInformation.ConsentStatus.NOT_REQUIRED: done.call(ConsentManager.NOT_REQUIRED)
			_: done.call(ConsentManager.DECLINED)  # limited, non-personalized ads only
	info.update(params, func():
		if info.get_is_consent_form_available() and info.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED:
			UserMessagingPlatform.load_consent_form(
				func(form: ConsentForm): form.show(func(_err): finish.call()),
				func(_err): finish.call())
		else:
			finish.call(),
		func(_err): done.call(ConsentManager.UNKNOWN))  # network error: no ads this session

func privacy_options_required() -> bool:
	return UserMessagingPlatform.consent_information.get_privacy_options_requirement_status() \
			== ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED

func show_privacy_options(done: Callable) -> void:
	UserMessagingPlatform.show_privacy_options_form(func(_err): done.call())
