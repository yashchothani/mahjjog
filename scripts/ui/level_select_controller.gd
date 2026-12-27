extends Control

## Controller for the 200-Level Selection screen across 8 difficulty tiers
## (including Extra Hard Tiers 5–8: Levels 81–200) plus Endless Mode (201+).
## Dynamically adapts grid columns & card sizes for Phones (Portrait/Landscape) and Tablets.

const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")

@onready var background_rect: TextureRect = $Background
@onready var top_bar: PanelContainer = $TopBar
@onready var tier_scroll: ScrollContainer = $TierScroll
@onready var level_scroll: ScrollContainer = $ScrollContainer
@onready var grid_container: GridContainer = $ScrollContainer/Center/VBox/GridContainer
@onready var back_btn: Button = $TopBar/HBox/BackBtn
@onready var title_label: Label = $TopBar/HBox/Title
@onready var jump_current_btn: Button = get_node_or_null("TopBar/HBox/JumpCurrentBtn") as Button
@onready var endless_btn: Button = get_node_or_null("TopBar/HBox/EndlessBtn") as Button

@onready var tier_btn_all: Button = $TierScroll/TierBar/TierBtnAll
@onready var tier_btn_novice: Button = $TierScroll/TierBar/TierBtnNovice
@onready var tier_btn_adept: Button = $TierScroll/TierBar/TierBtnAdept
@onready var tier_btn_master: Button = $TierScroll/TierBar/TierBtnMaster
@onready var tier_btn_grandmaster: Button = $TierScroll/TierBar/TierBtnGrandmaster
@onready var tier_btn_mythic: Button = $TierScroll/TierBar/TierBtnMythic
@onready var tier_btn_celestial: Button = $TierScroll/TierBar/TierBtnCelestial
@onready var tier_btn_dragon: Button = $TierScroll/TierBar/TierBtnDragon
@onready var tier_btn_sovereign: Button = $TierScroll/TierBar/TierBtnSovereign

var current_tier_filter: String = "all" # all, novice, adept, master, grandmaster, mythic, celestial, dragon, sovereign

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
	_apply_imperial_styling()
	_setup_tier_buttons()
	_apply_active_theme()
	_apply_responsive_layout()
	_update_localized_headers()
	_style_tier_tabs()
	_populate_levels()
	
	var am = _am()
	if am and am.has_method("play_menu_music"):
		am.play_menu_music()
		
	var ads = _get_autoload("AdsManager")
	if ads and ads.has_method("ensure_banner_visible"):
		ads.ensure_banner_visible(false)
	
	var lm = _lm()
	if lm and lm.has_signal("language_changed"):
		if not lm.language_changed.is_connected(_on_language_changed_signal):
			lm.language_changed.connect(_on_language_changed_signal)
			
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and not rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.connect(_on_layout_changed)

func _exit_tree() -> void:
	var lm = _lm()
	if lm and lm.has_signal("language_changed") and lm.language_changed.is_connected(_on_language_changed_signal):
		lm.language_changed.disconnect(_on_language_changed_signal)
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.disconnect(_on_layout_changed)

func _on_layout_changed(_profile: String, _sz: Vector2, _insets: Dictionary) -> void:
	_apply_responsive_layout()
	_populate_levels()

