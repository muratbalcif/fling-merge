## StoreKit 2 (iOS) and Google Play Billing (Android) via "godot-iap" 1.2.9 (addons/godot-iap,
## OpenIAP). Uses only GodotIapWrapper methods/signals read from the plugin source.
## Verification here is the platform's local check (StoreKit 2 JWS on iOS); server-side
## receipt validation is still required before launch (docs/MONETIZATION.md).
class_name AppStoreProvider
extends PurchaseProvider

const Types = preload("res://addons/godot-iap/types.gd")

var iap: Node

func provider_name() -> String:
	return "app_store" if OS.get_name() == "iOS" else "google_play"

static func is_available() -> bool:
	match OS.get_name():
		"iOS": return ClassDB.class_exists("GodotIap")
		"Android": return Engine.has_singleton("GodotIap")
	return false

func _ready() -> void:
	iap = load("res://addons/godot-iap/godot_iap.gd").new()
	add_child(iap)
	iap.purchase_updated.connect(_on_purchase)
	iap.purchase_error.connect(_on_error)

var _connect_thread: Thread

## The native iOS initConnection blocks its caller (~30 s on the main thread, which froze the
## menu), so it runs on a worker thread and reports back on the main thread.
func connect_store() -> void:
	if _connect_thread:
		return
	_connect_thread = Thread.new()
	_connect_thread.start(func():
		var ok: bool = iap.init_connection()
		_finish_connect.call_deferred(ok))

func _finish_connect(ok: bool) -> void:
	_connect_thread.wait_to_finish()
	_connect_thread = null
	ready_changed.emit(ok)

func fetch_products(ids: Array) -> void:
	var req := Types.ProductRequest.new()
	var skus: Array[String] = []
	for id in ids:
		skus.append(str(id))
	req.skus = skus
	req.type = Types.ProductQueryType.IN_APP
	var raw: Dictionary
	if OS.get_name() == "iOS" and iap._native_plugin:
		raw = await _fetch_ios(req.to_dict())
	else:
		raw = await iap._fetch_products_raw(req.to_dict())
	var out := {}
	for p in raw.get("products", []):
		if p is Dictionary and p.has("id"):
			out[p.id] = {"price_text": str(p.get("displayPrice", "")),
					"title": str(p.get("title", "")), "description": str(p.get("description", ""))}
	products_fetched.emit(out)

## Same as GodotIapWrapper._fetch_products_raw's iOS branch, but the native call (which blocked
## the main thread ~30 s) runs on a worker thread; the result still arrives via products_fetched.
func _fetch_ios(request: Dictionary) -> Dictionary:
	var t := Thread.new()
	t.start(iap._native_plugin.fetchProducts.bind(JSON.stringify(request)))
	var res: Dictionary = await iap.products_fetched
	_reap(t)  # the native call itself returns ~30 s after delivering the result
	var arr: Array = []
	if res.get("success", false):
		var parsed = JSON.parse_string(str(res.get("productsJson", "[]")))
		if parsed is Array:
			arr = parsed
	return {"products": arr, "error": res.get("error", "")}

## Joins a finished worker thread without ever blocking the main thread on it.
func _reap(t: Thread) -> void:
	while t.is_alive():
		await get_tree().create_timer(1.0).timeout
	t.wait_to_finish()

func purchase(product_id: String) -> void:
	var props := Types.RequestPurchaseProps.from_dict({"type": "in-app", "requestPurchase": {
			"apple": {"sku": product_id}, "google": {"skus": [product_id]}}})
	var res: Dictionary = iap._request_purchase_raw(props.to_dict())
	if not res.get("success", false) and res.has("error"):
		_on_error({"code": res.get("code", "unknown"), "message": str(res.error), "productId": product_id})
	# success: the result arrives through purchase_updated

var _raw := {}  # our txn id -> the store's purchase dictionary (needed to finish it)

func _on_purchase(p: Dictionary) -> void:
	var pid := str(p.get("productId", ""))
	var tid := str(p.get("transactionId", p.get("id", p.get("purchaseToken", ""))))
	var state := str(p.get("purchaseState", "unknown"))
	_raw[tid] = p
	var verified := true
	if OS.get_name() == "iOS":
		verified = iap.is_transaction_verified_ios(pid)
	transaction_updated.emit({"id": tid, "product_id": pid, "verified": verified, "error": "",
			"state": "purchased" if state == "purchased" else ("pending" if state == "pending" else "failed")})

func _on_error(e: Dictionary) -> void:
	var code := str(e.get("code", ""))
	transaction_updated.emit({"id": "", "product_id": str(e.get("productId", "")), "verified": false,
			"state": "cancelled" if code == "user-cancelled" else ("pending" if code == "pending" else "failed"),
			"error": code})

func finish(txn: Dictionary, consumable: bool) -> void:
	var p: Dictionary = _raw.get(txn.get("id", ""), {})
	if not p.is_empty():
		iap.finish_transaction_dict(p, consumable)
		_raw.erase(txn.id)

var _restore_thread: Thread

## sync_ios / getAvailablePurchases are blocking native calls too: worker thread, result on main.
## AppStore.sync() (sync_ios) can prompt for sign-in and froze the app ~30 s at launch;
## Apple wants it only on an explicit Restore tap. Transactions alone are read silently.
func restore(user_initiated := false) -> void:
	if _restore_thread:
		return
	_restore_thread = Thread.new()
	_restore_thread.start(func():
		if user_initiated and OS.get_name() == "iOS":
			iap.sync_ios()
		_finish_restore.call_deferred(iap._get_available_purchases_raw()))

func _finish_restore(found: Array) -> void:
	_restore_thread.wait_to_finish()
	_restore_thread = null
	var owned := []
	for p in found:
		if p is Dictionary and str(p.get("purchaseState", "purchased")) == "purchased":
			owned.append(str(p.get("productId", "")))
			if not _raw.has(str(p.get("transactionId", ""))):
				_on_purchase(p)  # unfinished purchases get delivered (granted once by txn id)
	restore_finished.emit(true, owned)
