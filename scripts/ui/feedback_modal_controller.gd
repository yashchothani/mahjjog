class_name FeedbackModalController
extends PanelContainer

## In-Game Customer Query & Feature Request Form for EmberByte Studios.
## Lets players submit bug reports, feature requests, level feedback, or questions
## directly to our Cloudflare Worker (/api/query), with graceful offline email fallback.

const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")

signal closed
signal query_submitted(payload: Dictionary, success: bool)

const CATEGORIES := [
	"Feature Request",
	"Report a Bug",
	"Level / Difficulty Feedback",
	"Ads / Purchase Help",
	"General Question"
]

const CATEGORY_LABELS := [
	"💡 Request a Feature",
	"🐞 Report a Bug",
	"🀄 Level / Difficulty Feedback",
	"💳 Ads / Purchase Help",
	"💬 General Question"
]

const MAX_CHARS := 1000

@onready var title_label: Label = %TitleLabel
@onready var close_btn: Button = %CloseBtn
@onready var category_option: OptionButton = %CategoryOption
@onready var contact_input: LineEdit = %ContactInput
@onready var message_input: TextEdit = %MessageInput
@onready var char_count_label: Label = %CharCountLabel
@onready var status_label: Label = %StatusLabel
@onready var submit_btn: Button = %SubmitBtn
@onready var email_fallback_btn: Button = %EmailFallbackBtn

var _http: HTTPRequest = null
var _is_sending: bool = false
var _last_payload: Dictionary = {}
var dry_run_mode: bool = false # Set true in unit tests to skip live HTTP call

func _get_autoload(autoload_name: String) -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node(autoload_name):
		return tree.root.get_node(autoload_name)
	return null

func _ready() -> void:
	ImperialUITheme.apply_imperial_theme(self)
	add_theme_stylebox_override("panel", ImperialUITheme.make_modal_panel_style())
	if title_label:
		ImperialUITheme.apply_display_font(title_label, 20, true)
	if close_btn:
		ImperialUITheme.style_button(close_btn, "close")
	if submit_btn:
		ImperialUITheme.style_button(submit_btn, "hero")
		ImperialUITheme.attach_button_juice(submit_btn, true)
	if email_fallback_btn:
		ImperialUITheme.style_button(email_fallback_btn, "card")
		ImperialUITheme.attach_button_juice(email_fallback_btn, false)
	_populate_categories()
	if close_btn and not close_btn.pressed.is_connected(_on_close_pressed):
		close_btn.pressed.connect(_on_close_pressed)
	if submit_btn and not submit_btn.pressed.is_connected(_on_submit_pressed):
		submit_btn.pressed.connect(_on_submit_pressed)
	if email_fallback_btn and not email_fallback_btn.pressed.is_connected(_on_email_fallback_pressed):
		email_fallback_btn.pressed.connect(_on_email_fallback_pressed)
	if message_input and not message_input.text_changed.is_connected(_on_message_changed):
		message_input.text_changed.connect(_on_message_changed)
	if status_label:
		status_label.hide()
	_update_char_count()
	_apply_responsive_bounds()
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and not rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.connect(_on_layout_changed)

func _exit_tree() -> void:
	var rlm = _get_autoload("ResponsiveLayoutManager")
	if rlm and rlm.has_signal("layout_changed") and rlm.layout_changed.is_connected(_on_layout_changed):
		rlm.layout_changed.disconnect(_on_layout_changed)

func _on_layout_changed(_profile: String, _sz: Vector2, _insets: Dictionary) -> void:
	_apply_responsive_bounds()

func _apply_responsive_bounds() -> void:
	var rlm = _get_autoload("ResponsiveLayoutManager")
	var target = rlm.get_modal_size(Vector2(540.0, 500.0), self) if (rlm and rlm.has_method("get_modal_size")) else Vector2(520.0, 410.0)
	custom_minimum_size = Vector2(minf(target.x, 300.0), minf(target.y, 240.0))
	offset_left = -target.x * 0.5
	offset_right = target.x * 0.5
	offset_top = -target.y * 0.5
	offset_bottom = target.y * 0.5

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		_apply_responsive_bounds()

func _populate_categories() -> void:
	if not category_option:
		return
	category_option.clear()
	for lbl in CATEGORY_LABELS:
		category_option.add_item(lbl)
	category_option.select(0)

func open_with_preset(category_index: int = 0, prefill_message: String = "") -> void:
	_apply_responsive_bounds()
	_is_sending = false
	if category_option:
		category_option.select(clampi(category_index, 0, CATEGORIES.size() - 1))
	if message_input:
		message_input.text = prefill_message
	if contact_input and contact_input.text.strip_edges().is_empty():
		var sm = _get_autoload("SaveManager")
		if sm and sm.has_method("get_player_name"):
			contact_input.placeholder_text = "Optional email or name (%s)" % sm.get_player_name()
	if status_label:
		status_label.hide()
	if submit_btn:
		submit_btn.disabled = false
		submit_btn.text = "📨 Send Query"
	_update_char_count()
	show()

func _on_message_changed() -> void:
	if message_input and message_input.text.length() > MAX_CHARS:
		message_input.text = message_input.text.substr(0, MAX_CHARS)
	_update_char_count()

