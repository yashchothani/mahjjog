extends Node

## AdsManager - Centralized Google AdMob controller for Zen Mahjong.
## Integrates Banner, Interstitial, and Rewarded Ads with native Android plugin support,
## Remove Ads IAP suppression, online verification for rewarded ads, and safe desktop/test fallbacks.

signal initialization_complete
signal banner_loaded
signal banner_failed(error_code: int)
signal banner_visibility_changed(visible: bool, height_px: int)
signal interstitial_loaded
signal interstitial_failed(error_code: int)
signal interstitial_closed
signal rewarded_loaded
signal rewarded_failed(error_code: int)
signal rewarded_earned(reward_type: String, amount: int)
signal rewarded_unavailable(reason: String)
signal rewarded_closed

# Production AdMob IDs
const PROD_APP_ID: String = "ca-app-pub-8300608634720564~9088388960"
const PROD_BANNER_ID: String = "ca-app-pub-8300608634720564/2044915571"
const PROD_INTERSTITIAL_ID: String = "ca-app-pub-8300608634720564/7979768530"
const PROD_REWARDED_ID: String = "ca-app-pub-8300608634720564/1661772191"

# Official Google Android Test Ad Unit IDs (protects against accidental invalid traffic during dev)
const TEST_BANNER_ID: String = "ca-app-pub-3940256099942544/6300978111"
const TEST_INTERSTITIAL_ID: String = "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

# Use test ads automatically in debug builds, production ads in release builds
@export var force_test_ads: bool = false

var is_plugin_available: bool = false
var _plugin: Object = null
var _is_banner_loaded: bool = false
var _is_banner_visible: bool = false
var _banner_requested_visible: bool = false
var _native_banner_height_px: int = 0

# Test hook: simulate offline state in unit tests without needing Android
var mock_offline: bool = false

# Interstitial pacing: show interstitial ad every 3 cleared levels
var levels_cleared_since_last_ad: int = 0
const INTERSTITIAL_FREQUENCY: int = 3

var _pending_reward_callback: Callable = Callable()
var _pending_reward_type: String = "Hints"
var _pending_reward_amount: int = 3

# Gentle exponential backoff retry counters for native AdMob transient no-fill / startup delays
const RETRY_DELAYS_SEC: Array[float] = [15.0, 30.0, 60.0]
var _banner_retry_count: int = 0
var _banner_retry_scheduled: bool = false
var _interstitial_retry_count: int = 0
var _interstitial_retry_scheduled: bool = false
var _rewarded_retry_count: int = 0
var _rewarded_retry_scheduled: bool = false

func _ready() -> void:
	_init_plugin()
	var sm = get_node_or_null("/root/SaveManager")
	if sm and sm.has_signal("ads_removed_changed"):
		if not sm.ads_removed_changed.is_connected(_on_ads_removed_changed):
			sm.ads_removed_changed.connect(_on_ads_removed_changed)

func _use_test_ids() -> bool:
	return force_test_ads or OS.is_debug_build()

func is_ads_removed() -> bool:
	var sm = get_node_or_null("/root/SaveManager")
	if sm and sm.has_method("is_ads_removed"):
		return sm.is_ads_removed()
	return false

func is_online() -> bool:
	if mock_offline:
		return false
	if is_plugin_available and _plugin:
		return bool(_plugin.call("isNetworkAvailable"))
	if Engine.has_singleton("ZenPlayPlugin"):
		var play_plugin = Engine.get_singleton("ZenPlayPlugin")
		if play_plugin:
			return bool(play_plugin.call("isOnline"))
	return true

func get_banner_ad_unit_id() -> String:
	return TEST_BANNER_ID if _use_test_ids() else PROD_BANNER_ID

func get_interstitial_ad_unit_id() -> String:
	return TEST_INTERSTITIAL_ID if _use_test_ids() else PROD_INTERSTITIAL_ID

func get_rewarded_ad_unit_id() -> String:
	return TEST_REWARDED_ID if _use_test_ids() else PROD_REWARDED_ID

