extends SceneTree

## Captures all 6 crisp 1920x1080 Play Store & website screenshots for Zen Mahjong v1.3.0
## (Imperial Jade & Lacquer Edition) while preserving the user's real local save file.

func _init():
	print("Starting v1.3.0 Imperial Jade store screenshot capture pipeline...")
	DirAccess.make_dir_recursive_absolute("res://store_assets/")
	_run_pipeline.call_deferred()

func _ensure_autoloads() -> void:
	for pair in [
		["SaveManager", "res://scripts/save/save_manager.gd"],
		["LocalizationManager", "res://scripts/core/localization_manager.gd"],
		["AudioManager", "res://scripts/audio/audio_manager.gd"],
		["GameManager", "res://scripts/core/game_manager.gd"],
		["AdsManager", "res://scripts/ads/ads_manager.gd"],
		["PlatformManager", "res://scripts/core/platform_manager.gd"],
		["ResponsiveLayoutManager", "res://scripts/core/responsive_layout_manager.gd"]
	]:
		if not root.has_node(pair[0]):
			var n = load(pair[1]).new()
			n.name = pair[0]
			root.add_child(n)

func _run_pipeline():
	# Backup real user save before setting showcase state
	var save_path := "user://zen_mahjong_save.json"
	var had_orig := FileAccess.file_exists(save_path)
	var orig_bytes := FileAccess.get_file_as_bytes(save_path) if had_orig else PackedByteArray()

	_ensure_autoloads()
	var sm = root.get_node("SaveManager")
	sm.set_setting("sfx_muted", true)
	sm.set_setting("music_muted", true)
	sm.set_setting("reduced_motion", false)
	sm.set_setting("large_tiles_mode", true)

	# Polished realistic showcase profile
	sm.progress["player_name"] = "Zen Master"
	sm.progress["max_unlocked_level"] = 24
	sm.progress["daily_streak"] = 14
	sm.progress["zen_petals"] = 480
	sm.progress["loyalty_tier_index"] = 3
	sm.progress["hints_remaining"] = 12
	sm.progress["selected_theme"] = "jade"
	sm.progress["tutorial_completed"] = true
	sm.progress["completed_levels"] = {}
	for i in range(1, 24):
		sm.progress["completed_levels"][str(i)] = {
			"stars": 3 if i % 4 != 0 else 2,
			"best_time": 62.0 + float(i) * 3.5,
			"best_moves": 18 + i
		}
	sm.progress["daily_completed_dates"] = [
		"2026-12-01", "2026-12-02", "2026-12-03", "2026-12-05",
		"2026-12-07", "2026-12-09", "2026-12-11", "2026-12-14",
		"2026-12-16", "2026-12-18", "2026-12-20", "2026-12-22",
		"2026-12-25", "2026-12-27"
	]

	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	await _wait_frames(8)

	# 1. Main Menu (Floating 4-icon Imperial Capsule + Phoenix Crest + Lantern Glows)
	print("Capturing 1: Main Menu...")
	var scn1 = load("res://scenes/menus/main_menu.tscn").instantiate()
	root.add_child(scn1)
	await _wait_frames(32)
	_save_viewport("res://store_assets/screenshot_1_main_menu.png")

	# 5. Profile Modal (over Imperial Courtyard + Backdrop)
	print("Capturing 5: Profile Modal...")
	scn1._on_profile_pressed()
	await _wait_frames(22)
	_save_viewport("res://store_assets/screenshot_5_profile_modal.png")

	# 6. 7-Day Streak & Monthly Trophy Calendar Modal (auto-closes Profile!)
	print("Capturing 6: Streak & Daily Calendar Modal...")
	scn1._on_streak_pressed()
	await _wait_frames(22)
	_save_viewport("res://store_assets/screenshot_6_streak_journey.png")
	root.remove_child(scn1)
	scn1.free()
	await _wait_frames(6)

	# 2. Level Select (200 Levels across 8 Imperial Tiers)
	print("Capturing 2: Level Select...")
	var scn2 = load("res://scenes/menus/level_select.tscn").instantiate()
	root.add_child(scn2)
	await _wait_frames(20)
	_save_viewport("res://store_assets/screenshot_2_level_select.png")
	root.remove_child(scn2)
	scn2.free()
	await _wait_frames(6)

	# 3. Gameplay (Classic Turtle + Crisp Calligraphy + Live Match Energy Arc & Combo VFX!)
	print("Capturing 3: Gameplay...")
	var scn3 = load("res://scenes/gameplay/gameplay.tscn").instantiate()
	root.add_child(scn3)
	scn3.start_level(10)
	if scn3.toast_panel:
		scn3.toast_panel.hide()
	await _wait_frames(18)
	var bv = scn3.get_node("BoardContainer/BoardView")
	var p1 = bv.find_hint_pair()
	if p1.size() == 2:
		bv._on_tile_clicked(p1[0])
		bv._on_tile_clicked(p1[1])
	await _wait_frames(3)
	var p2 = bv.find_hint_pair()
	if p2.size() == 2:
		bv._on_tile_clicked(p2[0])
		bv._on_tile_clicked(p2[1])
	await _wait_frames(4)
	bv.request_hint()
	await _wait_frames(3)
	_save_viewport("res://store_assets/screenshot_3_gameplay.png")

	# 4. Victory Modal (Imperial Lacquer Frame + Golden Celebration)
	print("Capturing 4: Victory Modal...")
	scn3.elapsed_time = 94.0
	scn3.moves_count = 71
	scn3._on_board_cleared()
	await _wait_frames(25)
	_save_viewport("res://store_assets/screenshot_4_victory.png")
	root.remove_child(scn3)
	scn3.free()
	await _wait_frames(6)

	# Restore user's real save cleanly
	if had_orig:
		var rf := FileAccess.open(save_path, FileAccess.WRITE)
		if rf:
			rf.store_buffer(orig_bytes)
			rf.close()
	elif FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("ALL 6 IMPERIAL JADE STORE SCREENSHOTS CAPTURED!")
	quit(0)

func _wait_frames(count: int):
	for _i in range(count):
		await process_frame

func _save_viewport(path: String):
	var vp = root.get_viewport()
	var img = vp.get_texture().get_image()
	if img:
		img.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
		var err = img.save_png(path)
		print("  -> Saved %s (Result: %d, Size: %dx%d)" % [path, err, img.get_width(), img.get_height()])
	else:
		push_error("Failed to get viewport image!")
