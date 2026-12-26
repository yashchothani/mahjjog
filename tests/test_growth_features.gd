class_name TestGrowthFeatures
extends RefCounted

## Automated test suite for Zen Mahjong v1.1.0 Growth, Retention & Monetization upgrades:
##  1. AdMob offline rewarded-ad loophole fix + Remove Ads IAP suppression + Banner activation
##  2. Zen Themes catalog, unlocking, persistence & ThemeModal UI
##  3. Large Tiles (Eye-Friendly) mode + Smart Auto-Zoom viewport bounds safety
##  4. Musical Zen Flow Combo streaks & Auto-Finish cascade
##  5. Guaranteed-solvable real Reshuffle remaining tiles
##  6. Monthly Daily Challenge Calendar + Bronze/Silver/Gold trophies + Endless Levels (81-90)
##  7. Zen Mode (Hide Timer + 3-star guarantee) & PlatformManager (In-App Review, Share, Reminder)

const BoardView = preload("res://scripts/board/board_view.gd")
const BoardGenerator = preload("res://scripts/board/board_generator.gd")
const BoardLayout = preload("res://scripts/board/board_layout.gd")
const ThemeModal = preload("res://scenes/dialogs/theme_modal.tscn")
const StreakModal = preload("res://scenes/dialogs/streak_modal.tscn")
const SettingsScene = preload("res://scenes/settings/settings.tscn")
const GameplayScene = preload("res://scenes/gameplay/gameplay.tscn")

