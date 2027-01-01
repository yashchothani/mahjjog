class_name StreakModalController
extends PanelContainer

## Controller for the 7-Day Streak & Monthly Trophy Daily Calendar Modal.
## Displays the 7-day reward track, Monthly Daily Challenge calendar + trophies (Bronze/Silver/Gold),
## and launches today's unique seeded Daily Puzzle.

const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")

signal closed
signal reward_claimed(hints_awarded: int)

@onready var close_btn: Button = %CloseBtn
@onready var streak_num_label: Label = %StreakNumLabel
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var track_container: HBoxContainer = %TrackContainer
var days_grid: Control:
	get:
		return track_container if is_instance_valid(track_container) else get_node_or_null("%TrackContainer")
@onready var reward_desc_label: Label = %RewardDescLabel
@onready var claim_btn: Button = %ClaimBtn
@onready var month_title_label: Label = %MonthTitleLabel
@onready var trophy_badge_label: Label = %TrophyBadgeLabel
@onready var trophy_progress_bar: ProgressBar = %TrophyProgressBar
@onready var monthly_calendar_grid: GridContainer = %MonthlyCalendarGrid
@onready var play_daily_btn: Button = %PlayDailyBtn

const MONTH_NAMES = [
	"", "January", "February", "March", "April", "May", "June",
	"July", "August", "September", "October", "November", "December"
]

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

func _gm() -> Node:
	return _get_autoload("GameManager")

func _ready() -> void:
	ImperialUITheme.apply_imperial_theme(self)
	add_theme_stylebox_override("panel", ImperialUITheme.make_modal_panel_style())
	if title_label:
		ImperialUITheme.apply_display_font(title_label, 21, true)
	if close_btn:
		ImperialUITheme.style_button(close_btn, "close")
	if claim_btn:
		ImperialUITheme.style_button(claim_btn, "gold")
		ImperialUITheme.attach_button_juice(claim_btn, false)
	if play_daily_btn:
		ImperialUITheme.style_button(play_daily_btn, "hero")
		ImperialUITheme.attach_button_juice(play_daily_btn, true)
	if close_btn and not close_btn.pressed.is_connected(_on_close_pressed):
		close_btn.pressed.connect(_on_close_pressed)
	if claim_btn and not claim_btn.pressed.is_connected(_on_claim_pressed):
		claim_btn.pressed.connect(_on_claim_pressed)
	if play_daily_btn and not play_daily_btn.pressed.is_connected(_on_play_daily_pressed):
		play_daily_btn.pressed.connect(_on_play_daily_pressed)
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and not rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.connect(_on_layout_changed)
	refresh_streak_ui()

func _exit_tree() -> void:
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.disconnect(_on_layout_changed)

func _on_layout_changed(_profile: String, _sz: Vector2, _insets: Dictionary) -> void:
	_apply_responsive_bounds()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		_apply_responsive_bounds()

func _apply_responsive_bounds() -> void:
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_method("get_modal_size"):
		var sz = rlm.get_modal_size(Vector2(500.0, 560.0), self)
		custom_minimum_size = Vector2(minf(300.0, sz.x), minf(260.0, sz.y))
		offset_left = -sz.x * 0.5
		offset_right = sz.x * 0.5
		offset_top = -sz.y * 0.5
		offset_bottom = sz.y * 0.5
		if monthly_calendar_grid:
			monthly_calendar_grid.columns = 7 if sz.x < 440.0 else 11

