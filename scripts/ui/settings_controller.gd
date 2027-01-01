extends Control

## Controller for the Settings & Accessibility screen.
## Includes player profile quick access, audio/haptic toggles, Eye-Friendly Big Tiles,
## Smart Auto-Zoom, Zen Mode (Hide Timer), Daily Streak Reminder, Zen Themes,
## Remove Ads IAP + Restore, and Send Feedback support.

const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")

@onready var background_rect: TextureRect = $Background
@onready var title_label: Label = $CenterContainer/Panel/VBox/Header/Title
@onready var close_top_btn: Button = $CenterContainer/Panel/VBox/Header/CloseTopBtn

@onready var player_name_label: Label = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/ProfileCard/HBox/NameVBox/PlayerNameLabel
@onready var avatar_icon: Label = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/ProfileCard/HBox/AvatarCircle/AvatarIcon
@onready var edit_profile_btn: Button = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/ProfileCard/HBox/EditProfileBtn

@onready var music_toggle_btn: Button = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/QuickTogglesBox/MusicToggleBtn
@onready var sfx_toggle_btn: Button = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/QuickTogglesBox/SFXToggleBtn
@onready var haptic_toggle_btn: Button = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/QuickTogglesBox/HapticToggleBtn

@onready var music_label: Label = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AudioBox/MusicVBox/MusicLabel
@onready var music_slider: HSlider = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AudioBox/MusicVBox/MusicSlider
@onready var sfx_label: Label = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AudioBox/SFXVBox/SFXLabel
@onready var sfx_slider: HSlider = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AudioBox/SFXVBox/SFXSlider

@onready var language_label: Label = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/LanguageBox/LanguageLabel
@onready var language_option: OptionButton = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/LanguageBox/LanguageOption

@onready var dim_check: CheckBox = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/DimCheck
@onready var large_tiles_check: CheckBox = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/LargeTilesCheck") as CheckBox
@onready var auto_zoom_check: CheckBox = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/AutoZoomCheck") as CheckBox
@onready var zen_mode_check: CheckBox = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/ZenModeCheck") as CheckBox
@onready var haptic_check: CheckBox = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/HapticCheck
@onready var motion_check: CheckBox = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/MotionCheck
@onready var reminder_check: CheckBox = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/ReminderCheck") as CheckBox

@onready var themes_btn: Button = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/ActionRow/ThemesBtn") as Button
@onready var remove_ads_btn: Button = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/ActionRow/RemoveAdsBtn") as Button
@onready var restore_btn: Button = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/ActionRow/RestoreBtn") as Button
@onready var feedback_btn: Button = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/ActionRow/FeedbackBtn") as Button
@onready var status_label: Label = get_node_or_null("CenterContainer/Panel/VBox/StatusLabel") as Label

@onready var privacy_btn: Button = $CenterContainer/Panel/VBox/BodyScroll/BodyVBox/PrivacyBtn
@onready var back_btn: Button = $CenterContainer/Panel/VBox/BackBtn

@onready var modal_backdrop: ColorRect = get_node_or_null("Modals/ModalBackdrop") as ColorRect
@onready var profile_modal: Control = $Modals/ProfileModal
@onready var theme_modal: Control = get_node_or_null("Modals/ThemeModal") as Control
@onready var feedback_modal: Control = get_node_or_null("Modals/FeedbackModal") as Control
@onready var center_container: CenterContainer = get_node_or_null("CenterContainer") as CenterContainer
@onready var settings_panel: PanelContainer = get_node_or_null("CenterContainer/Panel") as PanelContainer
@onready var access_box: GridContainer = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox") as GridContainer
@onready var audio_box: GridContainer = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AudioBox") as GridContainer
@onready var action_row: GridContainer = get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/ActionRow") as GridContainer

var _languages_data: Array[Dictionary] = []
var _is_initializing: bool = true
var _banner_height_px: int = 0

