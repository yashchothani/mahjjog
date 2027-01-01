extends Control

## Controller for the Concept 2 "Imperial Jade & Lacquer" Main Menu.
## Manages sculpted phoenix crest idle motion, gold-sheen hero CTA, ornate featured cards,
## curved 5-icon Imperial Dock, top HUD status pills, living courtyard VFX, and responsive scaling.

const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")

@onready var background_rect: TextureRect = $Background
@onready var overlay_vignette: ColorRect = $OverlayVignette
@onready var top_bar: HBoxContainer = get_node_or_null("TopBar") as HBoxContainer
@onready var profile_widget_btn: Button = get_node_or_null("TopBar/ProfileWidgetBtn") as Button
@onready var streak_widget_btn: Button = get_node_or_null("TopBar/StreakWidgetBtn") as Button
@onready var petals_widget_btn: Button = get_node_or_null("TopBar/PetalsWidgetBtn") as Button
@onready var support_widget_btn: Button = get_node_or_null("TopBar/SupportWidgetBtn") as Button

@onready var center_container: CenterContainer = get_node_or_null("CenterContainer") as CenterContainer
@onready var main_vbox: VBoxContainer = get_node_or_null("CenterContainer/VBox") as VBoxContainer
@onready var logo_crest: TextureRect = get_node_or_null("CenterContainer/VBox/CrestWrap/LogoCrest") as TextureRect
@onready var loyalty_label: Label = get_node_or_null("CenterContainer/VBox/RankRibbon/LoyaltyLabel") as Label
@onready var menu_buttons: VBoxContainer = get_node_or_null("CenterContainer/VBox/MenuButtons") as VBoxContainer
@onready var continue_btn: Button = $CenterContainer/VBox/MenuButtons/ContinueBtn
@onready var featured_cards: HBoxContainer = get_node_or_null("CenterContainer/VBox/MenuButtons/FeaturedCards") as HBoxContainer
@onready var level_select_btn: Button = $CenterContainer/VBox/MenuButtons/FeaturedCards/LevelSelectBtn
@onready var daily_btn: Button = $CenterContainer/VBox/MenuButtons/FeaturedCards/DailyBtn
@onready var themes_btn: Button = $CenterContainer/VBox/MenuButtons/FeaturedCards/ThemesBtn

@onready var bottom_dock_wrap: CenterContainer = get_node_or_null("BottomDockWrap") as CenterContainer
@onready var dock_hbox: HBoxContainer = get_node_or_null("BottomDockWrap/BottomDock/DockHBox") as HBoxContainer
@onready var tutorial_btn: Button = $BottomDockWrap/BottomDock/DockHBox/TutorialBtn
@onready var dock_profile_btn: Button = get_node_or_null("BottomDockWrap/BottomDock/DockHBox/DockProfileBtn") as Button
@onready var dock_support_btn: Button = get_node_or_null("BottomDockWrap/BottomDock/DockHBox/DockSupportBtn") as Button
@onready var settings_btn: Button = $BottomDockWrap/BottomDock/DockHBox/SettingsBtn
@onready var version_label: Label = $VersionLabel

@onready var modal_backdrop: ColorRect = get_node_or_null("Modals/ModalBackdrop") as ColorRect
@onready var tutorial_modal: PanelContainer = $Modals/TutorialModal
@onready var profile_modal: Control = get_node_or_null("Modals/ProfileModal") as Control
@onready var streak_modal: Control = get_node_or_null("Modals/StreakModal") as Control
@onready var theme_modal: Control = get_node_or_null("Modals/ThemeModal") as Control
@onready var feedback_modal: Control = get_node_or_null("Modals/FeedbackModal") as Control

var _cta_sheen_mat: ShaderMaterial = null
var _crest_bob_tween: Tween = null
var _banner_height_px: int = 0

func _get_autoload(autoload_name: String) -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node(autoload_name):
		return tree.root.get_node(autoload_name)
	return null

func _sm() -> Node:
	return _get_autoload("SaveManager")

func _gm() -> Node:
	return _get_autoload("GameManager")

func _am() -> Node:
	return _get_autoload("AudioManager")

func _ads() -> Node:
	return _get_autoload("AdsManager")