func refresh_streak_ui() -> void:
	_apply_responsive_bounds()
	var sm = _sm()
	var lm = _lm()
	var streak = sm.get_daily_streak() if sm else 1
	var cycle_day = max(1, ((streak - 1) % 7) + 1)
	var already_claimed = sm.is_streak_claimed_today() if sm else false
	
	if streak_num_label:
		streak_num_label.text = str(max(1, streak))
	if title_label and lm:
		title_label.text = lm.get_text("STREAK_TITLE", "Day Streak")
	if subtitle_label and lm:
		subtitle_label.text = lm.get_text("STREAK_SUBTITLE", "Tranquil focus, great job!")
		
	# Populate 7-day nodes
	if track_container:
		for child in track_container.get_children():
			track_container.remove_child(child)
			child.queue_free()
			
		for d in range(1, 8):
			var node_panel = PanelContainer.new()
			node_panel.custom_minimum_size = Vector2(46, 44)
			
			var style = StyleBoxFlat.new()
			style.corner_radius_top_left = 8
			style.corner_radius_top_right = 8
			style.corner_radius_bottom_left = 8
			style.corner_radius_bottom_right = 8
			
			var lbl = Label.new()
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
			
			if d < cycle_day:
				style.bg_color = Color(0.18, 0.44, 0.28, 0.95)
				style.border_color = Color(0.96, 0.86, 0.52, 0.8)
				style.border_width_left = 1
				style.border_width_top = 1
				style.border_width_right = 1
				style.border_width_bottom = 1
				lbl.text = "✓"
				lbl.add_theme_color_override("font_color", Color(0.96, 0.86, 0.52))
				lbl.add_theme_font_size_override("font_size", 16)
			elif d == cycle_day:
				style.bg_color = Color(0.25, 0.55, 0.35, 1.0)
				style.border_color = Color(0.3, 0.95, 0.55, 1.0)
				style.border_width_left = 2
				style.border_width_top = 2
				style.border_width_right = 2
				style.border_width_bottom = 2
				if d == 7:
					lbl.text = "🎁"
					lbl.add_theme_font_size_override("font_size", 18)
				else:
					lbl.text = str(d)
					lbl.add_theme_color_override("font_color", Color(1, 1, 1))
					lbl.add_theme_font_size_override("font_size", 15)
			else:
				style.bg_color = Color(0.06, 0.14, 0.1, 0.8)
				style.border_color = Color(0.83, 0.68, 0.28, 0.25)
				style.border_width_left = 1
				style.border_width_top = 1
				style.border_width_right = 1
				style.border_width_bottom = 1
				if d == 7:
					lbl.text = "🎁"
					lbl.add_theme_font_size_override("font_size", 17)
				else:
					lbl.text = str(d)
					lbl.add_theme_color_override("font_color", Color(0.65, 0.65, 0.6))
					lbl.add_theme_font_size_override("font_size", 14)
					
			node_panel.add_theme_stylebox_override("panel", style)
			node_panel.add_child(lbl)
			track_container.add_child(node_panel)
			
	# Reward description
	if reward_desc_label and lm:
		if cycle_day == 7:
			reward_desc_label.text = lm.get_text("STREAK_CHEST_REWARD", "Day 7 Grand Reward: +5 Hints & Golden Chest!")
		else:
			reward_desc_label.text = lm.get_text("STREAK_DAILY_REWARD", "Daily Reward: +2 Bonus Hints!")
			
	# Claim button
	if claim_btn and lm:
		if already_claimed:
			claim_btn.text = lm.get_text("STREAK_CLAIMED_BTN", "Claimed Today ✓")
			claim_btn.disabled = true
			claim_btn.modulate = Color(0.7, 0.7, 0.7, 0.9)
		else:
			claim_btn.text = lm.get_text("STREAK_CLAIM_BTN", "Claim Reward")
			claim_btn.disabled = false
			claim_btn.modulate = Color(1, 1, 1, 1)
			
	_refresh_monthly_calendar()

