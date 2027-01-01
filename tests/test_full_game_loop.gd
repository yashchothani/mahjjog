extends SceneTree

## Full End-to-End Game Loop Integration Debugger.
## Simulates a complete player session across Splash, Menu, Gameplay, Level Select, and Settings.

func _init() -> void:
	_run_standalone.call_deferred()

func _run_standalone() -> void:
	run_tests(self)
	await process_frame
	quit(0)

static func run_tests(tree: SceneTree) -> void:
	print("--- STARTING FULL E2E SESSION INTEGRATION TEST ---")
	
	# 1. Main Menu Initialization
	print("[STEP 1] Testing Main Menu Scene...")
	var menu_scene = load("res://scenes/menus/main_menu.tscn").instantiate()
	tree.root.add_child(menu_scene)
	menu_scene._ready()
	
	assert(menu_scene.has_node("AmbientVFX"), "Menu must have Imperial AmbientVFX layer")
	assert(menu_scene.has_node("CenterContainer/VBox/CrestWrap/LogoCrest"), "Menu must have sculpted Phoenix LogoCrest")
	assert(menu_scene.has_node("CenterContainer/VBox/MenuButtons/ContinueBtn"), "Menu must have Play button")
	assert(menu_scene.has_node("CenterContainer/VBox/MenuButtons/FeaturedCards/LevelSelectBtn"), "Menu must have Level Select card")
	assert(menu_scene.has_node("CenterContainer/VBox/MenuButtons/FeaturedCards/DailyBtn"), "Menu must have Daily Crown card")
	assert(menu_scene.has_node("CenterContainer/VBox/MenuButtons/FeaturedCards/ThemesBtn"), "Menu must have Themes card")
	assert(menu_scene.has_node("BottomDockWrap/BottomDock/DockHBox/SettingsBtn"), "Menu must have Settings dock button")
	assert(menu_scene.has_node("Modals/TutorialModal"), "Menu must have Tutorial modal")
	
	menu_scene._on_tutorial_pressed()
	assert(menu_scene.get_node("Modals/TutorialModal").visible == true, "Tutorial should be visible")
	assert(menu_scene.get_node("Modals/ModalBackdrop").visible == true, "Backdrop must show when modal opens")
	# Switching to Profile modal while Guide is open must close Guide automatically (no stacked modals!)
	menu_scene._on_profile_pressed()
	assert(menu_scene.get_node("Modals/TutorialModal").visible == false, "Guide modal must auto-close when Profile opens")
	assert(menu_scene.get_node("Modals/ProfileModal").visible == true, "Profile modal should be visible")
	menu_scene._close_all_modals()
	assert(menu_scene.get_node("Modals/ProfileModal").visible == false, "Profile modal should close")
	assert(menu_scene.get_node("Modals/ModalBackdrop").visible == false, "Backdrop should hide when all modals close")
	# Verify strict sequential level unlocking: Level 1 -> Level 2 -> Level 3
	var sm_prog = tree.root.get_node_or_null("SaveManager")
	if sm_prog:
		var prev_max = sm_prog.progress.get("max_unlocked_level", 1)
		sm_prog.progress["max_unlocked_level"] = 1
		assert(sm_prog.is_level_unlocked(1) == true and sm_prog.is_level_unlocked(2) == false, "Only Level 1 unlocked initially")
		sm_prog.record_level_completion(1, 45.0, 17, 3)
		assert(sm_prog.progress["max_unlocked_level"] == 2 and sm_prog.is_level_unlocked(2) == true and sm_prog.is_level_unlocked(3) == false, "Beating Level 1 must unlock ONLY Level 2")
		sm_prog.record_level_completion(2, 50.0, 17, 3)
		assert(sm_prog.progress["max_unlocked_level"] == 3 and sm_prog.is_level_unlocked(3) == true and sm_prog.is_level_unlocked(4) == false, "Beating Level 2 must unlock ONLY Level 3")
		sm_prog.record_level_completion(201, 90.0, 60, 3)
		assert(sm_prog.progress["max_unlocked_level"] == 3, "Endless level must NOT skip campaign levels")
		sm_prog.progress["max_unlocked_level"] = prev_max
	print("  -> Main Menu single-modal exclusivity & sequential 1->2->3 unlocking verified!")
	tree.root.remove_child(menu_scene)
	menu_scene.free()
	
	# 2. Level Select Screen
	print("[STEP 2] Testing Level Selection Scene...")
	var ls_scene = load("res://scenes/menus/level_select.tscn").instantiate()
	tree.root.add_child(ls_scene)
	ls_scene._ready()
	
	var grid = ls_scene.get_node("ScrollContainer/Center/VBox/GridContainer")
	assert(grid.get_child_count() == 200, "Level grid must have all 200 level buttons (found %d)" % grid.get_child_count())
	ls_scene._set_tier_filter("grandmaster")
	assert(grid.get_child_count() == 20, "Grandmaster tier must have 20 high-IQ buttons (found %d)" % grid.get_child_count())
	ls_scene._set_tier_filter("sovereign")
	assert(grid.get_child_count() == 30, "Sovereign Extra Hard tier must have 30 buttons (found %d)" % grid.get_child_count())
	ls_scene._set_tier_filter("all")
	assert(grid.get_child_count() == 200, "All filter must restore 200 level buttons")
	print("  -> Verified all 200 level buttons and Extra Hard tier filtering created!")
	tree.root.remove_child(ls_scene)
	ls_scene.free()
	
	# 3. Settings Screen
	print("[STEP 3] Testing Settings & Accessibility Scene...")
	var settings_scene = load("res://scenes/settings/settings.tscn").instantiate()
	tree.root.add_child(settings_scene)
	settings_scene._ready()
	
	var music_sl = settings_scene.music_slider
	var sfx_sl = settings_scene.sfx_slider
	var dim_chk = settings_scene.dim_check
	var lang_opt = settings_scene.language_option
	assert(lang_opt != null, "Settings must have LanguageOption")
	assert(lang_opt.item_count == 7, "LanguageOption must have 7 languages (found %d)" % lang_opt.item_count)
	settings_scene._on_language_selected(1) # Switch to zh
	settings_scene._on_language_selected(0) # Switch back to en
	settings_scene._on_music_slider_value_changed(0.5)
	settings_scene._on_sfx_slider_value_changed(0.7)
	settings_scene._on_dim_check_toggled(false)
	var sm_test = settings_scene._sm()
	if sm_test:
		sm_test.set_setting("sfx_muted", true)
		sm_test.set_setting("music_muted", true)
	print("  -> Settings slider, language option, and checkbox events tested!")
	tree.root.remove_child(settings_scene)
	settings_scene.free()
	
	# 4. Gameplay Scene & Board Interaction
	print("[STEP 4] Testing Gameplay Scene & Controls...")
	var gp_scene = load("res://scenes/gameplay/gameplay.tscn").instantiate()
	tree.root.add_child(gp_scene)
	gp_scene._ready()
	
	var bv = gp_scene.get_node("BoardContainer/BoardView")
	assert(bv != null, "Gameplay must have BoardView")
	
	# Pause / Resume / Tile Guide flow
	gp_scene._on_pause_pressed()
	assert(gp_scene.get_node("Modals/PauseModal").visible == true, "Pause modal should show")
	gp_scene._on_guide_pressed()
	assert(gp_scene.get_node("Modals/TutorialModal").visible == true, "In-game tutorial modal should show")
	gp_scene.get_node("Modals/TutorialModal").hide()
	gp_scene._on_resume_pressed()
	assert(gp_scene.get_node("Modals/PauseModal").visible == false, "Pause modal should hide on resume")
	
	# Hint / Undo / Restart (No shuffle button) + Duplicate Hint Waste Protection
	assert(gp_scene.get_node_or_null("BottomBar/HBox/ShuffleBtn") == null, "Shuffle button must not exist on BottomBar")
	var sm_hint = gp_scene._sm()
	if sm_hint:
		var saved_hints = int(sm_hint.progress.get("hints_remaining", 5))
		sm_hint.progress["hints_remaining"] = 5
		bv._clear_hints()
		gp_scene._on_hint_pressed()
		assert(bv.has_active_hint() == true, "First Hint tap must highlight a matching pair")
		assert(int(sm_hint.progress.get("hints_remaining", 0)) == 4, "First Hint tap must spend 1 hint")
		gp_scene._on_hint_pressed()
		assert(int(sm_hint.progress.get("hints_remaining", 0)) == 4, "Repeated Hint tap on active hint must NOT waste another hint!")
		sm_hint.progress["hints_remaining"] = saved_hints
	else:
		gp_scene._on_hint_pressed()
	gp_scene._on_undo_pressed()
	gp_scene._on_restart_pressed()
	print("  -> Gameplay HUD (Undo/Hint/Restart), tile guide modal, and in-game modal actions verified!")
	
	tree.root.remove_child(gp_scene)
	gp_scene.free()
	print("--- FULL E2E SESSION INTEGRATION TEST COMPLETED SUCCESSFULLY ---")
