extends Control

## Controls HUD, Zen Mode timer, Zen Flow combos, Auto-Finish cascade,
## real Shuffle power-up, Victory Share, Google Play In-App Review trigger,
## offline-safe Rewarded Ad gates, and active Imperial Jade Theme visuals.

const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")
const MatchVFX = preload("res://scripts/vfx/match_vfx.gd")

@onready var background_rect: TextureRect = $Background
@onready var board_container: Control = $BoardContainer
@onready var board_view: BoardView = $BoardContainer/BoardView
@onready var level_label: Label = $TopBar/HBox/LevelTitle
@onready var combo_label: Label = get_node_or_null("TopBar/HBox/ComboLabel") as Label
@onready var timer_label: Label = $TopBar/HBox/TimerLabel
@onready var pairs_label: Label = $TopBar/HBox/PairsLabel
@onready var moves_label: Label = $TopBar/HBox/MovesLabel
@onready var pause_btn: Button = $TopBar/HBox/PauseBtn

# Bottom Bar & Floating Helpers
@onready var bottom_bar: PanelContainer = $BottomBar
@onready var bottom_hbox: HBoxContainer = $BottomBar/HBox
@onready var top_bar: PanelContainer = $TopBar
@onready var undo_btn: Button = $BottomBar/HBox/UndoBtn
@onready var hint_btn: Button = $BottomBar/HBox/HintBtn
@onready var restart_btn: Button = $BottomBar/HBox/RestartBtn
@onready var auto_finish_btn: Button = get_node_or_null("AutoFinishBtn") as Button
@onready var reset_zoom_btn: Button = get_node_or_null("ResetZoomBtn") as Button
@onready var toast_panel: PanelContainer = get_node_or_null("ToastPanel") as PanelContainer
@onready var toast_label: Label = get_node_or_null("ToastPanel/ToastLabel") as Label

# Dialogs
@onready var pause_modal: PanelContainer = $Modals/PauseModal
@onready var victory_modal: PanelContainer = $Modals/VictoryModal
@onready var no_moves_modal: PanelContainer = $Modals/NoMovesModal
@onready var tutorial_modal: PanelContainer = $Modals/TutorialModal
@onready var feedback_modal: PanelContainer = get_node_or_null("Modals/FeedbackModal") as PanelContainer

# Victory dialog labels
@onready var victory_time_label: Label = $Modals/VictoryModal/RootVBox/Scroll/VBox/StatsBox/TimeVal
@onready var victory_moves_label: Label = $Modals/VictoryModal/RootVBox/Scroll/VBox/StatsBox/MovesVal
@onready var star_label: Label = $Modals/VictoryModal/RootVBox/Scroll/VBox/StarLabel
@onready var loyalty_reward_label: Label = get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/LoyaltyRewardLabel") as Label
@onready var pulse_card: PanelContainer = get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/PulseCard") as PanelContainer

var elapsed_time: float = 0.0
var is_game_active: bool = false
var moves_count: int = 0
var remaining_pairs: int = 0
var current_level_id: int = 1
var _last_victory_percentile_str: String = "94.6%"
var _last_victory_time_str: String = "00:00"
var _last_victory_max_combo: int = 0
var _last_victory_pure_seal: bool = false
var _used_assist_in_level: bool = false
var _onboarding_steps_remaining: int = 0
var _last_blocked_toast_msec: int = 0
var _banner_height_px: int = 0
var _toast_tween: Tween = null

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

func _get_board_view() -> BoardView:
	if board_view != null:
		return board_view
	return get_node_or_null("BoardContainer/BoardView") as BoardView

func _get_modal(path: String) -> PanelContainer:
	return get_node_or_null(path) as PanelContainer

func _ready() -> void:
	var p_modal = _get_modal("Modals/PauseModal")
	if p_modal: p_modal.hide()
	var v_modal = _get_modal("Modals/VictoryModal")
	if v_modal: v_modal.hide()
	var n_modal = _get_modal("Modals/NoMovesModal")
	if n_modal: n_modal.hide()
	var t_modal = _get_modal("Modals/TutorialModal")
	if t_modal:
		t_modal.hide()
		if t_modal.has_signal("closed") and not t_modal.closed.is_connected(_on_tutorial_closed):
			t_modal.closed.connect(_on_tutorial_closed)
	var f_modal = _get_modal("Modals/FeedbackModal")
	if f_modal:
		f_modal.hide()
		if f_modal.has_signal("closed") and not f_modal.closed.is_connected(_on_feedback_closed):
			f_modal.closed.connect(_on_feedback_closed)
	var backdrop = get_node_or_null("Modals/ModalBackdrop") as Control
	if backdrop: backdrop.hide()
	if auto_finish_btn: auto_finish_btn.hide()
	if reset_zoom_btn: reset_zoom_btn.hide()
	if toast_panel: toast_panel.hide()
	if combo_label: combo_label.hide()
	if pulse_card: pulse_card.hide()
	
	var bv = _get_board_view()
	if bv:
		if not bv.pairs_changed.is_connected(_on_pairs_changed):
			bv.pairs_changed.connect(_on_pairs_changed)
		if not bv.move_made.is_connected(_on_move_made):
			bv.move_made.connect(_on_move_made)
		if not bv.board_cleared.is_connected(_on_board_cleared):
			bv.board_cleared.connect(_on_board_cleared)
		if not bv.no_moves_left.is_connected(_on_no_moves_left):
			bv.no_moves_left.connect(_on_no_moves_left)
		if bv.has_signal("combo_changed") and not bv.combo_changed.is_connected(_on_combo_changed):
			bv.combo_changed.connect(_on_combo_changed)
		if bv.has_signal("auto_finish_available_changed") and not bv.auto_finish_available_changed.is_connected(_on_auto_finish_available_changed):
			bv.auto_finish_available_changed.connect(_on_auto_finish_available_changed)
		if bv.has_signal("blocked_tile_tapped") and not bv.blocked_tile_tapped.is_connected(_on_blocked_tile_tapped):
			bv.blocked_tile_tapped.connect(_on_blocked_tile_tapped)
		if bv.has_signal("user_zoom_changed") and not bv.user_zoom_changed.is_connected(_on_user_zoom_changed):
			bv.user_zoom_changed.connect(_on_user_zoom_changed)
		if bv.has_signal("board_scale_changed") and not bv.board_scale_changed.is_connected(_on_board_scale_changed):
			bv.board_scale_changed.connect(_on_board_scale_changed)
	
	_apply_imperial_styling()
	_apply_active_theme()
	_apply_responsive_layout()
	_apply_zen_timer_visibility()
	
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and not rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.connect(_on_layout_changed)
	
	var gm = _gm()
	var level_id = gm.active_level_id if gm else 1
	start_level(level_id)
	
	_update_localized_strings()
	
	# Enable adaptive Banner Ad on Android with safe bottom margin so it never overlaps BottomBar
	var ads = _ads()
	if ads:
		if ads.has_signal("banner_visibility_changed") and not ads.banner_visibility_changed.is_connected(_on_banner_visibility_changed):
			ads.banner_visibility_changed.connect(_on_banner_visibility_changed)
		if ads.is_plugin_available and ads.has_method("ensure_banner_visible"):
			ads.ensure_banner_visible(false)
			_adjust_layout_for_banner(ads.get_banner_height_px())
	
	var lm = _lm()
	if lm and lm.has_signal("language_changed"):
		if not lm.language_changed.is_connected(_on_language_changed_signal):
			lm.language_changed.connect(_on_language_changed_signal)
			
	var sm = _sm()
	if sm:
		if sm.has_signal("theme_changed") and not sm.theme_changed.is_connected(_on_theme_changed):
			sm.theme_changed.connect(_on_theme_changed)
		if sm.has_signal("settings_changed") and not sm.settings_changed.is_connected(_apply_zen_timer_visibility):
			sm.settings_changed.connect(_apply_zen_timer_visibility)

