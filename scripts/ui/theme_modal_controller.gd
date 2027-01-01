class_name ThemeModalController
extends PanelContainer

## Controller for the Zen Theme Selector & Rewarded Ad Unlock Modal.

const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")

signal closed
signal theme_selected(theme_id: String)

@onready var close_btn: Button = %CloseBtn
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var theme_grid: GridContainer = %ThemeGrid
@onready var status_label: Label = %StatusLabel

func _get_autoload(autoload_name: String) -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node(autoload_name):
		return tree.root.get_node(autoload_name)
	return null

func _sm() -> Node:
	return _get_autoload("SaveManager")

func _lm() -> Node:
	return _get_autoload("LocalizationManager")

func _am() -> Node:
	return _get_autoload("AudioManager")

func _ads() -> Node:
	return _get_autoload("AdsManager")

func _ready() -> void:
	ImperialUITheme.apply_imperial_theme(self)
	add_theme_stylebox_override("panel", ImperialUITheme.make_modal_panel_style())
	if title_label:
		ImperialUITheme.apply_display_font(title_label, 21, true)
	if close_btn:
		ImperialUITheme.style_button(close_btn, "close")
	if close_btn and not close_btn.pressed.is_connected(_on_close_pressed):
		close_btn.pressed.connect(_on_close_pressed)
	refresh_themes_ui()
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and not rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.connect(_on_layout_changed)

func _exit_tree() -> void:
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.disconnect(_on_layout_changed)

func _on_layout_changed(_profile: String, _sz: Vector2, _insets: Dictionary) -> void:
	if visible:
		refresh_themes_ui()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		refresh_themes_ui()

