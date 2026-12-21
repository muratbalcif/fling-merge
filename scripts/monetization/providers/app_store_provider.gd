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

func connect_store() -> void:
	ready_changed.emit(iap.init_connection())

func fetch_products(ids: Array) -> void:
	var req := Types.ProductRequest.new()
	var skus: Array[String] = []
	for id in ids:
		skus.append(str(id))
	req.skus = skus
	req.type = Types.ProductQueryType.IN_APP
	var raw: Dictionary = await iap._fetch_products_raw(req.to_dict())
	var out := {}
	for p in raw.get("products", []):
		if p is Dictionary and p.has("id"):
			out[p.id] = {"price_text": str(p.get("displayPrice", "")),
					"title": str(p.get("title", "")), "description": str(p.get("description", ""))}
	products_fetched.emit(out)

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

func restore() -> void:
	if OS.get_name() == "iOS":
		iap.sync_ios()
	var owned := []
	for p in iap._get_available_purchases_raw():
		if p is Dictionary and str(p.get("purchaseState", "purchased")) == "purchased":
			owned.append(str(p.get("productId", "")))
			if not _raw.has(str(p.get("transactionId", ""))):
				_on_purchase(p)  # unfinished purchases get delivered (granted once by txn id)
	restore_finished.emit(true, owned)