func _exit_tree() -> void:
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	var lm = _lm()
	if lm and lm.has_signal("language_changed") and lm.language_changed.is_connected(_on_language_changed_signal):
		lm.language_changed.disconnect(_on_language_changed_signal)
	var sm = _sm()
	if sm:
		if sm.has_signal("theme_changed") and sm.theme_changed.is_connected(_on_theme_changed):
			sm.theme_changed.disconnect(_on_theme_changed)
		if sm.has_signal("settings_changed") and sm.settings_changed.is_connected(_apply_zen_timer_visibility):
			sm.settings_changed.disconnect(_apply_zen_timer_visibility)
	var ads = _ads()
	if ads and ads.has_signal("banner_visibility_changed") and ads.banner_visibility_changed.is_connected(_on_banner_visibility_changed):
		ads.banner_visibility_changed.disconnect(_on_banner_visibility_changed)
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.disconnect(_on_layout_changed)

func _on_layout_changed(_profile: String, _sz: Vector2, _insets: Dictionary) -> void:
	_apply_responsive_layout()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var t_modal = _get_modal("Modals/TutorialModal")
		if t_modal and t_modal.visible:
			_hide_modal(t_modal)
			return
		var f_modal = _get_modal("Modals/FeedbackModal")
		if f_modal and f_modal.visible:
			_hide_modal(f_modal)
			return
		var p_modal = _get_modal("Modals/PauseModal")
		if p_modal and p_modal.visible:
			_on_resume_pressed()
			return
		var v_modal = _get_modal("Modals/VictoryModal")
		var n_modal = _get_modal("Modals/NoMovesModal")
		if (v_modal and v_modal.visible) or (n_modal and n_modal.visible):
			_on_menu_pressed()
			return
		if is_game_active:
			_on_pause_pressed()