func _apply_imperial_styling() -> void:
	ImperialUITheme.apply_imperial_theme(self)
	if settings_panel:
		settings_panel.add_theme_stylebox_override("panel", ImperialUITheme.make_modal_panel_style())
	if title_label:
		ImperialUITheme.apply_display_font(title_label, 22, true)
		title_label.add_theme_color_override("font_color", ImperialUITheme.COL_CHAMPAGNE_TEXT)
	if close_top_btn:
		ImperialUITheme.style_button(close_top_btn, "close")
		close_top_btn.text = "✕"
	for btn in [edit_profile_btn, themes_btn, restore_btn, feedback_btn, privacy_btn, back_btn]:
		if btn:
			ImperialUITheme.style_button(btn, "card")
			ImperialUITheme.attach_button_juice(btn, false)
	if remove_ads_btn:
		ImperialUITheme.style_button(remove_ads_btn, "gold")
		ImperialUITheme.attach_button_juice(remove_ads_btn, true)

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

func _pm() -> Node:
	return _get_autoload("PlatformManager")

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

func _ready() -> void:
	_is_initializing = true
	_apply_imperial_styling()
	var sm = _sm()
	var m_sl = music_slider if music_slider != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AudioBox/MusicVBox/MusicSlider") as HSlider
	var s_sl = sfx_slider if sfx_slider != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AudioBox/SFXVBox/SFXSlider") as HSlider
	var d_ck = dim_check if dim_check != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/DimCheck") as CheckBox
	var h_ck = haptic_check if haptic_check != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/HapticCheck") as CheckBox
	var mo_ck = motion_check if motion_check != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/MotionCheck") as CheckBox
	
	if sm:
		if m_sl: m_sl.value = sm.get_setting("music_volume", 0.8)
		if s_sl: s_sl.value = sm.get_setting("sfx_volume", 1.0)
		if d_ck: d_ck.button_pressed = sm.get_setting("dim_blocked_tiles", true)
		if large_tiles_check: large_tiles_check.button_pressed = sm.get_setting("large_tiles_mode", false)
		if auto_zoom_check: auto_zoom_check.button_pressed = sm.get_setting("auto_zoom_enabled", true)
		if zen_mode_check: zen_mode_check.button_pressed = sm.get_setting("zen_mode_hide_timer", false)
		if h_ck: h_ck.button_pressed = sm.get_setting("haptics_enabled", true)
		if mo_ck: mo_ck.button_pressed = sm.get_setting("reduced_motion", false)
		if reminder_check: reminder_check.button_pressed = sm.get_setting("daily_reminder_enabled", false)
		
	_setup_language_options()
	_apply_active_theme()
	_update_localized_texts()
	_update_profile_preview()
	_update_toggle_states()
	_update_remove_ads_ui()
	
	var lm = _lm()
	if lm and lm.has_signal("language_changed"):
		if not lm.language_changed.is_connected(_on_language_changed_signal):
			lm.language_changed.connect(_on_language_changed_signal)
			
	if modal_backdrop:
		modal_backdrop.hide()
		if not modal_backdrop.gui_input.is_connected(_on_modal_backdrop_gui_input):
			modal_backdrop.gui_input.connect(_on_modal_backdrop_gui_input)

	if profile_modal:
		profile_modal.hide()
		if profile_modal.has_signal("profile_saved") and not profile_modal.profile_saved.is_connected(_on_profile_saved):
			profile_modal.profile_saved.connect(_on_profile_saved)
		if profile_modal.has_signal("closed") and not profile_modal.closed.is_connected(_on_any_modal_closed):
			profile_modal.closed.connect(_on_any_modal_closed)

	if theme_modal:
		theme_modal.hide()
		if theme_modal.has_signal("theme_selected") and not theme_modal.theme_selected.is_connected(_on_theme_changed):
			theme_modal.theme_selected.connect(_on_theme_changed)
		if theme_modal.has_signal("closed") and not theme_modal.closed.is_connected(_on_any_modal_closed):
			theme_modal.closed.connect(_on_any_modal_closed)
	if feedback_modal:
		feedback_modal.hide()
		if feedback_modal.has_signal("closed") and not feedback_modal.closed.is_connected(_on_any_modal_closed):
			feedback_modal.closed.connect(_on_any_modal_closed)
		
	_apply_responsive_layout()
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and not rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.connect(_on_layout_changed)
			
	var pm = _pm()
	if pm:
		if pm.has_signal("remove_ads_purchased") and not pm.remove_ads_purchased.is_connected(_update_remove_ads_ui):
			pm.remove_ads_purchased.connect(_update_remove_ads_ui)
		if pm.has_signal("remove_ads_price_updated") and not pm.remove_ads_price_updated.is_connected(_on_price_updated):
			pm.remove_ads_price_updated.connect(_on_price_updated)
		if pm.has_signal("billing_status_message") and not pm.billing_status_message.is_connected(_show_status):
			pm.billing_status_message.connect(_show_status)
			
	var am = _am()
	if am and am.has_method("play_menu_music") and am.get_current_music_track().is_empty():
		am.play_menu_music()
		
	var ads = _get_autoload("AdsManager")
	if ads:
		if ads.has_signal("banner_visibility_changed") and not ads.banner_visibility_changed.is_connected(_on_banner_visibility_changed):
			ads.banner_visibility_changed.connect(_on_banner_visibility_changed)
		if ads.has_method("ensure_banner_visible"):
			ads.ensure_banner_visible(false)
		if ads.is_plugin_available and ads.has_method("get_banner_height_px"):
			_banner_height_px = ads.get_banner_height_px()
			_apply_responsive_layout()
		
	_is_initializing = false

