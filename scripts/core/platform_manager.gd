extends Node

## PlatformManager - Bridges Zen Mahjong to Google Play In-App Review,
## Google Play Billing ("Remove Ads" IAP), Native Share Sheet,
## Local Daily Streak Reminder Notifications, and Feedback Support.

signal remove_ads_purchased
signal remove_ads_price_updated(price_str: String)
signal billing_status_message(message: String)
signal in_app_review_requested
signal share_completed(text: String)

const PLAY_STORE_URL: String = "https://play.google.com/store/apps/details?id=com.zenmahjong.game"
const WEBSITE_URL: String = "https://zen-mahjong.emberbytestudios.workers.dev"
const QUERY_API_URL: String = "https://zen-mahjong.emberbytestudios.workers.dev/api/query"
const FEEDBACK_EMAIL: String = "emberbytestudios6@gmail.com"
const DEFAULT_REMOVE_ADS_PRICE: String = "$2.99"

var is_plugin_available: bool = false
var _plugin: Object = null
var remove_ads_price: String = DEFAULT_REMOVE_ADS_PRICE

func _ready() -> void:
	_init_plugin()
	_sync_daily_reminder_on_boot()

func _init_plugin() -> void:
	if Engine.has_singleton("ZenPlayPlugin"):
		_plugin = Engine.get_singleton("ZenPlayPlugin")
		is_plugin_available = true
		print("[PlatformManager] Native ZenPlayPlugin detected!")
		
		if _plugin.has_signal("in_app_review_completed"):
			_plugin.connect("in_app_review_completed", _on_native_review_completed)
		if _plugin.has_signal("remove_ads_purchased"):
			_plugin.connect("remove_ads_purchased", _on_native_remove_ads_purchased)
		if _plugin.has_signal("remove_ads_price_loaded"):
			_plugin.connect("remove_ads_price_loaded", _on_native_price_loaded)
		if _plugin.has_signal("billing_error"):
			_plugin.connect("billing_error", _on_native_billing_error)
			
		# Sync locally cached ownership & initialize Google Play Billing
		if _plugin.has_method("isRemoveAdsOwned") and bool(_plugin.isRemoveAdsOwned()):
			_grant_remove_ads()
		if _plugin.has_method("initializeBilling"):
			_plugin.initializeBilling()
	else:
		is_plugin_available = false
		print("[PlatformManager] Running in Desktop/Mock mode (ZenPlayPlugin not present)")

func _sync_daily_reminder_on_boot() -> void:
	var sm = get_node_or_null("/root/SaveManager")
	if sm and sm.get_setting("daily_reminder_enabled", false):
		set_daily_reminder(true)

func is_online() -> bool:
	if is_plugin_available and _plugin and _plugin.has_method("isOnline"):
		return bool(_plugin.isOnline())
	var ads = get_node_or_null("/root/AdsManager")
	if ads and ads.has_method("is_online"):
		return ads.is_online()
	return true

# ==============================================================================
#                        GOOGLE PLAY IN-APP REVIEW
# ==============================================================================

## Triggers Google Play In-App Review at peak positive gameplay moments (Level 5, 15, 30, or Milestone).
func request_in_app_review_if_eligible(level_id: int, is_milestone: bool = false) -> bool:
	var sm = get_node_or_null("/root/SaveManager")
	if not sm or not sm.has_method("can_prompt_in_app_review"):
		return false
	if not sm.can_prompt_in_app_review():
		return false
	var eligible_level = (level_id == 5 or level_id == 15 or level_id == 30 or (is_milestone and level_id >= 5))
	if not eligible_level:
		return false
		
	sm.mark_in_app_review_prompted()
	in_app_review_requested.emit()
	if is_plugin_available and _plugin and _plugin.has_method("requestInAppReview"):
		_plugin.requestInAppReview()
	else:
		print("[PlatformManager MOCK] In-App Review triggered after Level %d" % level_id)
	return true

func _on_native_review_completed() -> void:
	print("[PlatformManager] Native In-App Review flow completed")

# ==============================================================================
#                     GOOGLE PLAY BILLING (REMOVE ADS)
# ==============================================================================

func get_remove_ads_price() -> String:
	return remove_ads_price

func purchase_remove_ads() -> void:
	var sm = get_node_or_null("/root/SaveManager")
	if sm and sm.is_ads_removed():
		billing_status_message.emit("Ads are already removed!")
		return
	if is_plugin_available and _plugin and _plugin.has_method("purchaseRemoveAds"):
		_plugin.purchaseRemoveAds()
	else:
		print("[PlatformManager MOCK] Simulating Remove Ads (%s) purchase" % remove_ads_price)
		_grant_remove_ads()
		billing_status_message.emit("Thank you! Banner & interstitial ads are now permanently removed.")

func restore_purchases() -> void:
	if is_plugin_available and _plugin and _plugin.has_method("restorePurchases"):
		_plugin.restorePurchases()
		billing_status_message.emit("Checking Google Play purchases...")
	else:
		var sm = get_node_or_null("/root/SaveManager")
		if sm and sm.is_ads_removed():
			billing_status_message.emit("Remove Ads purchase restored!")
		else:
			billing_status_message.emit("No previous purchases found.")