func _apply_responsive_layout() -> void:
	var rlm = _get_autoload("ResponsiveLayoutManager")
	var safe = rlm.safe_insets if rlm else {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	var top_pad = float(safe["top"])
	var bot_pad = float(safe["bottom"])
	if top_bar:
		top_bar.offset_top = top_pad
		top_bar.offset_bottom = top_pad + 58.0
	if tier_scroll:
		tier_scroll.offset_top = top_pad + 64.0
		tier_scroll.offset_bottom = top_pad + 112.0
	if level_scroll:
		level_scroll.offset_top = top_pad + 118.0
		level_scroll.offset_bottom = -64.0 - bot_pad
	if grid_container:
		grid_container.columns = rlm.get_level_grid_columns(self) if (rlm and rlm.has_method("get_level_grid_columns")) else 5

func _apply_imperial_styling() -> void:
	ImperialUITheme.apply_imperial_theme(self)
	if top_bar:
		top_bar.add_theme_stylebox_override("panel", ImperialUITheme.make_hud_bar_style(true))
	if title_label:
		ImperialUITheme.apply_display_font(title_label, 21, true)
		title_label.add_theme_color_override("font_color", ImperialUITheme.COL_CHAMPAGNE_TEXT)
	if back_btn:
		ImperialUITheme.style_button(back_btn, "pill")
		ImperialUITheme.attach_button_juice(back_btn, false)
	if jump_current_btn:
		ImperialUITheme.style_button(jump_current_btn, "pill")
		ImperialUITheme.attach_button_juice(jump_current_btn, false)
	if endless_btn:
		ImperialUITheme.style_button(endless_btn, "gold")
		ImperialUITheme.attach_button_juice(endless_btn, false)

func _apply_active_theme() -> void:
	var sm = _sm()
	if background_rect and sm and sm.has_method("get_active_theme_def"):
		var td = sm.get_active_theme_def()
		background_rect.modulate = td.get("bg_tint", Color(1, 1, 1, 1))

func _on_jump_current_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	var cur = clampi(int(sm.progress.get("max_unlocked_level", 1)) if sm else 1, 1, BoardLayout.MAX_CAMPAIGN_LEVEL)
	if cur <= 20: _set_tier_filter("novice")
	elif cur <= 40: _set_tier_filter("adept")
	elif cur <= 60: _set_tier_filter("master")
	elif cur <= 80: _set_tier_filter("grandmaster")
	elif cur <= 110: _set_tier_filter("mythic")
	elif cur <= 140: _set_tier_filter("celestial")
	elif cur <= 170: _set_tier_filter("dragon")
	else: _set_tier_filter("sovereign")

func _on_endless_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var sm = _sm()
	var completed_200 = sm and sm.progress.get("completed_levels", {}).has("200")
	if not completed_200:
		_set_tier_filter("sovereign")
		return
	var gm = _gm()
	if gm and gm.has_method("start_endless_mode"):
		gm.start_endless_mode()
	elif gm:
		gm.start_level(201)

func _setup_tier_buttons() -> void:
	var mapping = {
		"all": tier_btn_all,
		"novice": tier_btn_novice,
		"adept": tier_btn_adept,
		"master": tier_btn_master,
		"grandmaster": tier_btn_grandmaster,
		"mythic": tier_btn_mythic,
		"celestial": tier_btn_celestial,
		"dragon": tier_btn_dragon,
		"sovereign": tier_btn_sovereign
	}
	for key in mapping.keys():
		var btn = mapping[key] as Button
		if btn:
			for conn in btn.pressed.get_connections():
				btn.pressed.disconnect(conn.callable)
			btn.pressed.connect(func(): _set_tier_filter(key))

func _set_tier_filter(filter_key: String) -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	current_tier_filter = filter_key
	_style_tier_tabs()
	_populate_levels()
	if level_scroll:
		level_scroll.scroll_vertical = 0

func _style_tier_tabs() -> void:
	var tabs = {
		"all": tier_btn_all,
		"novice": tier_btn_novice,
		"adept": tier_btn_adept,
		"master": tier_btn_master,
		"grandmaster": tier_btn_grandmaster,
		"mythic": tier_btn_mythic,
		"celestial": tier_btn_celestial,
		"dragon": tier_btn_dragon,
		"sovereign": tier_btn_sovereign
	}
	var extra_hard_keys = ["mythic", "celestial", "dragon", "sovereign"]
	for key in tabs.keys():
		var btn = tabs[key] as Button
		if btn == null: continue
		var is_active = (current_tier_filter == key)
		var is_extra = extra_hard_keys.has(key)
		var sb = StyleBoxFlat.new()
		sb.corner_radius_top_left = 10
		sb.corner_radius_top_right = 10
		sb.corner_radius_bottom_right = 10
		sb.corner_radius_bottom_left = 10
		sb.content_margin_left = 10.0
		sb.content_margin_right = 10.0
		
		if is_active:
			if is_extra:
				sb.bg_color = Color(0.54, 0.14, 0.16, 0.96) if key != "sovereign" else Color(0.32, 0.22, 0.08, 0.98)
			elif key == "grandmaster":
				sb.bg_color = Color(0.35, 0.15, 0.45, 0.95)
			else:
				sb.bg_color = Color(0.18, 0.44, 0.30, 0.96)
			sb.border_width_left = 2
			sb.border_width_top = 2
			sb.border_width_right = 2
			sb.border_width_bottom = 2
			sb.border_color = Color(0.98, 0.86, 0.40, 1.0)
			btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
		else:
			sb.bg_color = Color(0.16, 0.07, 0.08, 0.85) if is_extra else Color(0.06, 0.14, 0.10, 0.82)
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.border_color = Color(0.85, 0.38, 0.32, 0.45) if is_extra else Color(0.5, 0.5, 0.5, 0.32)
			btn.add_theme_color_override("font_color", Color(0.94, 0.78, 0.72) if is_extra else Color(0.75, 0.78, 0.75))
			
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)

