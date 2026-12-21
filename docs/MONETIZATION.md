# Fling Merge – Monetization

The game is fully playable with no ads and no purchases. All ad offers are optional and labelled
"AD ▶"; nothing is purchase-only (themes can be unlocked with Merge Coins earned by playing).

## Status (honest)

| Part | Status |
|---|---|
| Architecture, rules, rewards, UI, save data | Done, covered by headless tests (mock providers) |
| AdMob + Google UMP | Poing Studios AdMob plugin **v5.1.0** (`addons/admob`, MIT; iOS SDK 13.9.0, UMP 3.1.0 via SPM). Mapped in `admob_provider.gd`. iOS build links and embeds it; **ads not yet seen on a device** |
| StoreKit 2 / Play Billing | **godot-iap 1.2.9** (`addons/godot-iap`, OpenIAP). Mapped in `app_store_provider.gd`. Products not created in the stores yet → shop shows "Unavailable" on device |
| Android | AdMob Android binaries installed but `admob/general/android/enabled=false`; no Android export preset |
| Real purchases | **Never tested** (no store products, no sandbox account) |

Provider choice: native SDK when present (debug builds use Google's **test** ad units), mocks only
in debug builds without a native SDK (desktop/tests), otherwise nothing.

Local patch: `addons/godot-iap/bin/godot_iap.gdextension` points iOS at `GodotIap.framework` /
`SwiftGodotRuntime.framework` (the folders) instead of the binaries inside; without it Godot
links but does not embed the frameworks and the app crashes at launch. Re-apply after updating.

AdMob app ID: `project.godot` keeps Google's **test** app ID. Put the real iOS app ID
(`admob/general/ios/app_id`) only in the release export environment, never in Git.

Release builds never create mock providers (`MonetizationConfig.is_test_mode()` requires a debug
build). With no native bridge, a release build shows "Store unavailable" and no ad offers.

## Architecture

```
scripts/monetization/
  monetization_manager.gd  autoload "Monetization": wiring, entitlements, shop save (user://shop.cfg)
  monetization_config.gd   config/monetization.cfg + product catalog (no prices: prices come from the store)
  ad_manager.gd            loading, showing, eligibility, frequency caps (never grants)
  purchase_manager.gd      fetch -> purchase -> verify -> grant -> finish -> persist; restore/revoke
  reward_manager.gd        all grants via Progress.grant(event_id) => idempotent
  consent_manager.gd       consent state, child-directed options
  analytics.gd             optional, whitelisted, non-identifying events (in-memory mock; no SDK)
  providers/               AdProvider, MockAdProvider, AdMobProvider,
                           PurchaseProvider, MockPurchaseProvider, AppStoreProvider
```

Signals carry every state: loaded, load failed (no fill/network, retried after 30 s), shown,
failed to show, closed, reward earned; purchase pending/cancelled/failed/purchased/already owned.
A 90 s watchdog makes sure the game never waits forever on an ad.

## Placements

Rewarded (optional, only if an ad is loaded, reward **only after the SDK reward callback**):
- **Continue** after a "GAME OVER" (danger line): once per game; clears the top orbs and resumes.
- **Double coins** on a campaign level win: event `ad_double:<completion id>` → granted once.
- **Daily bonus**: claim 50 coins, or watch an ad for ×3; one claim per day (`daily_bonus:<date>`).
- **Extra power-up**: up to 3 per day (`ad_powerup:<date>:<slot>`), deterministic pick per slot.

Interstitial (never during play, never with Remove Ads): only when leaving a **completed campaign
level** (Next / Map), after the end modal is closed. Rules (config):
`interstitial_frequency_cap=3` levels, `minimum_interstitial_interval=180` s,
`launch_grace_seconds=90`, `purchase_grace_seconds=120`. Never after a game over.

## Products (create these IDs in both stores)

| ID | Type | Grant |
|---|---|---|
| merge_coins_500 / 1200 / 3000 / 7000 / 15000 | consumable | Merge Coins |
| remove_ads | non-consumable | no interstitials/banners (rewarded stays) |
| premium_fruit/drink/sweet/animal_theme | non-consumable | that theme (also unlockable for 1000 coins) |
| golden_collection | non-consumable | Gold Rim jar + Sunset background |
| rainbow_collection | non-consumable | Neon orbs + Sparkle trail |
| legendary_collection | non-consumable | all four themes |

Names/descriptions: `MonetizationConfig.PRODUCTS`. Prices are always the store's `price_text`.
Cosmetic only: no product changes physics, scores or difficulty.

Duplicate protection: consumables are granted under `iap:<transaction id>` and the id is kept in
`[transactions] processed`; redelivered transactions are finished again but never re-granted.
Unverified transactions are never granted. Restore replaces the entitlement cache with the
store's list (refunds/revocations are removed; a revoked active theme falls back to Classic).

### Receipt validation (production)
Local data is **not** proof of purchase. Before launch, add server-side validation:
- Android: send `purchaseToken` to your server → Google Play Developer API
  `purchases.products.get` (and Real-time Developer Notifications for refunds/voids).
- iOS: StoreKit 2 signed transactions (JWS) verified on your server, or App Store Server API;
  App Store Server Notifications V2 for refunds.
Mark a transaction `verified` only after the server confirms it.

## Consent & children

The game may be played by children, so `config/monetization.cfg` sets `child_directed=true`:
non-personalized ads only, `max_ad_content_rating="G"`, no App Tracking Transparency prompt
(no `NSUserTrackingUsageDescription`), no advertising ID in analytics. Decide the store
audience **before** enabling production ads:
- Google Play: if children are in the target audience, follow the Families policy and use
  only Families-certified ad SDK configurations (`tagForChildDirectedTreatment`).
- Apple: if listed in the Kids category, third-party ads are heavily restricted; review the
  App Store Guidelines 1.3 / 5.1.4 first.
- Use Google UMP for EEA/UK consent; an age gate alone does not make a setup compliant.

Settings → "Privacy & ads": consent status, "Review privacy choices", Remove Ads status,
Restore Purchases (personalized-ads toggle only appears if `child_directed=false`).

## Setup still required (outside the code)

1. **AdMob**: create the app (Android + iOS) and rewarded + interstitial units. Put the IDs in
   `config/monetization.production.cfg` (copy from `.example`, gitignored). Never commit them.
   Every export preset must set **Resources → Filters to export non-resource files** to
   `config/*.cfg`, or the game ships without its ad units and shows no ads.
2. **Plugin**: pick a maintained Godot 4.x AdMob plugin that supports the project's Godot
   version, review its source, install it, and map its real API in `admob_provider.gd`
   (set `IMPLEMENTED := true` only after device testing). Record plugin + SDK versions here.
3. **Billing**: install GodotGooglePlayBilling (Android) and a StoreKit plugin (iOS), map them in
   the two provider files, create the products above in Play Console / App Store Connect.
4. **Consent**: add a Google UMP bridge and set `ConsentManager.ump_available`.
5. **Test devices**: register test devices in AdMob; keep `test_mode=true` for debug builds.
   Google test units are already in `config/monetization.cfg`.
6. **Android export**: not set up in this repo yet (needs SDK/keystore, Gradle build for plugins).
7. **iOS**: StoreKit capability, sandbox tester, privacy manifest/nutrition labels for the ad SDK.

## Release checklist
- [ ] `test_mode=false` in release config; production IDs only in the gitignored file
- [ ] Native providers mapped, `IMPLEMENTED := true`, tested on physical devices
- [ ] Server receipt validation live; providers mark `verified` from it
- [ ] Audience decided; Families/Kids rules checked; UMP configured
- [ ] Store listings: Data safety (Play) and App Privacy (Apple) filled in for the ad SDK
- [ ] Sandbox purchase, cancel, pending, refund and restore tested on both platforms
