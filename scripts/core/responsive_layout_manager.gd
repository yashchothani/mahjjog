extends Node

## ResponsiveLayoutManager - Adaptive scaling & safe-area manager for mobile phones,
## tablets, and desktop viewports in both Portrait and Landscape orientations.
## Solves the tiny-UI issue on high-DPI phones where a 1280x720 desktop viewport
## expands to ~2800 logical pixels in portrait.

signal layout_changed(profile: String, logical_size: Vector2, safe_insets: Dictionary)

const PROFILE_PHONE_PORTRAIT := "phone_portrait"
const PROFILE_PHONE_LANDSCAPE := "phone_landscape"
const PROFILE_TABLET_PORTRAIT := "tablet_portrait"
const PROFILE_TABLET_LANDSCAPE := "tablet_landscape"
const PROFILE_DESKTOP := "desktop"

const BASE_VIEWPORT_W := 1280.0
const BASE_VIEWPORT_H := 720.0

var current_profile: String = PROFILE_DESKTOP
var logical_size: Vector2 = Vector2(BASE_VIEWPORT_W, BASE_VIEWPORT_H)
var safe_insets: Dictionary = {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
var is_mobile_device: bool = false
var is_tablet_device: bool = false

# Optional override for automated unit testing across simulated phone/tablet screens
var _test_override_active: bool = false
var _test_screen_px: Vector2i = Vector2i(1280, 720)
var _test_dpi: int = 160
var _test_safe_rect: Rect2i = Rect2i()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	is_mobile_device = OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
	_detect_device_class()
	_apply_initial_mobile_defaults()
	var root_win = get_tree().root if get_tree() else null
	if root_win and not root_win.size_changed.is_connected(_on_viewport_size_changed):
		root_win.size_changed.connect(_on_viewport_size_changed)
	refresh_layout()

func _exit_tree() -> void:
	var root_win = get_tree().root if get_tree() else null
	if root_win and root_win.size_changed.is_connected(_on_viewport_size_changed):
		root_win.size_changed.disconnect(_on_viewport_size_changed)

func _on_viewport_size_changed() -> void:
	refresh_layout()

func _detect_device_class() -> void:
	var screen_px = _test_screen_px if _test_override_active else DisplayServer.screen_get_size()
	var dpi = _test_dpi if _test_override_active else DisplayServer.screen_get_dpi()
	if dpi <= 0:
		dpi = 320 if is_mobile_device else 110
	var diag_px = sqrt(float(screen_px.x * screen_px.x + screen_px.y * screen_px.y))
	var diag_in = diag_px / float(dpi)
	if is_mobile_device or _test_override_active:
		is_tablet_device = diag_in >= 6.9
	else:
		is_tablet_device = false

func _apply_initial_mobile_defaults() -> void:
	if not is_mobile_device:
		return
	var sm = get_node_or_null("/root/SaveManager")
	if sm and not bool(sm.progress.get("mobile_defaults_applied", false)):
		sm.progress["mobile_defaults_applied"] = true
		# Phones benefit tremendously from Eye-Friendly Large Tiles + Auto-Zoom on first boot
		if not is_tablet_device:
			sm.settings["large_tiles_mode"] = true
		sm.settings["auto_zoom_enabled"] = true
		sm.save_data()

## Used by automated tests to simulate real phone/tablet screen metrics deterministically.
func set_test_device_metrics(screen_px: Vector2i, dpi: int, safe_rect: Rect2i = Rect2i()) -> void:
	_test_override_active = true
	_test_screen_px = screen_px
	_test_dpi = dpi
	_test_safe_rect = safe_rect if safe_rect.size != Vector2i.ZERO else Rect2i(Vector2i.ZERO, screen_px)
	_detect_device_class()
	refresh_layout()

func clear_test_device_metrics() -> void:
	_test_override_active = false
	_detect_device_class()
	var win = get_tree().root if get_tree() else null
	if win:
		win.content_scale_factor = 1.0
	refresh_layout()

## Pure helper calculating optimal content_scale_factor and resulting logical size.
static func compute_scale_plan(win_px: Vector2i, mobile_like: bool, tablet_like: bool) -> Dictionary:
	var w = maxf(1.0, float(win_px.x))
	var h = maxf(1.0, float(win_px.y))
	var is_portrait = h > w
	var base_scale = minf(w / BASE_VIEWPORT_W, h / BASE_VIEWPORT_H)
	if base_scale <= 0.001:
		base_scale = 1.0

	var scale_factor := 1.0
	var profile := PROFILE_DESKTOP

	if mobile_like:
		var short_px = minf(w, h)
		if tablet_like:
			profile = PROFILE_TABLET_PORTRAIT if is_portrait else PROFILE_TABLET_LANDSCAPE
			var target_short = 740.0 if is_portrait else 700.0
			var desired_total = short_px / target_short
			scale_factor = clampf(desired_total / base_scale, 1.0, 2.0)
		else:
			profile = PROFILE_PHONE_PORTRAIT if is_portrait else PROFILE_PHONE_LANDSCAPE
			# Portrait phones target ~460dp width (huge readable cards & tiles);
			# Landscape phones target ~460dp height (1.5x larger than raw 720p).
			var target_short = 460.0 if is_portrait else 460.0
			var desired_total = short_px / target_short
			scale_factor = clampf(desired_total / base_scale, 1.0, 3.0)
	else:
		# Desktop / Editor / Narrow test window: keep 1.0 scale, still classify compact layouts cleanly
		if is_portrait:
			profile = PROFILE_PHONE_PORTRAIT if w < 700.0 else PROFILE_TABLET_PORTRAIT
		else:
			profile = PROFILE_PHONE_LANDSCAPE if (w < 960.0 and h < 500.0) else PROFILE_DESKTOP

	var total_scale = base_scale * scale_factor
	var logical = Vector2(w / total_scale, h / total_scale)
	return {
		"profile": profile,
		"scale_factor": scale_factor,
		"total_scale": total_scale,
		"logical_size": logical,
		"is_portrait": is_portrait
	}

func refresh_layout() -> void:
	var win = get_tree().root if get_tree() else null
	var win_px: Vector2i = _test_screen_px if _test_override_active else (DisplayServer.window_get_size() if win else Vector2i(1280, 720))
	if win_px.x <= 0 or win_px.y <= 0:
		win_px = Vector2i(1280, 720)

	var use_mobile_scaling = is_mobile_device or _test_override_active
	var plan = compute_scale_plan(win_px, use_mobile_scaling, is_tablet_device)
	current_profile = str(plan["profile"])
	logical_size = plan["logical_size"]

	if win and is_mobile_device and not _test_override_active:
		var target_sf = float(plan["scale_factor"])
		if absf(win.content_scale_factor - target_sf) > 0.02:
			win.content_scale_factor = target_sf

	# Compute logical safe-area insets (camera notch, status bar, Android gesture nav bar)
	var total_scale = maxf(0.01, float(plan["total_scale"]))
	var raw_safe: Rect2i = _test_safe_rect if _test_override_active else DisplayServer.get_display_safe_area()
	if raw_safe.size.x > 0 and raw_safe.size.y > 0 and (is_mobile_device or _test_override_active):
		var left_px = maxf(0.0, float(raw_safe.position.x))
		var top_px = maxf(0.0, float(raw_safe.position.y))
		var right_px = maxf(0.0, float(win_px.x - (raw_safe.position.x + raw_safe.size.x)))
		var bottom_px = maxf(0.0, float(win_px.y - (raw_safe.position.y + raw_safe.size.y)))
		safe_insets = {
			"top": clampf(top_px / total_scale, 0.0, 64.0),
			"bottom": clampf(bottom_px / total_scale, 0.0, 56.0),
			"left": clampf(left_px / total_scale, 0.0, 56.0),
			"right": clampf(right_px / total_scale, 0.0, 56.0)
		}
	else:
		safe_insets = {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}

	layout_changed.emit(current_profile, logical_size, safe_insets)

func get_effective_viewport_size(control: Control = null) -> Vector2:
	if _test_override_active:
		return logical_size
	if control and control.get_viewport():
		var vr = control.get_viewport().get_visible_rect().size
		if vr.x > 10.0 and vr.y > 10.0:
			return vr
	return logical_size

func is_portrait(control: Control = null) -> bool:
	var sz = get_effective_viewport_size(control)
	return sz.y > sz.x

func is_compact_width(control: Control = null) -> bool:
	return get_effective_viewport_size(control).x < 680.0

func is_compact_height(control: Control = null) -> bool:
	return get_effective_viewport_size(control).y < 540.0

func get_level_grid_columns(control: Control = null) -> int:
	var w = get_effective_viewport_size(control).x
	if w < 540.0:
		return 2
	if w < 780.0:
		return 3
	if w < 1020.0:
		return 4
	return 5

func get_theme_grid_columns(control: Control = null) -> int:
	var w = get_effective_viewport_size(control).x
	if w < 620.0:
		return 2
	if w < 940.0:
		return 3
	return 4

func get_modal_size(preferred: Vector2, control: Control = null) -> Vector2:
	var sz = get_effective_viewport_size(control)
	var max_w = maxf(280.0, sz.x - float(safe_insets["left"]) - float(safe_insets["right"]) - 28.0)
	var max_h = maxf(300.0, sz.y - float(safe_insets["top"]) - float(safe_insets["bottom"]) - 28.0)
	return Vector2(minf(preferred.x, max_w), minf(preferred.y, max_h))