func _update_localized_headers() -> void:
	var lm = _lm()
	var b_btn = back_btn if back_btn != null else get_node_or_null("TopBar/HBox/BackBtn") as Button
	var t_lbl = title_label if title_label != null else get_node_or_null("TopBar/HBox/Title") as Label
	if lm:
		if b_btn: b_btn.text = lm.get_text("BTN_BACK_SHORT", "◀ Menu")
		if t_lbl: t_lbl.text = "Garden Levels (1 - 200)"
		if tier_btn_all: tier_btn_all.text = "All (1-200)"
		if tier_btn_novice: tier_btn_novice.text = lm.get_text("TIER_NOVICE", "🌿 Novice (1-20)")
		if tier_btn_adept: tier_btn_adept.text = lm.get_text("TIER_ADEPT", "🎋 Adept (21-40)")
		if tier_btn_master: tier_btn_master.text = lm.get_text("TIER_MASTER", "🥋 Master (41-60)")
		if tier_btn_grandmaster: tier_btn_grandmaster.text = lm.get_text("TIER_GRANDMASTER", "🧠 High IQ (61-80)")

func _on_language_changed_signal(_new_code: String) -> void:
	_update_localized_headers()
	_populate_levels()

func _populate_levels() -> void:
	var grid = grid_container if grid_container != null else get_node_or_null("ScrollContainer/Center/VBox/GridContainer") as GridContainer
	if grid == null:
		return
		
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
		
	var rlm = _get_autoload("ResponsiveLayoutManager")
	var cols = rlm.get_level_grid_columns(self) if (rlm and rlm.has_method("get_level_grid_columns")) else 5
	grid.columns = cols
	var vp_w = rlm.get_effective_viewport_size(self).x if (rlm and rlm.has_method("get_effective_viewport_size")) else 1280.0
	var card_w = clampf((vp_w - 44.0 - float(cols - 1) * 12.0) / float(cols), 156.0, 215.0)
	var card_h = 108.0 if cols <= 2 else 100.0
	
	var sm = _sm()
	var lm = _lm()
	var max_unlocked = sm.progress.get("max_unlocked_level", 1) if sm else 1
	var completed_dict = sm.progress.get("completed_levels", {}) if sm else {}
	
	var start_lvl = 1
	var end_lvl = BoardLayout.MAX_CAMPAIGN_LEVEL
	match current_tier_filter:
		"novice": start_lvl = 1; end_lvl = 20
		"adept": start_lvl = 21; end_lvl = 40
		"master": start_lvl = 41; end_lvl = 60
		"grandmaster": start_lvl = 61; end_lvl = 80
		"mythic": start_lvl = 81; end_lvl = 110
		"celestial": start_lvl = 111; end_lvl = 140
		"dragon": start_lvl = 141; end_lvl = 170
		"sovereign": start_lvl = 171; end_lvl = 200
			
	for lvl in range(start_lvl, end_lvl + 1):
		var btn = Button.new()
		btn.custom_minimum_size = Vector2(card_w, card_h)
		btn.add_theme_font_size_override("font_size", 14 if cols <= 2 else 13)
		
		var is_unlocked = lvl <= max_unlocked
		var layout = BoardLayout.get_layout_by_id(lvl)
		var record = completed_dict.get(str(lvl), {})
		var stars = record.get("stars", 0)
		var best_time = record.get("best_time", 0.0)
		var has_seal = sm.has_pure_seal(lvl) if (sm and sm.has_method("has_pure_seal")) else false
		
		var star_str = ""
		for s in range(3):
			star_str += "★" if s < stars else "☆"
		if has_seal:
			star_str += " 🏅"
			
		var time_str = ""
		if best_time > 0:
			var m = int(best_time) / 60
			var sec = int(best_time) % 60
			time_str = "%02d:%02d" % [m, sec]
			
		var lvl_prefix = lm.format_text("LEVEL_LABEL", [lvl]) if lm else "Level %d" % lvl
		var tier_badge = ""
		match layout.tier:
			"Novice": tier_badge = "🌿 Novice"
			"Adept": tier_badge = "🎋 Adept"
			"Master": tier_badge = "🥋 Master"
			"Grandmaster": tier_badge = "🧠 High IQ"
			"Mythic": tier_badge = "🔥 Extra Hard"
			"Celestial": tier_badge = "⚡ Extra Hard"
			"Dragon Lord": tier_badge = "🐉 Extra Hard+"
			"Sovereign": tier_badge = "👑 Supreme"
			
		if is_unlocked:
			btn.text = "%s • %s\n%s (%d)\n%s %s" % [lvl_prefix, tier_badge, layout.name, layout.positions.size(), star_str, time_str]
			btn.pressed.connect(func(): _on_level_selected(lvl))
		else:
			btn.text = "%s • %s\n🔒 Locked" % [lvl_prefix, tier_badge]
			btn.disabled = true
			
		_style_level_button(btn, is_unlocked, stars > 0, layout.tier)
		grid.add_child(btn)