func _grant_remove_ads() -> void:
	var sm = get_node_or_null("/root/SaveManager")
	if sm and sm.has_method("set_ads_removed"):
		sm.set_ads_removed(true)
	remove_ads_purchased.emit()

func _on_native_remove_ads_purchased() -> void:
	_grant_remove_ads()
	billing_status_message.emit("Thank you! Banner & interstitial ads are now permanently removed.")

func _on_native_price_loaded(price_str: String) -> void:
	if not price_str.is_empty():
		remove_ads_price = price_str
		remove_ads_price_updated.emit(price_str)

func _on_native_billing_error(msg: String) -> void:
	billing_status_message.emit(msg)

# ==============================================================================
#                           NATIVE SHARE SHEET
# ==============================================================================

func build_victory_share_text(level_id: int, time_str: String, percentile_str: String, best_combo: int = 0, is_pure_seal: bool = false) -> String:
	var combo_part = " (x%d Zen Flow!)" % best_combo if best_combo >= 2 else ""
	var hard_part = " 🔥 Extra Hard" if level_id >= 81 and level_id <= 200 else ""
	var seal_part = " 🏅 Pure Gold Seal!" if is_pure_seal else ""
	return "🌸 I just cleared Level %d%s in Zen Mahjong Solitaire in %s — topping %s of players%s!%s\nRelax your mind & play free: %s" % [
		level_id, hard_part, time_str, percentile_str, combo_part, seal_part, PLAY_STORE_URL
	]

func share_victory(level_id: int, time_str: String, percentile_str: String, best_combo: int = 0, is_pure_seal: bool = false) -> String:
	var share_body = build_victory_share_text(level_id, time_str, percentile_str, best_combo, is_pure_seal)
	if is_plugin_available and _plugin and _plugin.has_method("shareText"):
		_plugin.shareText("Zen Mahjong Solitaire", share_body)
	else:
		DisplayServer.clipboard_set(share_body)
		print("[PlatformManager] Share text copied to clipboard: %s" % share_body)
	share_completed.emit(share_body)
	return share_body

# ==============================================================================
#                      DAILY STREAK LOCAL REMINDER
# ==============================================================================

func set_daily_reminder(enabled: bool, hour: int = 20, minute: int = 0) -> void:
	var sm = get_node_or_null("/root/SaveManager")
	if sm and sm.get_setting("daily_reminder_enabled", false) != enabled:
		sm.set_setting("daily_reminder_enabled", enabled)
		
	if is_plugin_available and _plugin:
		if enabled and _plugin.has_method("scheduleDailyReminder"):
			var streak_days = sm.get_daily_streak() if (sm and sm.has_method("get_daily_streak")) else 0
			var body_msg = "Your Day %d Zen Streak awaits — play today's puzzle & earn bonus Zen Petals 🌸" % max(1, streak_days) if streak_days > 0 else "Your Zen Garden awaits — unwind with today's puzzle & claim daily Zen Petals 🌸"
			_plugin.scheduleDailyReminder(
				hour,
				minute,
				"Zen Mahjong Solitaire 🌸",
				body_msg
			)
		elif not enabled and _plugin.has_method("cancelDailyReminder"):
			_plugin.cancelDailyReminder()
	else:
		print("[PlatformManager MOCK] Daily reminder %s (%02d:%02d)" % ["scheduled" if enabled else "canceled", hour, minute])

# ==============================================================================
#                         FEEDBACK & BUG REPORT
# ==============================================================================

func build_customer_query_payload(category: String, contact: String, message: String) -> Dictionary:
	var sm = get_node_or_null("/root/SaveManager")
	var rlm = get_node_or_null("/root/ResponsiveLayoutManager")
	var gm = get_node_or_null("/root/GameManager")
	return {
		"source": "android_app",
		"category": category.strip_edges(),
		"contact": contact.strip_edges(),
		"message": message.strip_edges(),
		"app_version": str(ProjectSettings.get_setting("application/config/version", "1.2.0")),
		"os": OS.get_name(),
		"layout_profile": rlm.current_profile if rlm else "unknown",
		"current_level": gm.active_level_id if gm else (int(sm.progress.get("max_unlocked_level", 1)) if sm else 1),
		"language": str(sm.get_setting("language", "en")) if sm else "en"
	}

func open_feedback_email(category: String = "General Feedback", message: String = "") -> void:
	var app_ver = str(ProjectSettings.get_setting("application/config/version", "1.2.0"))
	var os_name = OS.get_name()
	var subject = "Zen Mahjong [%s] (v%s - %s)" % [category, app_ver, os_name]
	var body = "Hi EmberByte Studios,\n\nCategory: %s\n\n%s\n" % [
		category,
		message if not message.strip_edges().is_empty() else "Here is my query or request:"
	]
	var mailto = "mailto:%s?subject=%s&body=%s" % [
		FEEDBACK_EMAIL,
		subject.uri_encode(),
		body.uri_encode()
	]
	OS.shell_open(mailto)