func _apply_responsive_layout() -> void:
	var rlm = _get_autoload("ResponsiveLayoutManager")
	var vp_size = rlm.get_effective_viewport_size(self) if (rlm and rlm.has_method("get_effective_viewport_size")) else Vector2(1280, 720)
	var safe = rlm.safe_insets if rlm else {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	var compact_w = vp_size.x < 600.0
	var compact_h = vp_size.y < 520.0
	var top_pad = float(safe["top"])
	var top_bar_h = 46.0 if compact_h else 54.0
	
	if top_bar:
		top_bar.offset_top = top_pad
		top_bar.offset_bottom = top_pad + top_bar_h
		var tb_hbox = top_bar.get_node_or_null("HBox") as HBoxContainer
		if tb_hbox:
			tb_hbox.add_theme_constant_override("separation", 8 if compact_w else 18)
	if pause_btn:
		pause_btn.custom_minimum_size = Vector2(76 if compact_w else 92, 32 if compact_h else 36)
		pause_btn.add_theme_font_size_override("font_size", 13 if (compact_w or compact_h) else 14)
	if board_container:
		board_container.offset_top = top_pad + top_bar_h + 2.0
	if toast_panel:
		toast_panel.offset_top = top_pad + top_bar_h + 8.0
		toast_panel.offset_bottom = top_pad + top_bar_h + 52.0
		var tw = minf(420.0, vp_size.x - 32.0)
		toast_panel.offset_left = -tw * 0.5
		toast_panel.offset_right = tw * 0.5
	if moves_label:
		moves_label.visible = not compact_w
	if level_label:
		level_label.clip_text = true
		level_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		level_label.add_theme_font_size_override("font_size", 14 if compact_w else 19)
	if pairs_label:
		pairs_label.add_theme_font_size_override("font_size", 13 if compact_w else 16)
		_refresh_pairs_label()
	if timer_label:
		timer_label.add_theme_font_size_override("font_size", 13 if compact_w else 16)
	if bottom_hbox:
		bottom_hbox.add_theme_constant_override("separation", 12 if compact_w else 44)
	_adjust_layout_for_banner(_banner_height_px)
	
	if rlm and rlm.has_method("get_modal_size"):
		var v_sz = rlm.get_modal_size(Vector2(450.0, 560.0), self)
		if victory_modal:
			victory_modal.offset_left = -v_sz.x * 0.5
			victory_modal.offset_right = v_sz.x * 0.5
			victory_modal.offset_top = -v_sz.y * 0.5
			victory_modal.offset_bottom = v_sz.y * 0.5
		var p_sz = rlm.get_modal_size(Vector2(360.0, 340.0), self)
		if pause_modal:
			pause_modal.offset_left = -p_sz.x * 0.5
			pause_modal.offset_right = p_sz.x * 0.5
			pause_modal.offset_top = -p_sz.y * 0.5
			pause_modal.offset_bottom = p_sz.y * 0.5
		var n_sz = rlm.get_modal_size(Vector2(380.0, 320.0), self)
		if no_moves_modal:
			no_moves_modal.offset_left = -n_sz.x * 0.5
			no_moves_modal.offset_right = n_sz.x * 0.5
			no_moves_modal.offset_top = -n_sz.y * 0.5
			no_moves_modal.offset_bottom = n_sz.y * 0.5

func _apply_imperial_styling() -> void:
	ImperialUITheme.apply_imperial_theme(self)
	var sm = _sm()
	var reduced := bool(sm.get_setting("reduced_motion", false)) if sm else false

	if top_bar:
		top_bar.add_theme_stylebox_override("panel", ImperialUITheme.make_hud_bar_style(true))
	if bottom_bar:
		bottom_bar.add_theme_stylebox_override("panel", ImperialUITheme.make_hud_bar_style(false))
	if level_label:
		ImperialUITheme.apply_display_font(level_label, 19, true)
		level_label.add_theme_color_override("font_color", ImperialUITheme.COL_CHAMPAGNE_TEXT)
	if combo_label:
		ImperialUITheme.apply_display_font(combo_label, 17, true)
	if pairs_label:
		ImperialUITheme.apply_ui_font(pairs_label, 16, "bold")
	if moves_label:
		ImperialUITheme.apply_ui_font(moves_label, 16, "semibold")
	if timer_label:
		ImperialUITheme.apply_ui_font(timer_label, 16, "bold")

	for bar_btn in [pause_btn, undo_btn, hint_btn, restart_btn]:
		if bar_btn:
			ImperialUITheme.style_button(bar_btn, "pill")
			ImperialUITheme.attach_button_juice(bar_btn, false)

	if auto_finish_btn:
		ImperialUITheme.style_button(auto_finish_btn, "gold")
		var sheen = ImperialUITheme.make_gold_sheen_material(reduced)
		if sheen:
			auto_finish_btn.material = sheen
		ImperialUITheme.attach_button_juice(auto_finish_btn, true)
	if reset_zoom_btn:
		ImperialUITheme.style_button(reset_zoom_btn, "gold")
		ImperialUITheme.attach_button_juice(reset_zoom_btn, false)

	for modal_path in ["Modals/PauseModal", "Modals/VictoryModal", "Modals/NoMovesModal"]:
		var m = _get_modal(modal_path)
		if m:
			m.add_theme_stylebox_override("panel", ImperialUITheme.make_modal_panel_style())
			var mt = m.get_node_or_null("RootVBox/Title") as Label
			if mt == null:
				mt = m.get_node_or_null("Scroll/VBox/Title") as Label
			if mt:
				ImperialUITheme.apply_display_font(mt, 24, true)
				mt.add_theme_color_override("font_color", ImperialUITheme.COL_CHAMPAGNE_TEXT)

	var next_btn = get_node_or_null("Modals/VictoryModal/RootVBox/NextLevelBtn") as Button
	if next_btn:
		ImperialUITheme.style_button(next_btn, "hero")
		var n_sheen = ImperialUITheme.make_gold_sheen_material(reduced)
		if n_sheen:
			next_btn.material = n_sheen
		ImperialUITheme.attach_button_juice(next_btn, true)

	for btn_path in [
		"Modals/PauseModal/Scroll/VBox/ResumeBtn",
		"Modals/PauseModal/Scroll/VBox/RestartLevelBtn",
		"Modals/PauseModal/Scroll/VBox/GuideBtn",
		"Modals/PauseModal/Scroll/VBox/AskBtn",
		"Modals/PauseModal/Scroll/VBox/MenuBtn",
		"Modals/VictoryModal/RootVBox/Scroll/VBox/ShareBtn",
		"Modals/VictoryModal/RootVBox/Scroll/VBox/ReplayBtn",
		"Modals/VictoryModal/RootVBox/Scroll/VBox/VicMenuBtn",
		"Modals/NoMovesModal/Scroll/VBox/ShuffleModalBtn",
		"Modals/NoMovesModal/Scroll/VBox/UndoModalBtn",
		"Modals/NoMovesModal/Scroll/VBox/RestartModalBtn",
		"Modals/NoMovesModal/Scroll/VBox/MenuModalBtn"
	]:
		var b = get_node_or_null(btn_path) as Button
		if b:
			var style_v = "gold" if ("ShareBtn" in btn_path or "ShuffleModalBtn" in btn_path or "ResumeBtn" in btn_path) else "card"
			ImperialUITheme.style_button(b, style_v)
			ImperialUITheme.attach_button_juice(b, false)

func _on_theme_changed(_theme_id: String) -> void:
	_apply_active_theme()

func _apply_active_theme() -> void:
	var sm = _sm()
	if background_rect and sm and sm.has_method("get_active_theme_def"):
		var td = sm.get_active_theme_def()
		background_rect.modulate = td.get("bg_tint", Color(1, 1, 1, 1))

func _apply_zen_timer_visibility() -> void:
	var sm = _sm()
	var hide_timer = bool(sm.get_setting("zen_mode_hide_timer", false)) if sm else false
	var t_lbl = timer_label if timer_label != null else get_node_or_null("TopBar/HBox/TimerLabel") as Label
	if t_lbl:
		t_lbl.visible = not hide_timer

func _on_banner_visibility_changed(vis: bool, height_px: int) -> void:
	var ads = _ads()
	if ads and ads.is_plugin_available:
		_adjust_layout_for_banner(height_px if vis else 0)

func _adjust_layout_for_banner(height_px: int) -> void:
	_banner_height_px = height_px
	var rlm = _get_autoload("ResponsiveLayoutManager")
	var vp_size = rlm.get_effective_viewport_size(self) if (rlm and rlm.has_method("get_effective_viewport_size")) else Vector2(1280, 720)
	var compact_h = vp_size.y < 520.0
	var safe_bot = float(rlm.safe_insets["bottom"]) if rlm else 0.0
	var ads = _ads()
	var banner_logical = 0.0
	if ads and ads.has_method("get_banner_logical_height"):
		banner_logical = ads.get_banner_logical_height(self)
	elif height_px > 0:
		var win_sz = DisplayServer.window_get_size()
		var win_h = float(mini(win_sz.x, win_sz.y)) if vp_size.x >= vp_size.y else float(maxi(win_sz.x, win_sz.y))
		if win_h > 0.0:
			banner_logical = clampf(float(height_px) * (vp_size.y / win_h) + 6.0, 0.0, 160.0)
	var bot_reserve = maxf(banner_logical, safe_bot)
	var bar_h = 52.0 if compact_h else 64.0
	for b in [undo_btn, hint_btn, restart_btn]:
		if b:
			b.custom_minimum_size.y = 36.0 if compact_h else 44.0
	if bottom_bar:
		bottom_bar.offset_top = -bar_h - bot_reserve
		bottom_bar.offset_bottom = -bot_reserve
	if board_container:
		board_container.offset_bottom = -(bar_h + 2.0) - bot_reserve
	if auto_finish_btn:
		auto_finish_btn.offset_top = -(bar_h + 48.0) - bot_reserve
		auto_finish_btn.offset_bottom = -(bar_h + 8.0) - bot_reserve
	if reset_zoom_btn:
		reset_zoom_btn.offset_top = -(bar_h + 48.0) - bot_reserve
		reset_zoom_btn.offset_bottom = -(bar_h + 8.0) - bot_reserve

func show_toast(message: String, duration: float = 2.8) -> void:
	if not toast_panel or not toast_label:
		return
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	toast_label.text = message
	toast_panel.show()
	toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast_panel, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.3)
	_toast_tween.tween_callback(func():
		if is_instance_valid(toast_panel):
			toast_panel.hide()
	)