func _init_plugin() -> void:
	if Engine.has_singleton("AdMobPlugin"):
		_plugin = Engine.get_singleton("AdMobPlugin")
		is_plugin_available = true
		print("[AdsManager] Native AdMobPlugin detected!")
		
		# Connect native signals
		if _plugin.has_signal("initialization_complete"):
			_plugin.connect("initialization_complete", _on_native_init_complete)
		if _plugin.has_signal("banner_loaded"):
			_plugin.connect("banner_loaded", _on_native_banner_loaded)
		if _plugin.has_signal("banner_height_changed"):
			_plugin.connect("banner_height_changed", _on_native_banner_height_changed)
		if _plugin.has_signal("banner_failed_to_load"):
			_plugin.connect("banner_failed_to_load", _on_native_banner_failed)
		if _plugin.has_signal("interstitial_loaded"):
			_plugin.connect("interstitial_loaded", _on_native_interstitial_loaded)
		if _plugin.has_signal("interstitial_failed_to_load"):
			_plugin.connect("interstitial_failed_to_load", _on_native_interstitial_failed)
		if _plugin.has_signal("interstitial_dismissed"):
			_plugin.connect("interstitial_dismissed", _on_native_interstitial_dismissed)
		if _plugin.has_signal("rewarded_loaded"):
			_plugin.connect("rewarded_loaded", _on_native_rewarded_loaded)
		if _plugin.has_signal("rewarded_failed_to_load"):
			_plugin.connect("rewarded_failed_to_load", _on_native_rewarded_failed)
		if _plugin.has_signal("rewarded_user_earned_reward"):
			_plugin.connect("rewarded_user_earned_reward", _on_native_rewarded_earned)
		if _plugin.has_signal("rewarded_dismissed"):
			_plugin.connect("rewarded_dismissed", _on_native_rewarded_dismissed)
			
		_plugin.initialize()
	else:
		is_plugin_available = false
		print("[AdsManager] Running in Desktop/Mock mode (AdMobPlugin not present on this platform)")
		emit_signal.call_deferred("initialization_complete")

func _on_native_init_complete() -> void:
	print("[AdsManager] Native AdMob initialized. Preloading ads...")
	initialization_complete.emit()
	if not is_ads_removed():
		load_banner(false)
		load_interstitial()
	load_rewarded()

func _on_ads_removed_changed(removed: bool) -> void:
	if removed:
		hide_banner()
		if is_plugin_available and _plugin:
			_plugin.call("destroyBanner")
		_is_banner_loaded = false
		_is_banner_visible = false
		_native_banner_height_px = 0
		banner_visibility_changed.emit(false, 0)

# ==============================================================================
#                               BANNER ADS
# ==============================================================================

func get_banner_height_px() -> int:
	if not _is_banner_visible or is_ads_removed():
		return 0
	if is_plugin_available and _plugin:
		if not _is_banner_loaded:
			return 0
		var reported := int(_plugin.call("getBannerHeightPx"))
		if reported > 0:
			_native_banner_height_px = reported
		if _native_banner_height_px > 0:
			return _native_banner_height_px
		# Safe Android fallback: 50dp banner at device DPI when view hasn't finished measuring yet
		var dpi := maxi(160, DisplayServer.screen_get_dpi())
		return int(ceilf(50.0 * (float(dpi) / 160.0)))
	return 50 if _is_banner_visible else 0

## Converts physical banner height in pixels to exact Godot logical viewport pixels,
## including a +6 logical px visual buffer so ads NEVER touch or cover game UI buttons.
func get_banner_logical_height(control: Control = null) -> float:
	if not is_plugin_available or is_ads_removed():
		return 0.0
	var px := get_banner_height_px()
	if px <= 0:
		return 0.0
	var vp_size := Vector2(1280.0, 720.0)
	if control and control.get_viewport():
		vp_size = control.get_viewport().get_visible_rect().size
	elif get_tree() and get_tree().root:
		vp_size = get_tree().root.get_visible_rect().size
	var win_sz := DisplayServer.window_get_size()
	# Match orientation so a stale portrait/landscape window_get_size() never distorts scale
	var win_h := float(mini(win_sz.x, win_sz.y)) if vp_size.x >= vp_size.y else float(maxi(win_sz.x, win_sz.y))
	if win_h <= 0.0:
		return 0.0
	var raw_logical := float(px) * (vp_size.y / win_h)
	return clampf(raw_logical + 6.0, 0.0, 160.0)

func _on_native_banner_height_changed(height_px: int) -> void:
	if height_px > 0:
		_native_banner_height_px = height_px
		if _is_banner_visible and not is_ads_removed():
			banner_visibility_changed.emit(true, _native_banner_height_px)

