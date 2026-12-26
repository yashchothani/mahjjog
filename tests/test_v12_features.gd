class_name TestV12Features
extends RefCounted

## Automated test suite for Zen Mahjong v1.2.0:
##  Suite 23: All 200 Levels (including Extra Hard Tiers 81-200) 100% Solvability & Architecture
##  Suite 24: Phone Portrait/Landscape & Tablet Responsive Scaling, Pinch-to-Zoom & Blocked-Tile Cue
##  Suite 25: Zen Petals Loyalty Program, Pure Gold Seals, Post-Level Pulse & Retention Metrics
##  Suite 26: In-Game Customer Query & Feature Request Form Validation & Payload

const BoardLayout = preload("res://scripts/board/board_layout.gd")
const BoardGenerator = preload("res://scripts/board/board_generator.gd")
const BoardView = preload("res://scripts/board/board_view.gd")
const ResponsiveLayoutManager = preload("res://scripts/core/responsive_layout_manager.gd")
const FeedbackModalScene = preload("res://scenes/dialogs/feedback_modal.tscn")
const LevelSelectScene = preload("res://scenes/menus/level_select.tscn")

static func run_tests(tree: SceneTree) -> void:
	print("====================================================")
	print("    TESTING v1.2.0: 200 LEVELS, MOBILE & RETENTION  ")
	print("====================================================")

	var sm = tree.root.get_node("SaveManager")
	var rlm = tree.root.get_node_or_null("ResponsiveLayoutManager")
	assert(rlm != null, "ResponsiveLayoutManager autoload must exist")

	# --- SUITE 23: ALL 200 LEVELS SOLVABILITY & EXTRA HARD DEPTH ---
	print("[v1.2 - 1] Verifying ALL 200 levels (1-200) solvability & Extra Hard layers...")
	for lvl in range(1, 201):
		var layout = BoardLayout.get_layout_by_id(lvl)
		assert(layout != null, "Layout %d must exist" % lvl)
		assert(layout.positions.size() >= 24, "Level %d must have >= 24 tiles" % lvl)
		assert(layout.positions.size() % 2 == 0, "Level %d must have EVEN tile count (got %d)" % [lvl, layout.positions.size()])
		if lvl >= 81:
			assert(BoardLayout.is_extra_hard_level(lvl), "Level %d must be flagged Extra Hard" % lvl)
			assert(layout.positions.size() >= 116, "Extra Hard Level %d must have >= 116 tiles (got %d)" % [lvl, layout.positions.size()])
			assert(BoardLayout.get_max_layer_count(layout) >= 5, "Extra Hard Level %d must have >= 5 layers" % lvl)
		if lvl >= 171:
			assert(layout.tier == "Sovereign", "Level %d must be Sovereign tier" % lvl)
			assert(layout.positions.size() == 144, "Sovereign Level %d must have full 144 tiles (got %d)" % [lvl, layout.positions.size()])
		var gen = BoardGenerator.generate_level(lvl)
		assert(gen.success, "Level %d generation must succeed" % lvl)
		assert(BoardGenerator.solver_can_solve(gen.tile_map), "Level %d must be 100%% solvable!" % lvl)
	print("  -> ALL 200 levels (Novice -> Sovereign 144) verified 100% mathematically solvable!")

	# --- SUITE 24: MOBILE PHONE + TABLET RESPONSIVE SCALING & PINCH ZOOM ---
	print("[v1.2 - 2] Testing Phone Portrait, Phone Landscape & Tablet responsive scaling...")
	# Modern 6.3" Phone Portrait (1080x2400 @ 420dpi): logical width must be comfortable (~460dp, NOT 1280!)
	var phone_p = ResponsiveLayoutManager.compute_scale_plan(Vector2i(1080, 2400), true, false)
	assert(phone_p["profile"] == ResponsiveLayoutManager.PROFILE_PHONE_PORTRAIT, "Must classify as phone_portrait")
	assert(phone_p["logical_size"].x >= 420.0 and phone_p["logical_size"].x <= 520.0,
		"Phone portrait logical width must be readable ~460dp (got %.1f)" % phone_p["logical_size"].x)
	assert(phone_p["scale_factor"] >= 2.2, "Phone portrait must upscale UI instead of shrinking tiny")

	# Modern Phone Landscape (2400x1080): logical height ~460dp (1.5x larger than raw 720p)
	var phone_l = ResponsiveLayoutManager.compute_scale_plan(Vector2i(2400, 1080), true, false)
	assert(phone_l["profile"] == ResponsiveLayoutManager.PROFILE_PHONE_LANDSCAPE, "Must classify as phone_landscape")
	assert(phone_l["logical_size"].y >= 440.0 and phone_l["logical_size"].y <= 520.0,
		"Phone landscape logical height must be readable ~460dp (got %.1f)" % phone_l["logical_size"].y)

	# 10.5" Tablet Portrait (1600x2560) & Landscape (2560x1600)
	var tab_p = ResponsiveLayoutManager.compute_scale_plan(Vector2i(1600, 2560), true, true)
	assert(tab_p["profile"] == ResponsiveLayoutManager.PROFILE_TABLET_PORTRAIT, "Must classify as tablet_portrait")
	assert(tab_p["logical_size"].x >= 700.0 and tab_p["logical_size"].x <= 820.0, "Tablet portrait logical width ~740dp")

	var tab_l = ResponsiveLayoutManager.compute_scale_plan(Vector2i(2560, 1600), true, true)
	assert(tab_l["profile"] == ResponsiveLayoutManager.PROFILE_TABLET_LANDSCAPE, "Must classify as tablet_landscape")
	assert(tab_l["logical_size"].y >= 680.0 and tab_l["logical_size"].y <= 760.0, "Tablet landscape logical height ~700dp")

	# Verify LevelSelect adapts columns dynamically on Phone Portrait vs Tablet Landscape
	rlm.set_test_device_metrics(Vector2i(1080, 2400), 420, Rect2i(0, 96, 1080, 2240))
	var ls_phone = LevelSelectScene.instantiate()
	tree.root.add_child(ls_phone)
	assert(ls_phone.grid_container.columns == 2, "Phone portrait LevelSelect must use 2 columns (got %d)" % ls_phone.grid_container.columns)
	assert(ls_phone.grid_container.get_child_count() == 200, "LevelSelect All filter must render all 200 levels")
	ls_phone._set_tier_filter("sovereign")
	assert(ls_phone.grid_container.get_child_count() == 30, "Sovereign tier (171-200) must have 30 Extra Hard levels")
	tree.root.remove_child(ls_phone)
	ls_phone.free()

	rlm.set_test_device_metrics(Vector2i(2560, 1600), 280)
	var ls_tab = LevelSelectScene.instantiate()
	tree.root.add_child(ls_tab)
	assert(ls_tab.grid_container.columns == 5, "Tablet landscape LevelSelect must use 5 columns (got %d)" % ls_tab.grid_container.columns)
	tree.root.remove_child(ls_tab)
	ls_tab.free()
	rlm.clear_test_device_metrics()

	# Verify BoardView Pinch-to-Zoom & Blocked-Tile Visual Cue
	var bv = BoardView.new()
	tree.root.add_child(bv)
	bv.size = Vector2(460, 740) # Phone Portrait playfield
	bv.setup_level(171) # 144-tile Sovereign board on Phone Portrait!
	assert(bv.active_tiles.size() == 144, "Sovereign level 171 must spawn all 144 tiles")
	bv.set_user_zoom(1.75)
	assert(absf(bv.user_zoom - 1.75) < 0.01, "Pinch zoom must set user_zoom to 1.75")
	bv.reset_user_zoom()
	assert(absf(bv.user_zoom - 1.0) < 0.01, "Reset zoom must restore 1.0")
	var blocked_state = {"reason": ""}
	bv.blocked_tile_tapped.connect(func(r): blocked_state["reason"] = r)
	for t in bv.active_tiles.values():
		if not t.is_free:
			bv._on_tile_clicked(t)
			break
	assert(not blocked_state["reason"].is_empty(), "Tapping a blocked tile must emit a clear helper reason")
	bv.clear_board()
	tree.root.remove_child(bv)
	bv.free()
	print("  -> Phone Portrait (~460dp), Phone Landscape, Tablet, Pinch-Zoom & Blocked Cue verified!")

	# --- SUITE 25: ZEN PETALS LOYALTY, PURE GOLD SEALS & RETENTION METRICS ---
	print("[v1.2 - 3] Testing Zen Petals Loyalty Program, Pure Gold Seals & Journey Stats...")
	var orig_petals = sm.progress.get("zen_petals", 0)
	var orig_tier = sm.progress.get("loyalty_tier_index", 0)
	var orig_seals = sm.progress.get("pure_seal_levels", []).duplicate()
	sm.progress["zen_petals"] = 0
	sm.progress["loyalty_tier_index"] = 0
	sm.progress["pure_seal_levels"] = []
	sm.progress["unlocked_themes"] = ["jade"]

	var tier0 = sm.get_loyalty_info()
	assert(tier0["tier_id"] == "seedling", "0 petals must start at Zen Seedling")
	var up1 = sm.award_zen_petals(160, "test_loyalty")
	assert(up1["tier_id"] == "jade_master", "160 petals must reach Jade Patron tier")
	assert(sm.is_theme_unlocked("crimson_imperial"), "Jade Patron tier must unlock Crimson Imperial theme!")

	sm.record_level_completion(85, 180.0, 62, 3, false) # Extra Hard cleared without hints!
	assert(sm.has_pure_seal(85), "Clearing Extra Hard Level 85 without hints must award Pure Gold Seal")
	var js = sm.get_journey_stats()
	assert(js["pure_seals"] >= 1 and js["extra_hard_cleared"] >= 1, "Journey stats must reflect Extra Hard clears & Pure Seals")

	# Restore clean test baseline
	sm.progress["zen_petals"] = orig_petals
	sm.progress["loyalty_tier_index"] = orig_tier
	sm.progress["pure_seal_levels"] = orig_seals
	sm.save_data()
	print("  -> Zen Petals Loyalty Tiers, Pure Gold Seals & Journey Stats verified!")

	# --- SUITE 26: IN-GAME CUSTOMER QUERY FORM ---
	print("[v1.2 - 4] Testing In-Game Customer Query Form validation & payload...")
	var fb = FeedbackModalScene.instantiate()
	tree.root.add_child(fb)
	fb.dry_run_mode = true
	fb.open_with_preset(0, "Hi")
	var bad = fb.validate_form()
	assert(bad["ok"] == false, "Query under 5 chars must fail validation")

	var submit_capture = {"ok": false, "payload": {}}
	fb.query_submitted.connect(func(p, ok): submit_capture["payload"] = p; submit_capture["ok"] = ok)
	fb.contact_input.text = "player@example.com"
	fb.message_input.text = "Please add a winter bamboo tile theme and dark wood table!"
	fb._on_submit_pressed()
	assert(submit_capture["ok"] == true, "Valid query in dry_run_mode must succeed")
	assert(submit_capture["payload"].get("category") == "Feature Request", "Payload must include selected category")
	assert(submit_capture["payload"].get("source") == "android_app", "Payload must tag source as android_app")
	tree.root.remove_child(fb)
	fb.free()
	print("  -> Customer Query Form validation, payload & submission verified!")

	print("====================================================")
	print("   ALL v1.2.0 FEATURES & 200 LEVELS PASSED 100%!    ")
	print("====================================================")