func _process(delta: float) -> void:
	if is_game_active:
		elapsed_time += delta
		var minutes = int(elapsed_time) / 60
		var seconds = int(elapsed_time) % 60
		var t_lbl = timer_label if timer_label != null else get_node_or_null("TopBar/HBox/TimerLabel") as Label
		if t_lbl:
			t_lbl.text = "%02d:%02d" % [minutes, seconds]

func start_level(level_id: int) -> void:
	current_level_id = level_id
	elapsed_time = 0.0
	moves_count = 0
	is_game_active = true
	_used_assist_in_level = false
	_onboarding_steps_remaining = 0
	
	var p_modal = _get_modal("Modals/PauseModal")
	if p_modal: p_modal.hide()
	var v_modal = _get_modal("Modals/VictoryModal")
	if v_modal: v_modal.hide()
	var n_modal = _get_modal("Modals/NoMovesModal")
	if n_modal: n_modal.hide()
	var t_modal = _get_modal("Modals/TutorialModal")
	if t_modal: t_modal.hide()
	var f_modal = _get_modal("Modals/FeedbackModal")
	if f_modal: f_modal.hide()
	var backdrop = get_node_or_null("Modals/ModalBackdrop") as Control
	if backdrop: backdrop.hide()
	if auto_finish_btn: auto_finish_btn.hide()
	if reset_zoom_btn: reset_zoom_btn.hide()
	if combo_label: combo_label.hide()
	if pulse_card: pulse_card.hide()
	
	var gm_node = _gm()
	var is_daily = gm_node.is_daily_challenge if gm_node else false
	var seed_offset = gm_node.daily_seed_offset if (gm_node and is_daily) else 0
	
	var bv = _get_board_view()
	if bv:
		bv.setup_level(level_id, seed_offset)
	
	var am = _am()
	if am and am.has_method("play_music_for_level"):
		am.play_music_for_level(level_id, is_daily)
	
	var lm = _lm()
	var layout = BoardLayout.get_layout_by_id(level_id)
	var layout_name = layout.name
	var l_lbl = level_label if level_label != null else get_node_or_null("TopBar/HBox/LevelTitle") as Label
	if l_lbl:
		if is_daily:
			l_lbl.text = "Daily: %s" % layout_name
		elif BoardLayout.is_extra_hard_level(level_id):
			l_lbl.text = "EX Lv.%d: %s" % [level_id, layout_name]
		else:
			var prefix = lm.format_text("LEVEL_LABEL", [level_id]) if lm else "Level %d" % level_id
			l_lbl.text = "%s: %s" % [prefix, layout_name]
	var t_lbl = timer_label if timer_label != null else get_node_or_null("TopBar/HBox/TimerLabel") as Label
	if t_lbl:
		t_lbl.text = "00:00"
		
	_apply_zen_timer_visibility()
	_update_localized_strings()
	_update_tool_button_labels()
	
	# Zero-friction 3-tap Level 1 onboarding OR Extra Hard welcome banner
	var sm = _sm()
	if level_id == 1 and not is_daily and sm and not bool(sm.progress.get("tutorial_completed", false)):
		_onboarding_steps_remaining = 2
		if bv:
			bv.request_hint()
		show_toast("👋 Tap the 2 glowing tiles to make your first Zen match!", 4.5)
	elif BoardLayout.is_extra_hard_level(level_id) and not is_daily:
		var layers = BoardLayout.get_max_layer_count(layout)
		show_toast("🔥 %s Extra Hard • %d Layers • %d Tiles — No hints = 🏅 Gold Seal!" % [layout.tier, layers, layout.positions.size()], 3.6)

func _update_tool_button_labels() -> void:
	var sm = _sm()
	var lm = _lm()
	var hints_left = int(sm.progress.get("hints_remaining", 5)) if sm else 5
	var shuffles_left = int(sm.progress.get("shuffles_remaining", 3)) if sm else 3
	
	var h_btn = hint_btn if hint_btn != null else get_node_or_null("BottomBar/HBox/HintBtn") as Button
	if h_btn:
		if hints_left > 0:
			h_btn.text = "Hint (%d)" % hints_left
		else:
			h_btn.text = "+3 Hints"
			
	var sh_btn = get_node_or_null("Modals/NoMovesModal/Scroll/VBox/ShuffleModalBtn") as Button
	if sh_btn:
		var base_shuf = lm.get_text("BTN_SHUFFLE_BOARD", "🔀 Shuffle Board") if lm else "🔀 Shuffle Board"
		if shuffles_left > 0:
			sh_btn.text = "%s (%d)" % [base_shuf, shuffles_left]
		else:
			sh_btn.text = lm.get_text("BTN_SHUFFLE_AD", "🔀 Shuffle (Watch Ad 🎬)") if lm else "🔀 Shuffle (Watch Ad 🎬)"