func _lm() -> Node:
	var node = _get_autoload("LocalizationManager")
	if node:
		return node
	var tree = Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		if tree.root.has_node("FallbackLocalizationManager"):
			return tree.root.get_node("FallbackLocalizationManager")
		var sc = load("res://scripts/core/localization_manager.gd")
		if sc:
			var inst = sc.new()
			inst.name = "FallbackLocalizationManager"
			tree.root.add_child(inst)
			return inst
	return null

func _get_tutorial_modal() -> PanelContainer:
	if tutorial_modal != null:
		return tutorial_modal
	return get_node_or_null("Modals/TutorialModal") as PanelContainer

func _ready() -> void:
	_apply_imperial_styling()

	if modal_backdrop:
		modal_backdrop.hide()
		if not modal_backdrop.gui_input.is_connected(_on_modal_backdrop_gui_input):
			modal_backdrop.gui_input.connect(_on_modal_backdrop_gui_input)

	var tut_modal = _get_tutorial_modal()
	if tut_modal:
		tut_modal.hide()
		if tut_modal.has_signal("closed"):
			if not tut_modal.closed.is_connected(_on_tutorial_close_pressed):
				tut_modal.closed.connect(_on_tutorial_close_pressed)

	if profile_modal:
		profile_modal.hide()
		if profile_modal.has_signal("profile_saved") and not profile_modal.profile_saved.is_connected(_update_ui_state):
			profile_modal.profile_saved.connect(_update_ui_state)
		if profile_modal.has_signal("closed") and not profile_modal.closed.is_connected(_on_any_modal_closed):
			profile_modal.closed.connect(_on_any_modal_closed)

	if streak_modal:
		streak_modal.hide()
		if streak_modal.has_signal("reward_claimed") and not streak_modal.reward_claimed.is_connected(_on_streak_reward_claimed):
			streak_modal.reward_claimed.connect(_on_streak_reward_claimed)
		if streak_modal.has_signal("closed") and not streak_modal.closed.is_connected(_on_any_modal_closed):
			streak_modal.closed.connect(_on_any_modal_closed)

	if theme_modal:
		theme_modal.hide()
		if theme_modal.has_signal("theme_selected") and not theme_modal.theme_selected.is_connected(_on_theme_changed_signal):
			theme_modal.theme_selected.connect(_on_theme_changed_signal)
		if theme_modal.has_signal("closed") and not theme_modal.closed.is_connected(_on_any_modal_closed):
			theme_modal.closed.connect(_on_any_modal_closed)

	if feedback_modal:
		feedback_modal.hide()
		if feedback_modal.has_signal("closed") and not feedback_modal.closed.is_connected(_on_any_modal_closed):
			feedback_modal.closed.connect(_on_any_modal_closed)

	_apply_active_theme()
	_apply_responsive_layout()
	_update_ui_state()
	_start_crest_float_animation()

	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and not rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.connect(_on_layout_changed)

	var am = _am()
	if am and am.has_method("play_menu_music"):
		am.play_menu_music()

	var ads = _ads()
	if ads:
		if ads.has_signal("banner_visibility_changed") and not ads.banner_visibility_changed.is_connected(_on_banner_visibility_changed):
			ads.banner_visibility_changed.connect(_on_banner_visibility_changed)
		if ads.has_method("ensure_banner_visible"):
			ads.ensure_banner_visible(false)
		if ads.is_plugin_available and ads.has_method("get_banner_height_px"):
			_banner_height_px = ads.get_banner_height_px()
			_apply_responsive_layout()

	var lm = _lm()
	if lm and lm.has_signal("language_changed"):
		if not lm.language_changed.is_connected(_on_language_changed_signal):
			lm.language_changed.connect(_on_language_changed_signal)

	var sm = _sm()
	if sm:
		if sm.has_signal("theme_changed") and not sm.theme_changed.is_connected(_on_theme_changed_signal):
			sm.theme_changed.connect(_on_theme_changed_signal)
		if sm.has_signal("settings_changed") and not sm.settings_changed.is_connected(_on_settings_changed):
			sm.settings_changed.connect(_on_settings_changed)