func load_banner(on_top: bool = false) -> void:
	if is_ads_removed():
		return
	if is_plugin_available and _plugin:
		if not is_online():
			return
		_plugin.loadBanner(get_banner_ad_unit_id(), on_top)
	else:
		print("[AdsManager MOCK] load_banner (top=%s)" % on_top)
		_is_banner_loaded = true
		banner_loaded.emit()

func ensure_banner_visible(on_top: bool = false) -> void:
	if is_ads_removed():
		hide_banner()
		return
	_banner_requested_visible = true
	if not _is_banner_loaded:
		load_banner(on_top)
	show_banner()

func show_banner() -> void:
	if is_ads_removed():
		return
	_banner_requested_visible = true
	_is_banner_visible = true
	if is_plugin_available and _plugin:
		_plugin.showBanner()
	else:
		print("[AdsManager MOCK] show_banner")
	banner_visibility_changed.emit(true, get_banner_height_px())

func hide_banner() -> void:
	_banner_requested_visible = false
	_is_banner_visible = false
	if is_plugin_available and _plugin:
		_plugin.hideBanner()
	else:
		print("[AdsManager MOCK] hide_banner")
	banner_visibility_changed.emit(false, 0)

func _on_native_banner_loaded() -> void:
	_banner_retry_count = 0
	_banner_retry_scheduled = false
	_is_banner_loaded = true
	if is_ads_removed() or not _banner_requested_visible:
		if is_plugin_available and _plugin:
			_plugin.hideBanner()
		_is_banner_visible = false
	else:
		if is_plugin_available and _plugin:
			_plugin.showBanner()
		_is_banner_visible = true
		banner_visibility_changed.emit(true, get_banner_height_px())
	banner_loaded.emit()

func _on_native_banner_failed(err_code: int) -> void:
	_is_banner_loaded = false
	_is_banner_visible = false
	banner_visibility_changed.emit(false, 0)
	banner_failed.emit(err_code)
	_schedule_banner_retry()

func _schedule_banner_retry() -> void:
	if not is_plugin_available or is_ads_removed() or not is_inside_tree():
		return
	if _banner_retry_scheduled or _banner_retry_count >= RETRY_DELAYS_SEC.size():
		return
	var delay := RETRY_DELAYS_SEC[_banner_retry_count]
	_banner_retry_count += 1
	_banner_retry_scheduled = true
	get_tree().create_timer(delay).timeout.connect(func():
		_banner_retry_scheduled = false
		if is_inside_tree() and not is_ads_removed() and not _is_banner_loaded and is_online():
			load_banner(false)
	)

# ==============================================================================
#                            INTERSTITIAL ADS
# ==============================================================================

func load_interstitial() -> void:
	if is_ads_removed():
		return
	if is_plugin_available and _plugin:
		if not is_online():
			return
		_plugin.loadInterstitial(get_interstitial_ad_unit_id())
	else:
		print("[AdsManager MOCK] load_interstitial")
		interstitial_loaded.emit()

func is_interstitial_ready() -> bool:
	if is_ads_removed():
		return false
	if is_plugin_available and _plugin:
		return _plugin.isInterstitialLoaded()
	return true

func show_interstitial() -> void:
	if is_ads_removed():
		interstitial_closed.emit()
		return
	if is_plugin_available and _plugin:
		if _plugin.isInterstitialLoaded():
			_plugin.showInterstitial()
		else:
			print("[AdsManager] Interstitial requested but not loaded yet")
			interstitial_closed.emit()
			load_interstitial()
	else:
		print("[AdsManager MOCK] show_interstitial completed")
		interstitial_closed.emit()

func record_level_cleared_for_ads() -> void:
	if is_ads_removed():
		return
	levels_cleared_since_last_ad += 1
	if levels_cleared_since_last_ad >= INTERSTITIAL_FREQUENCY:
		levels_cleared_since_last_ad = 0
		show_interstitial()

func _on_native_interstitial_loaded() -> void:
	_interstitial_retry_count = 0
	_interstitial_retry_scheduled = false
	interstitial_loaded.emit()

func _on_native_interstitial_failed(err_code: int) -> void:
	interstitial_failed.emit(err_code)
	_schedule_interstitial_retry()