func _update_localized_strings() -> void:
	var lm = _lm()
	if not lm:
		return
		
	var p_btn = pause_btn if pause_btn != null else get_node_or_null("TopBar/HBox/PauseBtn") as Button
	if p_btn: p_btn.text = "Menu"
	
	var u_btn = undo_btn if undo_btn != null else get_node_or_null("BottomBar/HBox/UndoBtn") as Button
	if u_btn: u_btn.text = "Undo"
	
	var r_btn = restart_btn if restart_btn != null else get_node_or_null("BottomBar/HBox/RestartBtn") as Button
	if r_btn: r_btn.text = "Restart"
	
	if auto_finish_btn:
		auto_finish_btn.text = lm.get_text("BTN_AUTO_FINISH", "✨ Auto-Finish Board")
	
	# Pause Modal
	var pt = get_node_or_null("Modals/PauseModal/Scroll/VBox/Title") as Label
	if pt: pt.text = lm.get_text("PAUSE_TITLE", "Game Paused")
	var res_btn = get_node_or_null("Modals/PauseModal/Scroll/VBox/ResumeBtn") as Button
	if res_btn: res_btn.text = lm.get_text("BTN_RESUME", "▶ Resume")
	var rst_btn = get_node_or_null("Modals/PauseModal/Scroll/VBox/RestartLevelBtn") as Button
	if rst_btn: rst_btn.text = lm.get_text("BTN_RESTART_LEVEL", "🔄 Restart Level")
	var guide_btn = get_node_or_null("Modals/PauseModal/Scroll/VBox/GuideBtn") as Button
	if guide_btn: guide_btn.text = lm.get_text("BTN_HOW_TO_PLAY", "📖 Tile Guide & Rules")
	var p_menu_btn = get_node_or_null("Modals/PauseModal/Scroll/VBox/MenuBtn") as Button
	if p_menu_btn: p_menu_btn.text = lm.get_text("BTN_RETURN_MENU", "🏠 Return to Menu")
	
	# Victory Modal
	var vt = get_node_or_null("Modals/VictoryModal/RootVBox/Title") as Label
	if vt: vt.text = lm.get_text("VICTORY_TITLE", "Garden Cleared!")
	var nxt_btn = get_node_or_null("Modals/VictoryModal/RootVBox/NextLevelBtn") as Button
	if nxt_btn: nxt_btn.text = lm.get_text("BTN_NEXT_LEVEL", "Next Level ▶")
	var share_btn = get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/ShareBtn") as Button
	if share_btn: share_btn.text = lm.get_text("BTN_SHARE_RESULT", "Share Result")
	var v_menu_btn = get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/VicMenuBtn") as Button
	if v_menu_btn: v_menu_btn.text = lm.get_text("BTN_RETURN_MENU", "Return to Menu")
	
	# No Moves Modal
	var nmt = get_node_or_null("Modals/NoMovesModal/Scroll/VBox/Title") as Label
	if nmt: nmt.text = lm.get_text("NO_MOVES_TITLE", "No Moves Remaining")
	var nmd = get_node_or_null("Modals/NoMovesModal/Scroll/VBox/Desc") as Label
	if nmd: nmd.text = lm.get_text("NO_MOVES_DESC")
	var umb = get_node_or_null("Modals/NoMovesModal/Scroll/VBox/UndoModalBtn") as Button
	if umb: umb.text = lm.get_text("BTN_UNDO_MOVE", "↶ Undo Last Move")
	var rst_mb = get_node_or_null("Modals/NoMovesModal/Scroll/VBox/RestartModalBtn") as Button
	if rst_mb: rst_mb.text = lm.get_text("BTN_RESTART_LEVEL", "Restart Level")
	var mnu_mb = get_node_or_null("Modals/NoMovesModal/Scroll/VBox/MenuModalBtn") as Button
	if mnu_mb: mnu_mb.text = lm.get_text("BTN_RETURN_MENU", "Return to Menu")
	
	# Counters
	var p_lbl = pairs_label if pairs_label != null else get_node_or_null("TopBar/HBox/PairsLabel") as Label
	if p_lbl:
		p_lbl.text = lm.format_text("HUD_PAIRS_LEFT", [remaining_pairs])
		
	var m_lbl = moves_label if moves_label != null else get_node_or_null("TopBar/HBox/MovesLabel") as Label
	if m_lbl:
		m_lbl.text = lm.format_text("HUD_MOVES", [moves_count])
		
	_update_tool_button_labels()

func _on_language_changed_signal(_new_code: String) -> void:
	_update_localized_strings()
	var lm = _lm()
	var layout_name = BoardLayout.get_layout_by_id(current_level_id).name
	var l_lbl = level_label if level_label != null else get_node_or_null("TopBar/HBox/LevelTitle") as Label
	if l_lbl:
		var prefix = lm.format_text("LEVEL_LABEL", [current_level_id]) if lm else "Level %d" % current_level_id
		l_lbl.text = "%s: %s" % [prefix, layout_name]

func _refresh_pairs_label() -> void:
	var lm = _lm()
	var rlm = _get_autoload("ResponsiveLayoutManager")
	var vp_w = rlm.get_effective_viewport_size(self).x if (rlm and rlm.has_method("get_effective_viewport_size")) else 1280.0
	var p_lbl = pairs_label if pairs_label != null else get_node_or_null("TopBar/HBox/PairsLabel") as Label
	if p_lbl:
		if vp_w < 600.0:
			p_lbl.text = "%d Pairs" % remaining_pairs
		elif lm:
			p_lbl.text = lm.format_text("HUD_PAIRS_LEFT", [remaining_pairs])
		else:
			p_lbl.text = "%d Pairs Left" % remaining_pairs

func _on_pairs_changed(remaining: int) -> void:
	remaining_pairs = remaining
	_refresh_pairs_label()