func _refresh_monthly_calendar() -> void:
	var sm = _sm()
	var lm = _lm()
	if not sm or not sm.has_method("get_monthly_daily_stats"):
		return
	var stats = sm.get_monthly_daily_stats()
	var m_idx = clampi(int(stats["month"]), 1, 12)
	var m_name = MONTH_NAMES[m_idx]
	var completed_days: Array = stats["completed_days"]
	var total_days = int(stats["days_in_month"])
	var count = int(stats["completed_count"])
	var next_goal = int(stats["next_goal"])
	var today_dict = Time.get_date_dict_from_system()
	var today_day = int(today_dict.day)
	
	if month_title_label:
		month_title_label.text = "📅 %s %d (%d/%d)" % [m_name, int(stats["year"]), count, total_days]
	if trophy_badge_label:
		if stats["trophy"] != "None":
			trophy_badge_label.text = "%s %s (%d/%d)" % [stats["trophy_icon"], stats["trophy"], count, next_goal]
		else:
			trophy_badge_label.text = "🌱 %d/%d → 🥉 Bronze" % [count, next_goal]
	if trophy_progress_bar:
		trophy_progress_bar.max_value = float(max(1, next_goal))
		trophy_progress_bar.value = float(min(count, next_goal))
		
	if monthly_calendar_grid:
		for child in monthly_calendar_grid.get_children():
			monthly_calendar_grid.remove_child(child)
			child.queue_free()
			
		for day_i in range(1, total_days + 1):
			var cell = PanelContainer.new()
			cell.custom_minimum_size = Vector2(32, 26)
			var st = StyleBoxFlat.new()
			st.corner_radius_top_left = 5
			st.corner_radius_top_right = 5
			st.corner_radius_bottom_left = 5
			st.corner_radius_bottom_right = 5
			
			var lbl = Label.new()
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", 11)
			
			var is_done = completed_days.has(day_i)
			var is_today = (day_i == today_day)
			
			if is_done:
				st.bg_color = Color(0.18, 0.50, 0.30, 0.96)
				st.border_width_left = 1
				st.border_width_top = 1
				st.border_width_right = 1
				st.border_width_bottom = 1
				st.border_color = Color(0.96, 0.86, 0.45, 0.9)
				lbl.text = "★"
				lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.35))
			elif is_today:
				st.bg_color = Color(0.24, 0.38, 0.22, 0.95)
				st.border_width_left = 2
				st.border_width_top = 2
				st.border_width_right = 2
				st.border_width_bottom = 2
				st.border_color = Color(0.35, 0.98, 0.60, 1.0)
				lbl.text = str(day_i)
				lbl.add_theme_color_override("font_color", Color(1, 1, 1))
			else:
				st.bg_color = Color(0.05, 0.11, 0.08, 0.75)
				lbl.text = str(day_i)
				lbl.add_theme_color_override("font_color", Color(0.60, 0.64, 0.60) if day_i < today_day else Color(0.45, 0.48, 0.45))
				
			cell.add_theme_stylebox_override("panel", st)
			cell.add_child(lbl)
			monthly_calendar_grid.add_child(cell)
			
	if play_daily_btn:
		var done_today = sm.is_daily_challenge_completed_on()
		if done_today:
			play_daily_btn.text = lm.get_text("BTN_DAILY_REPLAY", "✓ Today's Puzzle Cleared — Replay") if lm else "✓ Today's Puzzle Cleared — Replay"
		else:
			play_daily_btn.text = lm.get_text("BTN_DAILY_PLAY", "📅  Play Today's Daily Puzzle (+2 Hints)") if lm else "📅  Play Today's Daily Puzzle (+2 Hints)"

func _on_play_daily_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	visible = false
	closed.emit()
	var gm = _gm()
	if gm and gm.has_method("start_daily_challenge"):
		gm.start_daily_challenge()

func _on_claim_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	
	var sm = _sm()
	if sm:
		var res = sm.claim_daily_streak()
		if res["success"]:
			reward_claimed.emit(res["hints_awarded"])
			
	refresh_streak_ui()

func _on_close_pressed() -> void:
	var am = _am()
	if am: am.play_sfx("button_click")
	closed.emit()
	visible = false