func _style_level_button(btn: Button, is_unlocked: bool, is_completed: bool, tier_name: String) -> void:
	var style = StyleBoxFlat.new()
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_right = 10
	style.corner_radius_bottom_left = 10
	
	var is_extra = tier_name in ["Mythic", "Celestial", "Dragon Lord", "Sovereign"]
	if is_completed:
		if tier_name == "Sovereign":
			style.bg_color = Color(0.28, 0.18, 0.06, 0.96)
			style.border_color = Color(1.0, 0.88, 0.36, 1.0)
		elif is_extra:
			style.bg_color = Color(0.36, 0.10, 0.12, 0.96)
			style.border_color = Color(0.98, 0.78, 0.36, 1.0)
		elif tier_name == "Grandmaster":
			style.bg_color = Color(0.25, 0.12, 0.35, 0.95)
			style.border_color = Color(0.96, 0.85, 0.40, 1.0)
		elif tier_name == "Master":
			style.bg_color = Color(0.22, 0.18, 0.10, 0.95)
			style.border_color = Color(0.92, 0.80, 0.35, 0.9)
		else:
			style.bg_color = Color(0.12, 0.32, 0.22, 0.95)
			style.border_color = Color(0.92, 0.82, 0.45, 0.9)
		style.border_width_left = 2
		style.border_width_top = 2
		style.border_width_right = 2
		style.border_width_bottom = 2
	elif is_unlocked:
		if tier_name == "Sovereign":
			style.bg_color = Color(0.18, 0.12, 0.05, 0.94)
			style.border_color = Color(0.95, 0.76, 0.30, 0.85)
		elif is_extra:
			style.bg_color = Color(0.24, 0.08, 0.10, 0.92)
			style.border_color = Color(0.90, 0.42, 0.34, 0.75)
		elif tier_name == "Grandmaster":
			style.bg_color = Color(0.18, 0.08, 0.26, 0.9)
			style.border_color = Color(0.75, 0.45, 0.85, 0.7)
		elif tier_name == "Master":
			style.bg_color = Color(0.16, 0.12, 0.08, 0.9)
			style.border_color = Color(0.85, 0.65, 0.25, 0.6)
		else:
			style.bg_color = Color(0.08, 0.22, 0.15, 0.9)
			style.border_color = Color(0.83, 0.68, 0.28, 0.5)
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 1
	else:
		style.bg_color = Color(0.10, 0.05, 0.06, 0.75) if is_extra else Color(0.06, 0.10, 0.08, 0.72)
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 1
		style.border_color = Color(0.50, 0.22, 0.20, 0.4) if is_extra else Color(0.3, 0.3, 0.3, 0.4)
		
	btn.add_theme_stylebox_override("normal", style)
	if is_unlocked:
		var hover_st = style.duplicate() as StyleBoxFlat
		hover_st.bg_color = style.bg_color.lightened(0.10)
		hover_st.border_color = ImperialUITheme.COL_GOLD_BRIGHT
		hover_st.shadow_color = Color(0, 0, 0, 0.45)
		hover_st.shadow_size = 6
		btn.add_theme_stylebox_override("hover", hover_st)
		btn.add_theme_stylebox_override("pressed", style)
		ImperialUITheme.attach_button_juice(btn, false)
	style.shadow_color = Color(0, 0, 0, 0.36)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	ImperialUITheme.apply_ui_font(btn, 13, "semibold")
	btn.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86) if is_unlocked else Color(0.55, 0.58, 0.56))

func _on_level_selected(lvl: int) -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var gm = _gm()
	if gm:
		gm.start_level(lvl)
	else:
		get_tree().change_scene_to_file("res://scenes/gameplay/gameplay.tscn")

func _on_back_pressed() -> void:
	var am = _am()
	if am:
		am.play_sfx("button_click")
	var gm = _gm()
	if gm:
		gm.return_to_main_menu()
	else:
		get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn")