func _exit_tree() -> void:
	if _crest_bob_tween and _crest_bob_tween.is_valid():
		_crest_bob_tween.kill()
	_crest_bob_tween = null
	var lm = _lm()
	if lm and lm.has_signal("language_changed") and lm.language_changed.is_connected(_on_language_changed_signal):
		lm.language_changed.disconnect(_on_language_changed_signal)
	var sm = _sm()
	if sm:
		if sm.has_signal("theme_changed") and sm.theme_changed.is_connected(_on_theme_changed_signal):
			sm.theme_changed.disconnect(_on_theme_changed_signal)
		if sm.has_signal("settings_changed") and sm.settings_changed.is_connected(_on_settings_changed):
			sm.settings_changed.disconnect(_on_settings_changed)
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.disconnect(_on_layout_changed)
	var ads = _ads()
	if ads and ads.has_signal("banner_visibility_changed") and ads.banner_visibility_changed.is_connected(_on_banner_visibility_changed):
		ads.banner_visibility_changed.disconnect(_on_banner_visibility_changed)

func _on_banner_visibility_changed(vis: bool, height_px: int) -> void:
	var ads = _ads()
	if ads and ads.is_plugin_available:
		_banner_height_px = height_px if vis else 0
		_apply_responsive_layout()

func _apply_imperial_styling() -> void:
	ImperialUITheme.apply_imperial_theme(self)

	var sm = _sm()
	var reduced := bool(sm.get_setting("reduced_motion", false)) if sm else false

	# Top Bar Imperial Lacquer Pills
	for pill in [profile_widget_btn, streak_widget_btn, petals_widget_btn, support_widget_btn]:
		if pill:
			ImperialUITheme.style_button(pill, "pill")
			ImperialUITheme.attach_button_juice(pill, false)
	if profile_widget_btn:
		profile_widget_btn.add_theme_constant_override("icon_max_width", 34)
	if support_widget_btn:
		var sup_n = ImperialUITheme.make_lacquer_pill_style("normal", 23)
		sup_n.content_margin_left = 7.0
		sup_n.content_margin_right = 7.0
		sup_n.content_margin_top = 6.0
		sup_n.content_margin_bottom = 6.0
		var sup_h = ImperialUITheme.make_lacquer_pill_style("hover", 23)
		sup_h.content_margin_left = 7.0
		sup_h.content_margin_right = 7.0
		sup_h.content_margin_top = 6.0
		sup_h.content_margin_bottom = 6.0
		support_widget_btn.add_theme_stylebox_override("normal", sup_n)
		support_widget_btn.add_theme_stylebox_override("hover", sup_h)
		support_widget_btn.add_theme_stylebox_override("pressed", sup_n)
		support_widget_btn.add_theme_constant_override("icon_max_width", 30)

	# Hero 3D Emerald & Gold CTA with animated gold sheen shader
	if continue_btn:
		ImperialUITheme.style_button(continue_btn, "hero")
		_cta_sheen_mat = ImperialUITheme.make_gold_sheen_material(reduced)
		if _cta_sheen_mat:
			continue_btn.material = _cta_sheen_mat
		ImperialUITheme.attach_button_juice(continue_btn, true)

	# 3 Ornate Imperial Action Cards
	for card in [level_select_btn, daily_btn, themes_btn]:
		if card:
			ImperialUITheme.style_button(card, "card")
			ImperialUITheme.attach_button_juice(card, false)
			var lbl := card.get_node_or_null("CardVBox/Label") as Label
			if lbl:
				ImperialUITheme.apply_ui_font(lbl, 14, "bold")

	# Floating Imperial 4-Icon Capsule Bottom Dock
	for dock_btn in [tutorial_btn, dock_profile_btn, dock_support_btn, settings_btn]:
		if dock_btn:
			ImperialUITheme.style_button(dock_btn, "dock")
			ImperialUITheme.attach_button_juice(dock_btn, false)
			var dlbl := dock_btn.get_node_or_null("VBox/Label") as Label
			if dlbl:
				ImperialUITheme.apply_ui_font(dlbl, 11, "semibold")

	if loyalty_label:
		ImperialUITheme.apply_ui_font(loyalty_label, 13, "semibold")
	if version_label:
		ImperialUITheme.apply_ui_font(version_label, 11, "medium")