func _on_move_made(moves: int) -> void:
	moves_count = moves
	var lm = _lm()
	var m_lbl = moves_label if moves_label != null else get_node_or_null("TopBar/HBox/MovesLabel") as Label
	if m_lbl:
		if lm:
			m_lbl.text = lm.format_text("HUD_MOVES", [moves])
		else:
			m_lbl.text = "Moves: %d" % moves
	# Interactive 3-tap Level 1 Onboarding step progression
	if _onboarding_steps_remaining > 0 and moves > 0:
		_onboarding_steps_remaining -= 1
		var bv = _get_board_view()
		if _onboarding_steps_remaining > 0:
			if bv: bv.request_hint()
			show_toast("✨ Great match! Now clear the next highlighted pair!", 3.5)
		else:
			var sm = _sm()
			if sm:
				sm.progress["tutorial_completed"] = true
				sm.save_data()
			show_toast("🌸 You've got it! Match open pairs to clear the garden!", 3.2)

func _on_blocked_tile_tapped(reason: String) -> void:
	var now = Time.get_ticks_msec()
	if now - _last_blocked_toast_msec >= 3800:
		_last_blocked_toast_msec = now
		show_toast("🔒 " + reason, 2.2)

func _update_zoom_toggle_btn(base_fit: float, zoom_val: float) -> void:
	if not reset_zoom_btn:
		return
	if not is_game_active:
		reset_zoom_btn.visible = false
		return
	if zoom_val > 1.05:
		reset_zoom_btn.text = "1× Fit"
		reset_zoom_btn.visible = true
	elif base_fit < 0.68:
		reset_zoom_btn.text = "Zoom In +"
		reset_zoom_btn.visible = true
	else:
		reset_zoom_btn.visible = false

func _on_user_zoom_changed(zoom_val: float) -> void:
	var bv = _get_board_view()
	var bf = bv.last_base_fit_scale if bv else 1.0
	_update_zoom_toggle_btn(bf, zoom_val)

func _on_board_scale_changed(base_fit: float, zoom_val: float) -> void:
	_update_zoom_toggle_btn(base_fit, zoom_val)

func _on_reset_zoom_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var bv = _get_board_view()
	if not bv:
		return
	if bv.user_zoom > 1.05:
		bv.reset_user_zoom()
	else:
		bv.set_user_zoom(1.65, true)
		show_toast("Drag with 1 finger to pan • Tap '1× Fit' anytime", 2.6)

func _on_combo_changed(combo_val: int, _max_combo: int) -> void:
	if not combo_label:
		return
	if combo_val >= 2:
		combo_label.text = "✨ Flow x%d!" % combo_val
		combo_label.show()
	else:
		combo_label.hide()

func _on_auto_finish_available_changed(avail: bool) -> void:
	if not auto_finish_btn:
		return
	if avail and is_game_active:
		auto_finish_btn.show()
	else:
		auto_finish_btn.hide()

func _on_auto_finish_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var bv = _get_board_view()
	if bv and bv.has_method("start_auto_finish"):
		bv.start_auto_finish()

func _on_board_cleared() -> void:
	is_game_active = false
	if auto_finish_btn: auto_finish_btn.hide()
	var minutes = int(elapsed_time) / 60
	var seconds = int(elapsed_time) % 60
	_last_victory_time_str = "%02d:%02d" % [minutes, seconds]
	var vt_lbl = victory_time_label if victory_time_label != null else get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/StatsBox/TimeVal") as Label
	if vt_lbl: vt_lbl.text = _last_victory_time_str
	var vm_lbl = victory_moves_label if victory_moves_label != null else get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/StatsBox/MovesVal") as Label
	if vm_lbl: vm_lbl.text = str(moves_count)
	
	var sm = _sm()
	var zen_mode = bool(sm.get_setting("zen_mode_hide_timer", false)) if sm else false
	var stars = 3
	if not zen_mode:
		if elapsed_time > 300:
			stars = 2
		if elapsed_time > 600:
			stars = 1
	var s_lbl = star_label if star_label != null else get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/StarLabel") as Label
	if s_lbl: s_lbl.text = "★".repeat(stars) + "☆".repeat(3 - stars)
	
	var lm = _lm()
	var gm = _gm()
	var bv = _get_board_view()
	var lvl_id = bv.current_level_id if bv else current_level_id
	_last_victory_max_combo = bv.max_combo_in_level if bv else 0
	_last_victory_pure_seal = (not _used_assist_in_level) and (lvl_id >= 81) and not (gm and gm.is_daily_challenge)
	
	if sm and bv:
		if gm and gm.is_daily_challenge:
			sm.record_daily_challenge_completed(gm.daily_date_string)
		else:
			sm.record_level_completion(lvl_id, elapsed_time, moves_count, stars, _used_assist_in_level)
			
	if loyalty_reward_label and sm and sm.has_method("get_loyalty_info"):
		var li = sm.get_loyalty_info()
		if _last_victory_pure_seal:
			loyalty_reward_label.text = "🏅 Pure Gold Seal! +35 🌸 Petals (%s %s)" % [li["tier_icon"], li["tier_name"]]
		elif gm and gm.is_daily_challenge:
			loyalty_reward_label.text = "🌸 +25 Daily Zen Petals (%d Total • %s)" % [int(li["petals"]), li["tier_name"]]
		else:
			var earned = 20 if lvl_id >= 81 else 10
			loyalty_reward_label.text = "🌸 +%d Zen Petals (%d Total • %s %s)" % [earned, int(li["petals"]), li["tier_icon"], li["tier_name"]]
			
	# Contextual Customer Feedback Pulse on milestone levels
	if pulse_card and sm and sm.has_method("should_show_level_pulse"):
		pulse_card.visible = sm.should_show_level_pulse(lvl_id)
		
	var ads = _ads()
	if ads and ads.has_method("record_level_cleared_for_ads"):
		ads.record_level_cleared_for_ads()
		
	# Populate Percentile Ranking & Social Comparison
	var p_title_lbl = get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/PercentileCard/PVBox/PercentileTitle") as Label
	var p_score_lbl = get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/PercentileCard/PVBox/PercentileScore") as Label
	var p_desc_lbl = get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/PercentileCard/PVBox/PercentileDesc") as Label
	
	var p_data = sm.calculate_percentile(elapsed_time, moves_count, stars) if sm else {
		"percentile": 94.6,
		"percentile_str": "94.6%",
		"title": "Breezy Master",
		"desc": "Smooth on the surface, all skill underneath!"
	}
	_last_victory_percentile_str = str(p_data["percentile_str"])
	if p_title_lbl:
		var combo_tag = " • ✨ Max Flow x%d" % _last_victory_max_combo if _last_victory_max_combo >= 2 else ""
		p_title_lbl.text = "🏆 %s%s" % [p_data["title"], combo_tag]
	if p_score_lbl:
		var raw_str = lm.get_text("VIC_TOPPED_PLAYERS") if lm else "You topped %s of players!"
		p_score_lbl.text = raw_str % p_data["percentile_str"]
	if p_desc_lbl:
		p_desc_lbl.text = p_data["desc"]
		
	# Populate Milestone Level Chest
	var chest_lbl = get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/ChestBox/ChestLabel") as Label
	var chest_bar = get_node_or_null("Modals/VictoryModal/RootVBox/Scroll/VBox/ChestBox/ChestProgressBar") as ProgressBar
	var c_data = sm.get_chest_milestone_info(lvl_id) if sm else {
		"current": 1,
		"goal": 5,
		"is_milestone": false,
		"milestone_level": 5
	}
	if chest_bar:
		chest_bar.max_value = c_data["goal"]
		chest_bar.value = c_data["current"]
	if chest_lbl:
		if gm and gm.is_daily_challenge:
			chest_lbl.text = "📅 Daily Challenge Cleared! +2 Hints Added"
		elif c_data["is_milestone"]:
			chest_lbl.text = lm.get_text("VIC_CHEST_READY", "Milestone Chest Unlocked! +3 Hints") if lm else "Milestone Chest Unlocked! +3 Hints"
			if sm:
				sm.progress["hints_remaining"] = int(sm.progress.get("hints_remaining", 5)) + 3
				sm.progress["shuffles_remaining"] = int(sm.progress.get("shuffles_remaining", 3)) + 1
				sm.save_data()
		else:
			var chest_fmt = lm.get_text("VIC_CHEST_UNLOCK") if lm else "Milestone Chest: Level %d (%d/%d)"
			chest_lbl.text = "🎁 " + (chest_fmt % [c_data["milestone_level"], c_data["current"], c_data["goal"]])
		
	var nxt_btn = get_node_or_null("Modals/VictoryModal/RootVBox/NextLevelBtn") as Button
	if nxt_btn:
		if lvl_id >= BoardLayout.MAX_CAMPAIGN_LEVEL:
			nxt_btn.text = "♾️ Endless Level %d ▶" % (lvl_id + 1)
		elif lvl_id == 80:
			nxt_btn.text = "🔥 Enter Extra Hard (Lv. 81) ▶"
		else:
			nxt_btn.text = lm.get_text("BTN_NEXT_LEVEL", "Next Level ▶") if lm else "Next Level ▶"

	var v_modal = _get_modal("Modals/VictoryModal")
	if v_modal:
		_show_modal(v_modal)
		MatchVFX.spawn_victory_celebration(self)
		v_modal.modulate.a = 0.0
		var tw = create_tween()
		tw.tween_property(v_modal, "modulate:a", 1.0, 0.3)
		var am = _am()
		if am and am.has_method("play_victory_music"):
			am.play_victory_music(c_data.get("is_milestone", false))
			
	# Prompt Google Play In-App Review at peak satisfaction milestones (Level 5, 15, 30, etc.)
	var pm = _pm()
	if pm and pm.has_method("request_in_app_review_if_eligible"):
		pm.request_in_app_review_if_eligible(lvl_id, bool(c_data.get("is_milestone", false)))