func _schedule_interstitial_retry() -> void:
	if not is_plugin_available or is_ads_removed() or not is_inside_tree():
		return
	if _interstitial_retry_scheduled or _interstitial_retry_count >= RETRY_DELAYS_SEC.size():
		return
	var delay := RETRY_DELAYS_SEC[_interstitial_retry_count]
	_interstitial_retry_count += 1
	_interstitial_retry_scheduled = true
	get_tree().create_timer(delay).timeout.connect(func():
		_interstitial_retry_scheduled = false
		if is_inside_tree() and not is_ads_removed() and is_online():
			load_interstitial()
	)

func _on_native_interstitial_dismissed() -> void:
	interstitial_closed.emit()
	load_interstitial() # Preload next interstitial

# ==============================================================================
#                             REWARDED ADS
# ==============================================================================

func load_rewarded() -> void:
	if is_plugin_available and _plugin:
		if not is_online():
			return
		_plugin.loadRewarded(get_rewarded_ad_unit_id())
	else:
		print("[AdsManager MOCK] load_rewarded")
		rewarded_loaded.emit()

func is_rewarded_ready() -> bool:
	if not is_online():
		return false
	if is_plugin_available and _plugin:
		return _plugin.isRewardedLoaded()
	return true

## Shows a rewarded video ad for hints (+3 hints).
## Fixes offline/no-fill loophole: NEVER grants free rewards when offline or when no native ad is loaded!
func show_rewarded_for_hints(reward_callback: Callable = Callable(), unavailable_callback: Callable = Callable()) -> void:
	show_rewarded_ad("Hints", 3, reward_callback, unavailable_callback)

## Generalized rewarded video ad entry point (Hints, Shuffles, Theme Unlocks).
func show_rewarded_ad(reward_type: String, amount: int, reward_callback: Callable = Callable(), unavailable_callback: Callable = Callable()) -> void:
	# Strictly require internet connection before granting rewarded video bonuses
	if not is_online():
		print("[AdsManager] Rewarded ad blocked: device is offline")
		rewarded_unavailable.emit("offline")
		if unavailable_callback.is_valid():
			unavailable_callback.call("offline")
		return

	_pending_reward_callback = reward_callback
	_pending_reward_type = reward_type
	_pending_reward_amount = amount

	if is_plugin_available and _plugin:
		if _plugin.isRewardedLoaded():
			_plugin.showRewarded()
		else:
			print("[AdsManager] Rewarded ad not loaded yet, requesting reload (no free fallback)...")
			_pending_reward_callback = Callable()
			load_rewarded()
			rewarded_unavailable.emit("loading")
			if unavailable_callback.is_valid():
				unavailable_callback.call("loading")
	else:
		print("[AdsManager MOCK] Simulating rewarded video ad completion...")
		_on_native_rewarded_earned(reward_type, amount)
		_on_native_rewarded_dismissed()

func _on_native_rewarded_loaded() -> void:
	_rewarded_retry_count = 0
	_rewarded_retry_scheduled = false
	rewarded_loaded.emit()

func _on_native_rewarded_failed(err_code: int) -> void:
	rewarded_failed.emit(err_code)
	_schedule_rewarded_retry()

func _schedule_rewarded_retry() -> void:
	if not is_plugin_available or not is_inside_tree():
		return
	if _rewarded_retry_scheduled or _rewarded_retry_count >= RETRY_DELAYS_SEC.size():
		return
	var delay := RETRY_DELAYS_SEC[_rewarded_retry_count]
	_rewarded_retry_count += 1
	_rewarded_retry_scheduled = true
	get_tree().create_timer(delay).timeout.connect(func():
		_rewarded_retry_scheduled = false
		if is_inside_tree() and is_online() and not is_rewarded_ready():
			load_rewarded()
	)

func _on_native_rewarded_earned(reward_type: String, amount: int) -> void:
	var final_type = _pending_reward_type if not _pending_reward_type.is_empty() else reward_type
	var final_amount = _pending_reward_amount if _pending_reward_amount > 0 else amount
	print("[AdsManager] Reward granted: %d %s" % [final_amount, final_type])
	rewarded_earned.emit(final_type, final_amount)
	if _pending_reward_callback.is_valid():
		_pending_reward_callback.call(final_type, final_amount)
		_pending_reward_callback = Callable()

func _on_native_rewarded_dismissed() -> void:
	rewarded_closed.emit()
	load_rewarded() # Preload next rewarded video