func _exit_tree() -> void:
	var lm = _lm()
	if lm and lm.has_signal("language_changed") and lm.language_changed.is_connected(_on_language_changed_signal):
		lm.language_changed.disconnect(_on_language_changed_signal)
	if profile_modal and profile_modal.has_signal("profile_saved") and profile_modal.profile_saved.is_connected(_on_profile_saved):
		profile_modal.profile_saved.disconnect(_on_profile_saved)
	if theme_modal and theme_modal.has_signal("theme_selected") and theme_modal.theme_selected.is_connected(_on_theme_changed):
		theme_modal.theme_selected.disconnect(_on_theme_changed)
	var pm = _pm()
	if pm:
		if pm.has_signal("remove_ads_purchased") and pm.remove_ads_purchased.is_connected(_update_remove_ads_ui):
			pm.remove_ads_purchased.disconnect(_update_remove_ads_ui)
		if pm.has_signal("remove_ads_price_updated") and pm.remove_ads_price_updated.is_connected(_on_price_updated):
			pm.remove_ads_price_updated.disconnect(_on_price_updated)
		if pm.has_signal("billing_status_message") and pm.billing_status_message.is_connected(_show_status):
			pm.billing_status_message.disconnect(_show_status)
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.disconnect(_on_layout_changed)
	var ads = _get_autoload("AdsManager")
	if ads and ads.has_signal("banner_visibility_changed") and ads.banner_visibility_changed.is_connected(_on_banner_visibility_changed):
		ads.banner_visibility_changed.disconnect(_on_banner_visibility_changed)

func _on_banner_visibility_changed(vis: bool, height_px: int) -> void:
	var ads = _get_autoload("AdsManager")
	if ads and ads.is_plugin_available:
		_banner_height_px = height_px if vis else 0
		_apply_responsive_layout()

func _on_layout_changed(_profile: String, _sz: Vector2, _insets: Dictionary) -> void:
	_apply_responsive_layout()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if modal_backdrop and modal_backdrop.visible:
			_close_all_modals()
		else:
			_on_back_pressed()