func _update_char_count() -> void:
	if char_count_label and message_input:
		char_count_label.text = "%d / %d" % [message_input.text.length(), MAX_CHARS]

func _get_selected_category() -> String:
	if category_option and category_option.selected >= 0 and category_option.selected < CATEGORIES.size():
		return CATEGORIES[category_option.selected]
	return CATEGORIES[0]

func validate_form() -> Dictionary:
	var msg = message_input.text.strip_edges() if message_input else ""
	if msg.length() < 5:
		return {"ok": false, "error": "Please write at least 5 characters so we know how to help."}
	if msg.length() > MAX_CHARS:
		return {"ok": false, "error": "Please keep your message under %d characters." % MAX_CHARS}
	return {"ok": true, "error": ""}

func build_payload() -> Dictionary:
	var cat = _get_selected_category()
	var contact = contact_input.text.strip_edges() if contact_input else ""
	var msg = message_input.text.strip_edges() if message_input else ""
	var pm = _get_autoload("PlatformManager")
	if pm and pm.has_method("build_customer_query_payload"):
		return pm.build_customer_query_payload(cat, contact, msg)
	return {
		"source": "android_app",
		"category": cat,
		"contact": contact,
		"message": msg,
		"app_version": str(ProjectSettings.get_setting("application/config/version", "1.2.0"))
	}

func _show_status(msg: String, color: Color = Color(0.35, 0.95, 0.55, 1.0)) -> void:
	if status_label:
		status_label.text = msg
		status_label.add_theme_color_override("font_color", color)
		status_label.show()

func _on_submit_pressed() -> void:
	var am = _get_autoload("AudioManager")
	if am:
		am.play_sfx("button_click")
	if _is_sending:
		return
	var check = validate_form()
	if not bool(check["ok"]):
		_show_status(str(check["error"]), Color(1.0, 0.72, 0.35, 1.0))
		return

	_last_payload = build_payload()
	if dry_run_mode:
		_show_status("✓ Sent! Ticket #EB-TEST — Thank you for your feedback!")
		query_submitted.emit(_last_payload, true)
		return

	var pm = _get_autoload("PlatformManager")
	if pm and pm.has_method("is_online") and not pm.is_online():
		var sm = _get_autoload("SaveManager")
		if sm and sm.has_method("queue_offline_query"):
			sm.queue_offline_query(_last_payload)
		_show_status("🌐 You're offline. Query saved — tap 'Open Email App' or retry when online.", Color(1.0, 0.80, 0.38, 1.0))
		query_submitted.emit(_last_payload, false)
		return

	_is_sending = true
	if submit_btn:
		submit_btn.disabled = true
		submit_btn.text = "⏳ Sending..."
	_show_status("Sending to EmberByte Studios...", Color(0.88, 0.90, 0.82, 1.0))

	if _http == null or not is_instance_valid(_http):
		_http = HTTPRequest.new()
		_http.timeout = 10.0
		add_child(_http)
		_http.request_completed.connect(_on_http_completed)

	var url = pm.QUERY_API_URL if pm else "https://zen-mahjong.emberbytestudios.workers.dev/api/query"
	var headers = PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var err = _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(_last_payload))
	if err != OK:
		_is_sending = false
		if submit_btn:
			submit_btn.disabled = false
			submit_btn.text = "📨 Send Query"
		_show_status("Could not connect — tap 'Open Email App' below to send directly.", Color(1.0, 0.65, 0.35, 1.0))
		query_submitted.emit(_last_payload, false)

func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_sending = false
	if submit_btn:
		submit_btn.disabled = false
		submit_btn.text = "📨 Send Query"
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		var ticket_id = "EB-ZEN"
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("ticket_id"):
			ticket_id = str(parsed["ticket_id"])
		if message_input:
			message_input.text = ""
		_update_char_count()
		_show_status("✓ Received! Ref #%s — Thank you for helping EmberByte Studios!" % ticket_id, Color(0.35, 0.96, 0.56, 1.0))
		query_submitted.emit(_last_payload, true)
	else:
		var sm = _get_autoload("SaveManager")
		if sm and sm.has_method("queue_offline_query"):
			sm.queue_offline_query(_last_payload)
		_show_status("Network busy (HTTP %d). Tap 'Open Email App' below to email us right away!" % response_code, Color(1.0, 0.72, 0.35, 1.0))
		query_submitted.emit(_last_payload, false)

func _on_email_fallback_pressed() -> void:
	var am = _get_autoload("AudioManager")
	if am:
		am.play_sfx("button_click")
	var pm = _get_autoload("PlatformManager")
	var cat = _get_selected_category()
	var msg = message_input.text.strip_edges() if message_input else ""
	if pm and pm.has_method("open_feedback_email"):
		pm.open_feedback_email(cat, msg)
	else:
		OS.shell_open("mailto:emberbytestudios6@gmail.com?subject=Zen%20Mahjong%20Query")

func _on_close_pressed() -> void:
	var am = _get_autoload("AudioManager")
	if am:
		am.play_sfx("button_click")
	hide()
	closed.emit()