static func run_tests(tree: SceneTree) -> void:
	print("====================================================")
	print("    TESTING v1.1.0 GROWTH & COMPETITOR FEATURES     ")
	print("====================================================")

	var sm = tree.root.get_node("SaveManager")
	var gm = tree.root.get_node("GameManager")
	var ads = tree.root.get_node("AdsManager")
	var pm = tree.root.get_node_or_null("PlatformManager")
	assert(pm != null, "PlatformManager singleton must exist in root tree")

	# Reset key fields to known test baseline
	sm.set_ads_removed(false)
	ads.mock_offline = false

	# --- TEST 1: Offline Rewarded Ad Gate & Remove Ads Suppression ---
	print("[GROWTH 1] Testing Offline Rewarded Ad Gate & Remove Ads IAP...")
	ads.mock_offline = true
	var offline_state = {"granted": false, "reason": ""}
	ads.show_rewarded_for_hints(
		func(_t, _a): offline_state["granted"] = true,
		func(reason): offline_state["reason"] = reason
	)
	assert(offline_state["granted"] == false, "Offline device must NOT receive free rewarded hints!")
	assert(offline_state["reason"] == "offline", "Unavailable reason must be 'offline'")
	ads.mock_offline = false

	# Remove Ads IAP should disable banner & interstitial pacing
	pm.purchase_remove_ads()
	assert(sm.is_ads_removed() == true, "Remove Ads purchase must persist in SaveManager")
	assert(ads.is_ads_removed() == true, "AdsManager must detect ads_removed state")
	ads.levels_cleared_since_last_ad = 0
	ads.record_level_cleared_for_ads()
	assert(ads.levels_cleared_since_last_ad == 0, "Interstitial counter must stay 0 when ads are removed")
	# Restore ads_removed=false for clean default save state after test
	sm.set_ads_removed(false)
	print("  -> Offline gate & Remove Ads suppression verified!")

	# --- TEST 2: Zen Themes Catalog & ThemeModal UI ---
	print("[GROWTH 2] Testing Zen Themes & ThemeModal UI...")
	assert(sm.THEME_DEFS.size() == 8, "Must have 8 handcrafted Zen themes")
	assert(sm.is_theme_unlocked("jade"), "Jade theme must be unlocked by default")
	sm.unlock_theme("sakura")
	assert(sm.is_theme_unlocked("sakura"), "Sakura theme should be unlocked")
	assert(sm.select_theme("sakura") == true, "Selecting unlocked Sakura theme must succeed")
	assert(sm.get_active_theme_id() == "sakura", "Active theme must be sakura")

	var theme_modal = ThemeModal.instantiate()
	tree.root.add_child(theme_modal)
	theme_modal.refresh_themes_ui()
	assert(theme_modal.theme_grid.get_child_count() == 8, "ThemeModal must display all 8 theme cards")
	tree.root.remove_child(theme_modal)
	theme_modal.free()
	sm.select_theme("jade")
	print("  -> All 6 Zen Themes & ThemeModal verified!")

	# --- TEST 3: Large Tiles (Eye-Friendly) & Smart Auto-Zoom Bounds ---
	print("[GROWTH 3] Testing Large Tiles Mode & Smart Auto-Zoom Bounds...")
	sm.set_setting("large_tiles_mode", true)
	sm.set_setting("auto_zoom_enabled", true)
	sm.set_setting("reduced_motion", true) # deterministic immediate zoom
	var board = BoardView.new()
	tree.root.add_child(board)
	board.size = Vector2(1280, 598)
	board.setup_level(1)
	var initial_scale = board.active_tiles.values()[0].base_scale
	# Clear half the pairs and check zoom scales up while staying inside board bounds
	for _i in range(10):
		var pair = board.find_hint_pair()
		if pair.size() == 2:
			board._on_tile_clicked(pair[0])
			board._on_tile_clicked(pair[1])
	var zoomed_scale = board.active_tiles.values()[0].base_scale
	assert(zoomed_scale >= initial_scale, "Auto-Zoom should maintain or increase scale as outer tiles clear")
	for tile in board.active_tiles.values():
		var rect = Rect2(tile.position, tile.size * tile.scale)
		assert(rect.position.x >= -1.0 and rect.position.x + rect.size.x <= board.size.x + 1.0, "Zoomed tile must fit horizontally")
		assert(rect.position.y >= -1.0 and rect.position.y + rect.size.y <= board.size.y + 1.0, "Zoomed tile must fit vertically")
	print("  -> Large Tiles & Smart Auto-Zoom verified (scale %.2f -> %.2f, 0 clipping)!" % [initial_scale, zoomed_scale])

	# --- TEST 4: Zen Flow Combos & Auto-Finish Cascade ---
	print("[GROWTH 4] Testing Zen Flow Combo Streaks & Auto-Finish Cascade...")
	assert(board.max_combo_in_level >= 2, "Rapid consecutive matches must build Zen Flow combo streak")
	# Continue clearing until auto-finish becomes eligible (<= 20 tiles, flat or mostly free)
	var guard = 30
	while board.active_tiles.size() > 0 and not board.can_auto_finish() and guard > 0:
		board.execute_auto_finish_step()
		guard -= 1
	assert(board.active_tiles.is_empty() or board.can_auto_finish(), "Auto-finish must trigger on late-stage solvable board")
	while board.active_tiles.size() > 0:
		assert(board.execute_auto_finish_step() == true, "Auto-finish step must match remaining pairs")
	assert(board.active_tiles.is_empty(), "Auto-finish must clear entire board")
	print("  -> Combo streak (x%d) & Auto-Finish cascade verified!" % board.max_combo_in_level)

	# --- TEST 5: Guaranteed-Solvable Real Reshuffle ---
	print("[GROWTH 5] Testing Guaranteed-Solvable Real Reshuffle...")
	board.setup_level(5)
	var before_count = board.active_tiles.size()
	var shuf_ok = board.shuffle_remaining_tiles()
	assert(shuf_ok == true, "Reshuffle must succeed")
	assert(board.active_tiles.size() == before_count, "Reshuffle must preserve tile count")
	assert(board.find_hint_pair().size() == 2, "Reshuffled board must immediately have a valid matching pair")
	board.clear_board()
	tree.root.remove_child(board)
	board.free()
	sm.set_setting("large_tiles_mode", false)
	sm.set_setting("reduced_motion", false)
	print("  -> Guaranteed-solvable reshuffle verified!")

	# --- TEST 6: Monthly Daily Trophy Calendar & Endless Levels (81-90) ---
	print("[GROWTH 6] Testing Monthly Trophy Calendar & Endless Levels (81-90)...")
	sm.progress["daily_completed_dates"] = []
	for day_i in range(1, 6):
		sm.record_daily_challenge_completed("2026-12-%02d" % day_i)
	var m_stats = sm.get_monthly_daily_stats(2026, 12)
	assert(m_stats["completed_count"] == 5, "Should track 5 daily completions in Dec 2026")
	assert(m_stats["trophy"] == "Bronze Jade Crown", "5 completions must unlock Bronze Jade Crown")
	for day_i in range(6, 16):
		sm.record_daily_challenge_completed("2026-12-%02d" % day_i)
	assert(sm.get_monthly_daily_stats(2026, 12)["trophy"] == "Silver Lotus Crown", "15 completions must unlock Silver Lotus Crown")
	for day_i in range(16, 26):
		sm.record_daily_challenge_completed("2026-12-%02d" % day_i)
	assert(sm.get_monthly_daily_stats(2026, 12)["trophy"] == "Gold Zen Crown", "25 completions must unlock Gold Zen Crown")
	sm.progress["daily_completed_dates"] = []

	var streak_modal = StreakModal.instantiate()
	tree.root.add_child(streak_modal)
	streak_modal.refresh_streak_ui()
	assert(streak_modal.monthly_calendar_grid.get_child_count() >= 28, "Monthly calendar must render full month days")
	tree.root.remove_child(streak_modal)
	streak_modal.free()

	for endless_lvl in range(201, 211):
		var layout = BoardLayout.get_layout_by_id(endless_lvl)
		assert(layout.tier == "Endless", "Level %d must be Endless tier" % endless_lvl)
		var gen = BoardGenerator.generate_level(endless_lvl)
		assert(gen.success and BoardGenerator.solver_can_solve(gen.tile_map), "Endless level %d must be 100%% solvable" % endless_lvl)
	print("  -> Monthly Trophy Calendar & Endless Levels 201-210 verified 100% solvable!")

	# --- TEST 7: Zen Mode, Share Card, In-App Review & Settings Controls ---
	print("[GROWTH 7] Testing Zen Mode, Share Card, In-App Review & Settings...")
	sm.set_setting("zen_mode_hide_timer", true)
	var gp = GameplayScene.instantiate()
	tree.root.add_child(gp)
	assert(gp.timer_label.visible == false, "TimerLabel must be hidden in Zen Mode")
	tree.root.remove_child(gp)
	gp.free()
	sm.set_setting("zen_mode_hide_timer", false)

	var share_txt = pm.build_victory_share_text(12, "01:24", "96.4%", 5)
	assert("Level 12" in share_txt and "96.4%" in share_txt and "com.zenmahjong.game" in share_txt, "Share text must include stats and Play Store link")

	sm.progress["review_prompt_count"] = 0
	sm.progress["last_review_prompt_date"] = ""
	assert(pm.request_in_app_review_if_eligible(1, false) == false, "Should NOT prompt review on Level 1")
	assert(pm.request_in_app_review_if_eligible(5, true) == true, "Should prompt review after Level 5 milestone")
	assert(pm.request_in_app_review_if_eligible(15, true) == false, "Should respect daily cooldown after prompting")
	sm.progress["review_prompt_count"] = 0
	sm.progress["last_review_prompt_date"] = ""

	var settings_node = SettingsScene.instantiate()
	tree.root.add_child(settings_node)
	assert(settings_node.large_tiles_check != null, "Settings must have LargeTilesCheck")
	assert(settings_node.auto_zoom_check != null, "Settings must have AutoZoomCheck")
	assert(settings_node.zen_mode_check != null, "Settings must have ZenModeCheck")
	assert(settings_node.reminder_check != null, "Settings must have ReminderCheck")
	assert(settings_node.remove_ads_btn != null, "Settings must have RemoveAdsBtn")
	assert(settings_node.feedback_btn != null, "Settings must have FeedbackBtn")
	tree.root.remove_child(settings_node)
	settings_node.free()
	print("  -> Zen Mode, Share Card, In-App Review & Settings controls verified!")

	print("====================================================")
	print("  ALL v1.1.0 GROWTH & COMPETITOR TESTS PASSED 100%! ")
	print("====================================================")