func _on_share_result_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var pm = _pm()
	if pm and pm.has_method("share_victory"):
		pm.share_victory(current_level_id, _last_victory_time_str, _last_victory_percentile_str, _last_victory_max_combo, _last_victory_pure_seal)
		if not pm.is_plugin_available:
			show_toast("📋 Victory card copied to clipboard — ready to share!")
	else:
		show_toast("📤 Share your Zen Mahjong victory with friends!")

func _on_pulse_love_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm and sm.has_method("mark_level_pulse_shown"):
		sm.mark_level_pulse_shown(current_level_id)
	if pulse_card:
		pulse_card.hide()
	show_toast("🌸 Thank you! Your support means the world to EmberByte Studios!")
	var pm = _pm()
	if pm and pm.has_method("request_in_app_review_if_eligible"):
		pm.request_in_app_review_if_eligible(current_level_id, true)

func _on_pulse_suggest_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm and sm.has_method("mark_level_pulse_shown"):
		sm.mark_level_pulse_shown(current_level_id)
	if pulse_card:
		pulse_card.hide()
	var f_modal = _get_modal("Modals/FeedbackModal")
	if f_modal:
		if f_modal.has_method("open_with_preset"):
			f_modal.open_with_preset(2, "Feedback on Level %d: " % current_level_id)
		_show_modal(f_modal)

func _on_ask_support_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var f_modal = _get_modal("Modals/FeedbackModal")
	if f_modal:
		if f_modal.has_method("open_with_preset"):
			f_modal.open_with_preset(0, "")
		_show_modal(f_modal)

func _on_feedback_closed() -> void:
	var f_modal = _get_modal("Modals/FeedbackModal")
	_hide_modal(f_modal)

func _on_no_moves_left() -> void:
	var am = _am()
	if am:
		am.play_sfx("tile_invalid")
	_update_tool_button_labels()
	var n_modal = _get_modal("Modals/NoMovesModal")
	if n_modal:
		_show_modal(n_modal)
		n_modal.modulate.a = 0.0
		var tw = create_tween()
		tw.tween_property(n_modal, "modulate:a", 1.0, 0.25)

# --- Modal Management ---

func _show_modal(modal: Control) -> void:
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	if toast_panel:
		toast_panel.hide()
	# Ensure only one modal is visible at a time (no stacked windows)
	for m_path in ["Modals/PauseModal", "Modals/VictoryModal", "Modals/NoMovesModal", "Modals/TutorialModal", "Modals/FeedbackModal"]:
		var m = _get_modal(m_path)
		if m and m != modal:
			m.hide()
	var backdrop = get_node_or_null("Modals/ModalBackdrop") as Control
	if backdrop:
		backdrop.show()
	_apply_responsive_layout()
	if modal:
		modal.show()
	var bv = _get_board_view()
	if bv:
		bv.is_interactive = false