func _apply_responsive_layout() -> void:
	var rlm = _get_autoload("ResponsiveLayoutManager")
	var vp_size = rlm.get_effective_viewport_size(self) if (rlm and rlm.has_method("get_effective_viewport_size")) else Vector2(1280, 720)
	var safe = rlm.safe_insets if rlm else {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	var compact_w = vp_size.x < 600.0
	var win_height = float(DisplayServer.window_get_size().y)
	var banner_logical = 0.0
	if _banner_height_px > 0 and win_height > 0.0:
		banner_logical = clampf(float(_banner_height_px) * (vp_size.y / win_height), 0.0, 96.0)
	var top_pad = float(safe["top"])
	var bot_reserve = maxf(float(safe["bottom"]), banner_logical)
	if center_container:
		center_container.offset_top = top_pad
		center_container.offset_bottom = -bot_reserve
	if settings_panel:
		var avail_h = maxf(240.0, vp_size.y - top_pad - bot_reserve - 20.0)
		var target_sz = rlm.get_modal_size(Vector2(660.0, 620.0), self) if (rlm and rlm.has_method("get_modal_size")) else Vector2(minf(640.0, vp_size.x - 24.0), minf(600.0, avail_h))
		target_sz.y = minf(target_sz.y, avail_h)
		settings_panel.custom_minimum_size = target_sz
	if access_box:
		access_box.columns = 1 if compact_w else 2
	if audio_box:
		audio_box.columns = 1 if compact_w else 2
	if action_row:
		action_row.columns = 2 if compact_w else 4

func _apply_active_theme() -> void:
	var sm = _sm()
	if background_rect and sm and sm.has_method("get_active_theme_def"):
		var td = sm.get_active_theme_def()
		background_rect.modulate = td.get("bg_tint", Color(1, 1, 1, 1))

func _on_theme_changed(_theme_id: String) -> void:
	_apply_active_theme()

func _on_price_updated(_price: String) -> void:
	_update_remove_ads_ui()

func _update_remove_ads_ui() -> void:
	var sm = _sm()
	var pm = _pm()
	var lm = _lm()
	var owned = sm.is_ads_removed() if (sm and sm.has_method("is_ads_removed")) else false
	var price = pm.get_remove_ads_price() if (pm and pm.has_method("get_remove_ads_price")) else "$2.99"
	if remove_ads_btn:
		if owned:
			remove_ads_btn.text = lm.get_text("BTN_ADS_REMOVED", "✓ Ads Removed") if lm else "✓ Ads Removed"
			remove_ads_btn.disabled = true
			remove_ads_btn.modulate = Color(0.65, 0.95, 0.72)
		else:
			var fmt = lm.get_text("BTN_REMOVE_ADS", "🚫 Remove Ads (%s)") if lm else "🚫 Remove Ads (%s)"
			remove_ads_btn.text = fmt % price if "%s" in fmt else fmt
			remove_ads_btn.disabled = false
			remove_ads_btn.modulate = Color(1, 1, 1)

func _show_status(msg: String) -> void:
	if status_label:
		status_label.text = msg
		status_label.visible = true

func _update_profile_preview() -> void:
	var sm = _sm()
	if not sm: return
	if player_name_label:
		player_name_label.text = sm.get_player_name()
	if avatar_icon:
		var av_id = sm.get_avatar_id()
		var defs = sm.AVATAR_DEFS
		if av_id >= 0 and av_id < defs.size():
			avatar_icon.text = defs[av_id]["icon"]

func _update_toggle_states() -> void:
	var sm = _sm()
	if not sm: return
	var music_muted = sm.get_setting("music_muted", false)
	var sfx_muted = sm.get_setting("sfx_muted", false)
	var haptic_on = sm.get_setting("haptics_enabled", true)
	
	if music_toggle_btn:
		music_toggle_btn.text = "🔇" if music_muted else "🎵"
		music_toggle_btn.modulate = Color(0.8, 0.4, 0.4) if music_muted else Color(1, 1, 1)
	if sfx_toggle_btn:
		sfx_toggle_btn.text = "🔇" if sfx_muted else "🔊"
		sfx_toggle_btn.modulate = Color(0.8, 0.4, 0.4) if sfx_muted else Color(1, 1, 1)
	if haptic_toggle_btn:
		haptic_toggle_btn.text = "📴" if not haptic_on else "📳"
		haptic_toggle_btn.modulate = Color(0.8, 0.4, 0.4) if not haptic_on else Color(1, 1, 1)

func _setup_language_options() -> void:
	var lang_opt = language_option if language_option != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/LanguageBox/LanguageOption") as OptionButton
	if not lang_opt:
		return
		
	lang_opt.clear()
	var lm = _lm()
	if lm:
		_languages_data = lm.get_available_languages()
		var current_code = lm.get_current_language()
		var selected_idx = 0
		
		for i in range(_languages_data.size()):
			var item = _languages_data[i]
			var display_str = "%s (%s)" % [item["native"], item["name"]]
			lang_opt.add_item(display_str, i)
			if item["code"] == current_code:
				selected_idx = i
		lang_opt.selected = selected_idx

func _update_localized_texts() -> void:
	var lm = _lm()
	if not lm:
		return
		
	var t_lbl = title_label if title_label != null else get_node_or_null("CenterContainer/Panel/VBox/Header/Title") as Label
	if t_lbl: t_lbl.text = lm.get_text("SETTINGS_TITLE", "Settings & Accessibility")
	
	var m_lbl = music_label if music_label != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AudioBox/MusicVBox/MusicLabel") as Label
	if m_lbl: m_lbl.text = lm.get_text("MUSIC_VOLUME", "Music Volume")
	
	var s_lbl = sfx_label if sfx_label != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AudioBox/SFXVBox/SFXLabel") as Label
	if s_lbl: s_lbl.text = lm.get_text("SFX_VOLUME", "Sound Effects Volume")
	
	var l_lbl = language_label if language_label != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/LanguageBox/LanguageLabel") as Label
	if l_lbl: l_lbl.text = lm.get_text("LANGUAGE_LABEL", "Language")
	
	var d_ck = dim_check if dim_check != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/DimCheck") as CheckBox
	if d_ck: d_ck.text = lm.get_text("DIM_BLOCKED", "Dim blocked tiles")
	if large_tiles_check: large_tiles_check.text = lm.get_text("LARGE_TILES_MODE", "🔍 Large Tiles (Eye-Friendly)")
	if auto_zoom_check: auto_zoom_check.text = lm.get_text("AUTO_ZOOM_MODE", "🔎 Smart Auto-Zoom")
	if zen_mode_check: zen_mode_check.text = lm.get_text("ZEN_HIDE_TIMER", "🧘 Zen Mode (Hide Timer)")
	if reminder_check: reminder_check.text = lm.get_text("DAILY_REMINDER", "🔔 Daily Streak Reminder (8 PM)")
	
	var h_ck = haptic_check if haptic_check != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/HapticCheck") as CheckBox
	if h_ck: h_ck.text = lm.get_text("HAPTIC_FEEDBACK", "Enable haptic feedback")
	
	var mo_ck = motion_check if motion_check != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/AccessBox/MotionCheck") as CheckBox
	if mo_ck: mo_ck.text = lm.get_text("REDUCED_MOTION", "Reduced motion")
	
	if themes_btn: themes_btn.text = lm.get_text("BTN_THEMES", "🎨 Zen Themes")
	if restore_btn: restore_btn.text = lm.get_text("BTN_RESTORE", "↻ Restore")
	if feedback_btn: feedback_btn.text = lm.get_text("BTN_FEEDBACK", "💬 Send Feedback")
	_update_remove_ads_ui()
	
	var p_btn = privacy_btn if privacy_btn != null else get_node_or_null("CenterContainer/Panel/VBox/BodyScroll/BodyVBox/PrivacyBtn") as Button
	if p_btn: p_btn.text = lm.get_text("BTN_PRIVACY_POLICY", "📜  Privacy Policy")
	
	var b_btn = back_btn if back_btn != null else get_node_or_null("CenterContainer/Panel/VBox/BackBtn") as Button
	if b_btn: b_btn.text = lm.get_text("BTN_BACK_MENU", "◀ Return to Main Menu")
	
	if edit_profile_btn:
		edit_profile_btn.text = lm.get_text("SETTINGS_EDIT_PROFILE", "✏️ Edit Profile")

func _on_language_changed_signal(_new_code: String) -> void:
	_update_localized_texts()

func _close_all_modals() -> void:
	for m in [profile_modal, theme_modal, feedback_modal]:
		if m:
			m.hide()
	if modal_backdrop:
		modal_backdrop.hide()

func _open_modal(target: Control) -> void:
	if target == null:
		return
	for m in [profile_modal, theme_modal, feedback_modal]:
		if m and m != target:
			m.hide()
	if modal_backdrop:
		modal_backdrop.show()
	target.show()

func _on_any_modal_closed() -> void:
	var any_vis := false
	for m in [profile_modal, theme_modal, feedback_modal]:
		if m and m.visible:
			any_vis = true
			break
	if not any_vis and modal_backdrop:
		modal_backdrop.hide()

func _on_modal_backdrop_gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		var am = _am()
		if am: am.play_sfx("button_click")
		_close_all_modals()
		accept_event()

func _on_edit_profile_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	if profile_modal:
		profile_modal.load_current_profile()
		_open_modal(profile_modal)

func _on_themes_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	if theme_modal:
		if theme_modal.has_method("refresh_themes_ui"):
			theme_modal.refresh_themes_ui()
		_open_modal(theme_modal)

func _on_remove_ads_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var pm = _pm()
	if pm and pm.has_method("purchase_remove_ads"):
		pm.purchase_remove_ads()

func _on_restore_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var pm = _pm()
	if pm and pm.has_method("restore_purchases"):
		pm.restore_purchases()

func _on_feedback_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	if feedback_modal:
		if feedback_modal.has_method("open_with_preset"):
			feedback_modal.open_with_preset(0, "")
		_open_modal(feedback_modal)
		return
	var pm = _pm()
	if pm and pm.has_method("open_feedback_email"):
		pm.open_feedback_email()
	else:
		OS.shell_open("mailto:emberbytestudios6@gmail.com?subject=Zen%20Mahjong%20Feedback")

func _on_profile_saved() -> void:
	_update_profile_preview()

func _on_music_toggle_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm:
		var current = sm.get_setting("music_muted", false)
		sm.set_setting("music_muted", not current)
		_update_toggle_states()

func _on_sfx_toggle_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm:
		var current = sm.get_setting("sfx_muted", false)
		sm.set_setting("sfx_muted", not current)
		_update_toggle_states()

func _on_haptic_toggle_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm:
		var current = sm.get_setting("haptics_enabled", true)
		sm.set_setting("haptics_enabled", not current)
		if haptic_check:
			haptic_check.button_pressed = not current
		_update_toggle_states()

func _on_language_selected(index: int) -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
		
	if index >= 0 and index < _languages_data.size():
		var target_code = _languages_data[index]["code"]
		var lm = _lm()
		if lm: lm.set_language(target_code)

func _on_music_slider_value_changed(value: float) -> void:
	if _is_initializing:
		return
	var sm = _sm()
	if sm:
		sm.set_setting("music_volume", value)
		if value > 0.01 and sm.get_setting("music_muted", false):
			sm.set_setting("music_muted", false)
			_update_toggle_states()

func _on_sfx_slider_value_changed(value: float) -> void:
	if _is_initializing:
		return
	var sm = _sm()
	if sm:
		sm.set_setting("sfx_volume", value)
		if value > 0.01 and sm.get_setting("sfx_muted", false):
			sm.set_setting("sfx_muted", false)
			_update_toggle_states()

func _on_sfx_drag_ended(value_changed: bool) -> void:
	if _is_initializing:
		return
	if value_changed:
		var am = _am()
		if am: am.play_sfx("tile_click")

func _on_dim_check_toggled(toggled_on: bool) -> void:
	if _is_initializing:
		return
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm: sm.set_setting("dim_blocked_tiles", toggled_on)

func _on_large_tiles_toggled(toggled_on: bool) -> void:
	if _is_initializing:
		return
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm: sm.set_setting("large_tiles_mode", toggled_on)

func _on_auto_zoom_toggled(toggled_on: bool) -> void:
	if _is_initializing:
		return
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm: sm.set_setting("auto_zoom_enabled", toggled_on)

func _on_zen_mode_toggled(toggled_on: bool) -> void:
	if _is_initializing:
		return
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm: sm.set_setting("zen_mode_hide_timer", toggled_on)

func _on_haptic_check_toggled(toggled_on: bool) -> void:
	if _is_initializing:
		return
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm:
		sm.set_setting("haptics_enabled", toggled_on)
		_update_toggle_states()

func _on_motion_check_toggled(toggled_on: bool) -> void:
	if _is_initializing:
		return
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm: sm.set_setting("reduced_motion", toggled_on)

func _on_reminder_toggled(toggled_on: bool) -> void:
	if _is_initializing:
		return
	var am = _am()
	if am: am.play_sfx("button_click")
	var pm = _pm()
	if pm and pm.has_method("set_daily_reminder"):
		pm.set_daily_reminder(toggled_on, 20, 0)
	else:
		var sm = _sm()
		if sm: sm.set_setting("daily_reminder_enabled", toggled_on)
	_show_status("🔔 Daily Zen Reminder enabled (8:00 PM)" if toggled_on else "🔕 Daily Zen Reminder turned off")

func _on_privacy_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	OS.shell_open("https://zen-mahjong.emberbytestudios.workers.dev/privacy_policy")

func _on_back_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var gm = _gm()
	if gm:
		gm.return_to_main_menu()
	else:
		get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn")