func _start_crest_float_animation() -> void:
	if _crest_bob_tween and _crest_bob_tween.is_valid():
		_crest_bob_tween.kill()
	_crest_bob_tween = null
	if not logo_crest or not is_inside_tree():
		return
	var sm = _sm()
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	var is_sw := ("swiftshader" in adapter) or ("llvmpipe" in adapter)
	var reduced := (bool(sm.get_setting("reduced_motion", false)) if sm else false) or is_sw
	logo_crest.position.y = 0.0
	if reduced:
		return
	_crest_bob_tween = create_tween().set_loops()
	_crest_bob_tween.tween_property(logo_crest, "position:y", -5.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_crest_bob_tween.tween_property(logo_crest, "position:y", 3.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_settings_changed() -> void:
	var sm = _sm()
	var reduced := bool(sm.get_setting("reduced_motion", false)) if sm else false
	if _cta_sheen_mat:
		_cta_sheen_mat.set_shader_parameter("reduced_motion", 1.0 if reduced else 0.0)
	_start_crest_float_animation()

func _on_layout_changed(_profile: String, _sz: Vector2, _insets: Dictionary) -> void:
	_apply_responsive_layout()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if modal_backdrop and modal_backdrop.visible:
			_close_all_modals()

func _apply_responsive_layout() -> void:
	var rlm = _get_autoload("ResponsiveLayoutManager")
	var vp_size = rlm.get_effective_viewport_size(self) if (rlm and rlm.has_method("get_effective_viewport_size")) else Vector2(1280, 720)
	var safe = rlm.safe_insets if rlm else {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	var compact_w = vp_size.x < 620.0
	var compact_h = vp_size.y < 540.0
	var top_pad = float(safe["top"])
	var bot_pad = float(safe["bottom"])

	if top_bar:
		top_bar.offset_top = 12.0 + top_pad
		top_bar.offset_bottom = top_bar.offset_top + 46.0
		top_bar.offset_left = 14.0 + float(safe["left"])
		top_bar.offset_right = -14.0 - float(safe["right"])
		top_bar.add_theme_constant_override("separation", 6 if compact_w else 10)

	var banner_logical: float = 0.0
	var ads = _ads()
	if ads and ads.has_method("get_banner_logical_height"):
		banner_logical = float(ads.get_banner_logical_height(self))
	var has_banner_compact: bool = compact_h and banner_logical > 10.0
	var bot_reserve: float = maxf(bot_pad, banner_logical) + (6.0 if has_banner_compact else (8.0 if compact_h else 14.0))

	if bottom_dock_wrap:
		bottom_dock_wrap.offset_bottom = -bot_reserve
		bottom_dock_wrap.offset_top = (-46.0 if has_banner_compact else (-54.0 if compact_h else -68.0)) - bot_reserve

	if center_container:
		center_container.offset_top = top_pad + (48.0 if has_banner_compact else (52.0 if compact_h else 62.0))
		center_container.offset_bottom = -(56.0 if has_banner_compact else (68.0 if compact_h else 86.0)) - bot_reserve

	if main_vbox:
		main_vbox.add_theme_constant_override("separation", 4 if has_banner_compact else (5 if compact_h else 14))

	if menu_buttons:
		menu_buttons.add_theme_constant_override("separation", 5 if has_banner_compact else (7 if compact_h else 14))

	if logo_crest:
		if has_banner_compact:
			logo_crest.custom_minimum_size = Vector2(184, 102)
		elif compact_h:
			logo_crest.custom_minimum_size = Vector2(226, 126)
		elif compact_w:
			var cw = clampf(vp_size.x - 36.0, 280.0, 420.0)
			logo_crest.custom_minimum_size = Vector2(cw, cw * 0.58)
		else:
			logo_crest.custom_minimum_size = Vector2(460, 256)

	if continue_btn:
		var cta_w = clampf(vp_size.x - 42.0, 280.0, 396.0) if compact_w else (280.0 if has_banner_compact else (296.0 if compact_h else 356.0))
		var cta_h = 38.0 if has_banner_compact else (44.0 if compact_h else 62.0)
		continue_btn.custom_minimum_size = Vector2(cta_w, cta_h)
		ImperialUITheme.apply_display_font(continue_btn, 19 if compact_w else (15 if has_banner_compact else (16 if compact_h else 22)), true)

	if featured_cards:
		featured_cards.add_theme_constant_override("separation", 10 if compact_w else 16)
		var card_w = clampf((vp_size.x - 52.0) / 3.0, 102.0, 134.0) if compact_w else (116.0 if has_banner_compact else (122.0 if compact_h else 148.0))
		var card_h = 60.0 if has_banner_compact else (72.0 if compact_h else (112.0 if compact_w else 118.0))
		var ic_sz = 26.0 if has_banner_compact else (34.0 if compact_h else (52.0 if compact_w else 58.0))
		for card in [level_select_btn, daily_btn, themes_btn]:
			if card:
				card.custom_minimum_size = Vector2(card_w, card_h)
				var ic := card.get_node_or_null("CardVBox/Icon") as TextureRect
				if ic:
					ic.custom_minimum_size = Vector2(ic_sz, ic_sz)
				var lbl := card.get_node_or_null("CardVBox/Label") as Label
				if lbl:
					ImperialUITheme.apply_ui_font(lbl, 13 if compact_w else (11 if has_banner_compact else (12 if compact_h else 14)), "bold")

	if dock_hbox:
		dock_hbox.add_theme_constant_override("separation", 12 if compact_w else 22)
		var dw = clampf((vp_size.x - 84.0) / 4.0, 68.0, 86.0) if compact_w else 80.0
		var dh = 38.0 if has_banner_compact else (42.0 if compact_h else 54.0)
		var dic = 22.0 if has_banner_compact else (26.0 if compact_h else 30.0)
		for db in [tutorial_btn, dock_profile_btn, dock_support_btn, settings_btn]:
			if db:
				db.custom_minimum_size = Vector2(dw, dh)
				var dib := db.get_node_or_null("VBox/Icon") as TextureRect
				if dib:
					dib.custom_minimum_size = Vector2(dic, dic)

	if version_label:
		version_label.visible = vp_size.x >= 780.0

func _on_streak_reward_claimed(_hints: int) -> void:
	_update_ui_state()

func _on_theme_changed_signal(_theme_id: String) -> void:
	_apply_active_theme()
	_update_ui_state()

func _apply_active_theme() -> void:
	var sm = _sm()
	if not sm or not sm.has_method("get_active_theme_def"):
		return
	var td = sm.get_active_theme_def()
	if background_rect:
		background_rect.modulate = td.get("bg_tint", Color(1, 1, 1, 1))
	if overlay_vignette:
		var vc: Color = td.get("vignette_color", Color(0.03, 0.08, 0.06, 0.14))
		# Keep courtyard bright & luminous while still honoring theme color shifts
		overlay_vignette.color = Color(vc.r, vc.g, vc.b, minf(vc.a, 0.24))

func _format_number(n: int) -> String:
	var s := str(n)
	if s.length() <= 3:
		return s
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return out

func _set_card_label(btn: Button, text_val: String) -> void:
	if not btn:
		return
	var lbl := btn.get_node_or_null("CardVBox/Label") as Label
	if lbl:
		lbl.text = text_val

func _set_dock_label(btn: Button, text_val: String) -> void:
	if not btn:
		return
	var lbl := btn.get_node_or_null("VBox/Label") as Label
	if lbl:
		lbl.text = text_val

func _update_ui_state() -> void:
	var sm = _sm()
	var lm = _lm()

	var max_lvl: int = int(sm.progress.get("max_unlocked_level", 1)) if sm else 1
	var streak: int = sm.get_daily_streak() if sm else 0
	var completed_cnt: int = sm.progress.get("completed_levels", {}).size() if sm else 0
	var petals: int = int(sm.progress.get("zen_petals", 0)) if sm else 0
	var tier_name: String = "Zen Seedling"
	if sm and sm.has_method("get_loyalty_info"):
		var li = sm.get_loyalty_info()
		petals = int(li["petals"])
		tier_name = str(li["tier_name"])

	# Top Bar Imperial Status Pills (Zero raw OS emojis!)
	if profile_widget_btn and sm:
		var p_name = sm.get_player_name()
		profile_widget_btn.text = "%s  •  LV. %d" % [p_name, max_lvl]

	if streak_widget_btn:
		streak_widget_btn.text = "%d" % streak

	if petals_widget_btn:
		petals_widget_btn.text = _format_number(petals)

	if loyalty_label:
		loyalty_label.text = "%s  •  %s Petals  •  %d/200 Cleared" % [tier_name, _format_number(petals), completed_cnt]

	if continue_btn:
		if max_lvl > 1:
			continue_btn.text = "CONTINUE LV. %d  ▶" % max_lvl
		else:
			continue_btn.text = "PLAY LEVEL 1  ▶"

	if lm:
		_set_card_label(level_select_btn, "200 Levels")
		_set_card_label(daily_btn, "Daily Crown")
		_set_card_label(themes_btn, lm.get_text("BTN_THEMES_SHORT", "Themes"))
		_set_dock_label(tutorial_btn, "Guide")
		_set_dock_label(dock_profile_btn, "Profile")
		_set_dock_label(dock_support_btn, "Support")
		_set_dock_label(settings_btn, "Settings")

	if version_label:
		version_label.text = "Zen Mahjong v1.3.1 • EmberByte Studios"

func _on_language_changed_signal(_new_code: String) -> void:
	_update_ui_state()

func _get_all_modals() -> Array[Control]:
	var list: Array[Control] = []
	for m in [_get_tutorial_modal(), profile_modal, streak_modal, theme_modal, feedback_modal]:
		if m != null and is_instance_valid(m):
			list.append(m)
	return list

func _close_all_modals() -> void:
	for m in _get_all_modals():
		m.hide()
	if modal_backdrop:
		modal_backdrop.hide()

func _open_modal(target: Control) -> void:
	if target == null:
		return
	for m in _get_all_modals():
		if m != target:
			m.hide()
	if modal_backdrop:
		modal_backdrop.show()
	target.show()
	target.modulate.a = 0.0
	var tw = create_tween()
	tw.tween_property(target, "modulate:a", 1.0, 0.22)

func _on_any_modal_closed() -> void:
	var any_visible := false
	for m in _get_all_modals():
		if m.visible:
			any_visible = true
			break
	if not any_visible and modal_backdrop:
		modal_backdrop.hide()

func _on_modal_backdrop_gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		var am = _am()
		if am: am.play_sfx("button_click")
		_close_all_modals()
		accept_event()

func _on_profile_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	if profile_modal:
		profile_modal.load_current_profile()
		_open_modal(profile_modal)

func _on_support_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	if feedback_modal:
		if feedback_modal.has_method("open_with_preset"):
			feedback_modal.open_with_preset(0, "")
		_open_modal(feedback_modal)

func _on_themes_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	if theme_modal:
		if theme_modal.has_method("refresh_themes_ui"):
			theme_modal.refresh_themes_ui()
		_open_modal(theme_modal)

func _on_streak_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	if streak_modal:
		streak_modal.refresh_streak_ui()
		_open_modal(streak_modal)

func _on_continue_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var sm = _sm()
	var target_lvl = sm.progress.get("max_unlocked_level", 1) if sm else 1
	var gm = _gm()
	if gm:
		gm.start_level(target_lvl)
	else:
		get_tree().change_scene_to_file("res://scenes/gameplay/gameplay.tscn")

func _on_level_select_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var gm = _gm()
	if gm:
		gm.open_level_select()
	else:
		get_tree().change_scene_to_file("res://scenes/menus/level_select.tscn")

func _on_daily_pressed() -> void:
	_on_streak_pressed()

func _on_settings_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var gm = _gm()
	if gm:
		gm.open_settings()
	else:
		get_tree().change_scene_to_file("res://scenes/settings/settings.tscn")

func _on_tutorial_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var modal = _get_tutorial_modal()
	if modal:
		_open_modal(modal)

func _on_tutorial_close_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var modal = _get_tutorial_modal()
	if modal:
		modal.hide()
	_on_any_modal_closed()