func _hide_modal(modal: Control) -> void:
	if modal:
		modal.hide()
	var p_modal = _get_modal("Modals/PauseModal")
	var v_modal = _get_modal("Modals/VictoryModal")
	var n_modal = _get_modal("Modals/NoMovesModal")
	var t_modal = _get_modal("Modals/TutorialModal")
	var f_modal = _get_modal("Modals/FeedbackModal")
	var any_open = (p_modal and p_modal.visible) or (v_modal and v_modal.visible) or (n_modal and n_modal.visible) or (t_modal and t_modal.visible) or (f_modal and f_modal.visible)
	if not any_open:
		var backdrop = get_node_or_null("Modals/ModalBackdrop") as Control
		if backdrop:
			backdrop.hide()
		var bv = _get_board_view()
		if bv and is_game_active:
			bv.is_interactive = true

func _on_tutorial_closed() -> void:
	var t_modal = _get_modal("Modals/TutorialModal")
	_hide_modal(t_modal)

# --- Button Handlers ---

func _on_undo_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var bv = _get_board_view()
	if bv:
		bv.undo_move()
	var n_modal = _get_modal("Modals/NoMovesModal")
	if n_modal and n_modal.visible:
		_hide_modal(n_modal)

func _on_hint_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var bv = _get_board_view()
	# Never waste a hint if a matching pair is already highlighted on the board!
	if bv and bv.has_method("has_active_hint") and bv.has_active_hint():
		if bv.has_method("pulse_active_hint"):
			bv.pulse_active_hint()
		if am:
			am.play_sfx("hint")
		show_toast("Matching pair is already highlighted in green!", 2.2)
		return
	var sm = _sm()
	var hints_left = int(sm.progress.get("hints_remaining", 5)) if sm else 5
	if hints_left <= 0:
		var ads = _ads()
		if ads:
			ads.show_rewarded_for_hints(
				func(_type: String, amount: int):
					if sm:
						sm.progress["hints_remaining"] = int(sm.progress.get("hints_remaining", 0)) + max(0, amount - 1)
						sm.save_data()
					_update_tool_button_labels()
					_apply_hint_on_board(),
				func(reason: String):
					if reason == "offline":
						show_toast("Connect to the internet to watch a short video for +3 Hints")
					else:
						show_toast("Video ad is still loading — please try again in a moment.")
			)
			return
			
	if sm:
		sm.progress["hints_remaining"] = max(0, hints_left - 1)
		sm.save_data()
	_update_tool_button_labels()
	_apply_hint_on_board()

func _apply_hint_on_board() -> void:
	_used_assist_in_level = true
	var bv = _get_board_view()
	if bv and not bv.request_hint():
		var n_modal = _get_modal("Modals/NoMovesModal")
		if n_modal:
			_show_modal(n_modal)

func _on_shuffle_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	var lm = _lm()
	var shuffles_left = int(sm.progress.get("shuffles_remaining", 3)) if sm else 3
	if shuffles_left <= 0:
		var ads = _ads()
		if ads:
			ads.show_rewarded_ad("Shuffle", 1,
				func(_type: String, _amount: int):
					_execute_board_shuffle(),
				func(reason: String):
					if reason == "offline":
						show_toast("Connect to the internet to watch a short video for a Shuffle!")
					else:
						show_toast("Video ad is still loading — please try again in a moment.")
			)
			return
	else:
		if sm:
			sm.progress["shuffles_remaining"] = max(0, shuffles_left - 1)
			sm.save_data()
		_execute_board_shuffle()

func _execute_board_shuffle() -> void:
	_used_assist_in_level = true
	var bv = _get_board_view()
	if bv and bv.shuffle_remaining_tiles():
		var n_modal = _get_modal("Modals/NoMovesModal")
		if n_modal and n_modal.visible:
			_hide_modal(n_modal)
		_update_tool_button_labels()
		show_toast("🔀 Remaining tiles reshuffled into a fresh solvable layout!")

func _on_restart_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	elapsed_time = 0.0
	moves_count = 0
	is_game_active = true
	_used_assist_in_level = false
	var p_modal = _get_modal("Modals/PauseModal")
	if p_modal: _hide_modal(p_modal)
	var v_modal = _get_modal("Modals/VictoryModal")
	if v_modal: _hide_modal(v_modal)
	var n_modal = _get_modal("Modals/NoMovesModal")
	if n_modal: _hide_modal(n_modal)
	var t_modal = _get_modal("Modals/TutorialModal")
	if t_modal: _hide_modal(t_modal)
	var backdrop = get_node_or_null("Modals/ModalBackdrop") as Control
	if backdrop: backdrop.hide()
	if auto_finish_btn: auto_finish_btn.hide()
	if combo_label: combo_label.hide()
	var t_lbl = timer_label if timer_label != null else get_node_or_null("TopBar/HBox/TimerLabel") as Label
	if t_lbl:
		t_lbl.text = "00:00"
	var bv = _get_board_view()
	if bv:
		bv.restart_level()
		bv.is_interactive = true
		
	var gm_node = _gm()
	if am and am.has_method("play_music_for_level"):
		var is_daily = gm_node.is_daily_challenge if gm_node else false
		am.play_music_for_level(current_level_id, is_daily)

func _on_pause_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	is_game_active = false
	var p_modal = _get_modal("Modals/PauseModal")
	if p_modal:
		_show_modal(p_modal)

func _on_resume_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	is_game_active = true
	var p_modal = _get_modal("Modals/PauseModal")
	if p_modal:
		_hide_modal(p_modal)

func _on_guide_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var t_modal = _get_modal("Modals/TutorialModal")
	if t_modal:
		_show_modal(t_modal)
		t_modal.modulate.a = 0.0
		var tw = create_tween()
		tw.tween_property(t_modal, "modulate:a", 1.0, 0.2)

func _on_next_level_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var bv = _get_board_view()
	var current_id = bv.current_level_id if bv else current_level_id
	var next_id = current_id + 1
	var gm = _gm()
	if gm:
		gm.is_daily_challenge = false
		gm.daily_seed_offset = 0
		gm.active_level_id = next_id
	start_level(next_id)

func _on_menu_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
		if am.has_method("play_menu_music"):
			am.play_menu_music()
	var gm = _gm()
	if gm:
		gm.return_to_main_menu()
	else:
		get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn")