func refresh_themes_ui() -> void:
	var sm = _sm()
	var lm = _lm()
	if title_label:
		title_label.text = lm.get_text("THEMES_TITLE", "🎨 Zen Garden Themes") if lm else "🎨 Zen Garden Themes"
	if subtitle_label:
		subtitle_label.text = lm.get_text("THEMES_SUBTITLE", "Customize your tiles & atmosphere. Unlock by leveling up or watching a short ad!") if lm else "Customize your tiles & atmosphere."
	if status_label:
		status_label.text = ""
		status_label.visible = false
		
	var grid = theme_grid if is_instance_valid(theme_grid) else get_node_or_null("%ThemeGrid") as GridContainer
	if not grid or not sm:
		return
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_method("get_theme_grid_columns"):
		grid.columns = rlm.get_theme_grid_columns(self)
	if rlm and rlm.has_method("get_modal_size"):
		var sz = rlm.get_modal_size(Vector2(660.0, 500.0), self)
		offset_left = -sz.x * 0.5
		offset_right = sz.x * 0.5
		offset_top = -sz.y * 0.5
		offset_bottom = sz.y * 0.5
		
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
		
	var active_id = sm.get_active_theme_id()
	for td in sm.THEME_DEFS:
		var tid: String = td["id"]
		var is_unlocked = sm.is_theme_unlocked(tid)
		var is_active = (tid == active_id)
		
		var card = PanelContainer.new()
		card.custom_minimum_size = Vector2(180, 118)
		var card_style = StyleBoxFlat.new()
		card_style.bg_color = Color(0.05, 0.14, 0.10, 0.92)
		card_style.corner_radius_top_left = 10
		card_style.corner_radius_top_right = 10
		card_style.corner_radius_bottom_left = 10
		card_style.corner_radius_bottom_right = 10
		card_style.content_margin_left = 10.0
		card_style.content_margin_top = 8.0
		card_style.content_margin_right = 10.0
		card_style.content_margin_bottom = 8.0
		if is_active:
			card_style.border_width_left = 2
			card_style.border_width_top = 2
			card_style.border_width_right = 2
			card_style.border_width_bottom = 2
			card_style.border_color = Color(0.96, 0.86, 0.42, 1.0)
		else:
			card_style.border_width_left = 1
			card_style.border_width_top = 1
			card_style.border_width_right = 1
			card_style.border_width_bottom = 1
			card_style.border_color = td["accent"] * Color(1, 1, 1, 0.45)
		card.add_theme_stylebox_override("panel", card_style)
		
		var vbox = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		card.add_child(vbox)
		
		# Theme swatch strip
		var swatch_bar = ColorRect.new()
		swatch_bar.custom_minimum_size = Vector2(0, 18)
		swatch_bar.color = td["swatch"]
		vbox.add_child(swatch_bar)
		
		var name_lbl = Label.new()
		name_lbl.text = "%s %s" % [td["icon"], td["name"]]
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
		vbox.add_child(name_lbl)
		
		var req_lbl = Label.new()
		req_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		req_lbl.add_theme_font_size_override("font_size", 11)
		if is_active:
			req_lbl.text = lm.get_text("THEME_ACTIVE", "✓ Currently Active") if lm else "✓ Currently Active"
			req_lbl.add_theme_color_override("font_color", Color(0.35, 0.95, 0.55))
		elif is_unlocked:
			req_lbl.text = lm.get_text("THEME_UNLOCKED", "Unlocked") if lm else "Unlocked"
			req_lbl.add_theme_color_override("font_color", Color(0.80, 0.85, 0.78))
		else:
			var req_fmt = lm.get_text("THEME_UNLOCK_LEVEL", "Unlocks at Level %d") if lm else "Unlocks at Level %d"
			req_lbl.text = req_fmt % int(td["unlock_level"])
			req_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.48))
		vbox.add_child(req_lbl)
		
		var action_btn = Button.new()
		action_btn.focus_mode = Control.FOCUS_NONE
		action_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var btn_style = StyleBoxFlat.new()
		btn_style.corner_radius_top_left = 6
		btn_style.corner_radius_top_right = 6
		btn_style.corner_radius_bottom_left = 6
		btn_style.corner_radius_bottom_right = 6
		btn_style.content_margin_top = 4.0
		btn_style.content_margin_bottom = 4.0
		
		if is_active:
			action_btn.text = lm.get_text("THEME_BTN_SELECTED", "✓ Selected") if lm else "✓ Selected"
			action_btn.disabled = true
			btn_style.bg_color = Color(0.18, 0.42, 0.26, 0.85)
		elif is_unlocked:
			action_btn.text = lm.get_text("THEME_BTN_APPLY", "Apply") if lm else "Apply"
			btn_style.bg_color = Color(0.14, 0.34, 0.24, 0.95)
			btn_style.border_width_left = 1
			btn_style.border_width_top = 1
			btn_style.border_width_right = 1
			btn_style.border_width_bottom = 1
			btn_style.border_color = Color(0.90, 0.78, 0.40, 0.8)
			action_btn.pressed.connect(func(): _on_select_theme(tid))
		else:
			action_btn.text = lm.get_text("THEME_BTN_UNLOCK_AD", "🎬 Unlock (Ad)") if lm else "🎬 Unlock (Ad)"
			btn_style.bg_color = Color(0.26, 0.22, 0.08, 0.95)
			btn_style.border_width_left = 1
			btn_style.border_width_top = 1
			btn_style.border_width_right = 1
			btn_style.border_width_bottom = 1
			btn_style.border_color = Color(0.96, 0.82, 0.35, 0.9)
			action_btn.pressed.connect(func(): _on_unlock_theme_via_ad(tid))
			
		action_btn.add_theme_stylebox_override("normal", btn_style)
		action_btn.add_theme_font_size_override("font_size", 12)
		vbox.add_child(action_btn)
		
		grid.add_child(card)

func _on_select_theme(theme_id: String) -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var sm = _sm()
	if sm and sm.select_theme(theme_id):
		theme_selected.emit(theme_id)
		refresh_themes_ui()

func _on_unlock_theme_via_ad(theme_id: String) -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	var ads = _ads()
	var sm = _sm()
	var lm = _lm()
	if not ads:
		_show_status(lm.get_text("AD_OFFLINE_MSG", "🌐 Connect to the internet to watch a short video & unlock!") if lm else "🌐 Connect to internet to unlock!")
		return
	ads.show_rewarded_ad("Theme", 1,
		func(_type: String, _amount: int):
			if sm:
				sm.unlock_theme(theme_id)
				sm.select_theme(theme_id)
			theme_selected.emit(theme_id)
			refresh_themes_ui()
			_show_status("✨ Theme unlocked & applied!"),
		func(reason: String):
			if reason == "offline":
				_show_status(lm.get_text("AD_OFFLINE_MSG", "🌐 Connect to the internet to watch a short video & unlock!") if lm else "🌐 Connect to internet to unlock!")
			else:
				_show_status(lm.get_text("AD_LOADING_MSG", "⏳ Video ad is loading — please try again in a moment.") if lm else "⏳ Video ad is loading — try again in a moment.")
	)

func _show_status(msg: String) -> void:
	if status_label:
		status_label.text = msg
		status_label.visible = true

func _on_close_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	closed.emit()
	visible = false
