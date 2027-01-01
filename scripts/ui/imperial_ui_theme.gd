class_name ImperialUITheme
extends RefCounted

## Central Imperial Jade & Lacquer UI Theme, OFL Font Factory, Shader Material Helper,
## and Tactile Spring Button Juice utility for Zen Mahjong Solitaire (Concept 2).
## 100% Copyright-Free: Uses SIL OFL Cinzel & Plus Jakarta Sans + procedural Godot styles.

const FONT_DISPLAY_BOLD = "res://assets/fonts/Cinzel-Bold.ttf"
const FONT_DISPLAY_SEMIBOLD = "res://assets/fonts/Cinzel-SemiBold.ttf"
const FONT_UI_BOLD = "res://assets/fonts/PlusJakartaSans-Bold.ttf"
const FONT_UI_SEMIBOLD = "res://assets/fonts/PlusJakartaSans-SemiBold.ttf"
const FONT_UI_MEDIUM = "res://assets/fonts/PlusJakartaSans-Medium.ttf"
const FONT_TILE_CALLIGRAPHY = "res://assets/fonts/NotoSerifTC-Mahjong.ttf"

const SHADER_GOLD_SHEEN = "res://assets/shaders/gold_sheen.gdshader"
const SHADER_LANTERN_GLOW = "res://assets/shaders/lantern_glow.gdshader"
const SHADER_TILE_GLOW = "res://assets/shaders/tile_glow.gdshader"

# Imperial Jade & Lacquer Color Palette
const COL_JADE_DEEP := Color(0.055, 0.165, 0.125, 0.96)
const COL_JADE_CARD := Color(0.078, 0.235, 0.176, 0.96)
const COL_JADE_CARD_HOVER := Color(0.110, 0.310, 0.230, 0.98)
const COL_JADE_CARD_PRESS := Color(0.050, 0.165, 0.122, 0.98)
const COL_EMERALD_HERO := Color(0.085, 0.440, 0.285, 0.98)
const COL_EMERALD_HERO_HOVER := Color(0.115, 0.530, 0.350, 1.0)
const COL_EMERALD_HERO_PRESS := Color(0.060, 0.330, 0.215, 1.0)
const COL_LACQUER_DARK := Color(0.040, 0.115, 0.088, 0.95)
const COL_GOLD_BRIGHT := Color(0.955, 0.835, 0.460, 1.0)
const COL_GOLD_ANTIQUE := Color(0.835, 0.680, 0.305, 0.95)
const COL_GOLD_SUBTLE := Color(0.835, 0.680, 0.305, 0.55)
const COL_IVORY_TEXT := Color(0.985, 0.955, 0.880, 1.0)
const COL_CHAMPAGNE_TEXT := Color(0.960, 0.885, 0.640, 1.0)
const COL_MIST_TEXT := Color(0.830, 0.885, 0.835, 0.92)
const COL_RUBY_CLOSE := Color(0.680, 0.145, 0.155, 0.96)

static var _font_cache: Dictionary = {}
static var _theme_cache: Theme = null
static var _fallback_fonts: Array[Font] = []
static var _fallback_fonts_ready: bool = false

static func _get_valid_fallback_fonts() -> Array[Font]:
	if _fallback_fonts_ready:
		return _fallback_fonts
	_fallback_fonts_ready = true
	var fb: Array[Font] = []
	var tile_f: FontFile = load(FONT_TILE_CALLIGRAPHY) as FontFile
	if tile_f != null:
		fb.append(tile_f)
	if ThemeDB.fallback_font != null:
		fb.append(ThemeDB.fallback_font)
	if DisplayServer.get_name() != "headless":
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["sans-serif"])
		sf.multichannel_signed_distance_field = false
		fb.append(sf)
	_fallback_fonts = fb
	return _fallback_fonts

static func get_tile_font() -> Font:
	return get_font(FONT_TILE_CALLIGRAPHY)

static func get_font(path: String) -> Font:
	if _font_cache.has(path):
		return _font_cache[path]
	var base: FontFile = load(path) as FontFile
	if base == null:
		return ThemeDB.fallback_font
	var variation := FontVariation.new()
	variation.base_font = base
	var fbs := _get_valid_fallback_fonts()
	if not fbs.is_empty():
		variation.fallbacks = fbs
	_font_cache[path] = variation
	return variation

static func get_display_font(bold: bool = true) -> Font:
	return get_font(FONT_DISPLAY_BOLD if bold else FONT_DISPLAY_SEMIBOLD)

static func get_ui_font(weight: String = "semibold") -> Font:
	match weight:
		"bold": return get_font(FONT_UI_BOLD)
		"medium": return get_font(FONT_UI_MEDIUM)
		_: return get_font(FONT_UI_SEMIBOLD)

static func _make_checkbox_icon(checked: bool) -> ImageTexture:
	var sz := 20
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fill_col := Color(0.14, 0.50, 0.32, 1.0) if checked else Color(0.07, 0.18, 0.13, 0.96)
	var border_col := COL_GOLD_BRIGHT if checked else COL_GOLD_ANTIQUE
	for y in range(1, sz - 1):
		for x in range(1, sz - 1):
			var corner := (x == 1 or x == sz - 2) and (y == 1 or y == sz - 2)
			if corner:
				continue
			var is_border := (x <= 2 or x >= sz - 3 or y <= 2 or y >= sz - 3)
			img.set_pixel(x, y, border_col if is_border else fill_col)
	if checked:
		var tick_col := Color(1.0, 0.97, 0.86, 1.0)
		var pts := [
			Vector2i(5, 10), Vector2i(6, 11), Vector2i(7, 12), Vector2i(8, 13),
			Vector2i(9, 12), Vector2i(10, 11), Vector2i(11, 10), Vector2i(12, 9), Vector2i(13, 8), Vector2i(14, 7)
		]
		for p in pts:
			for dy in [0, 1]:
				for dx in [0, 1]:
					img.set_pixel(clampi(p.x + dx, 0, sz - 1), clampi(p.y + dy, 0, sz - 1), tick_col)
	return ImageTexture.create_from_image(img)

static func build_imperial_theme() -> Theme:
	if _theme_cache != null:
		return _theme_cache
	var t := Theme.new()
	var ui_font := get_ui_font("semibold")
	t.default_font = ui_font
	t.default_font_size = 15

	t.set_color("font_color", "Label", COL_IVORY_TEXT)
	t.set_color("font_color", "Button", COL_IVORY_TEXT)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.98, 0.90, 1.0))
	t.set_color("font_pressed_color", "Button", COL_CHAMPAGNE_TEXT)
	t.set_color("font_disabled_color", "Button", Color(0.65, 0.70, 0.66, 0.55))
	t.set_color("font_color", "CheckBox", COL_IVORY_TEXT)
	t.set_color("font_hover_color", "CheckBox", COL_CHAMPAGNE_TEXT)
	t.set_color("font_pressed_color", "CheckBox", COL_CHAMPAGNE_TEXT)
	t.set_icon("checked", "CheckBox", _make_checkbox_icon(true))
	t.set_icon("unchecked", "CheckBox", _make_checkbox_icon(false))
	t.set_icon("checked_disabled", "CheckBox", _make_checkbox_icon(true))
	t.set_icon("unchecked_disabled", "CheckBox", _make_checkbox_icon(false))
	t.set_color("default_color", "RichTextLabel", COL_IVORY_TEXT)

	# Default ProgressBar Imperial Gold fill
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.035, 0.10, 0.075, 0.92)
	pb_bg.border_width_left = 1
	pb_bg.border_width_top = 1
	pb_bg.border_width_right = 1
	pb_bg.border_width_bottom = 1
	pb_bg.border_color = COL_GOLD_SUBTLE
	pb_bg.set_corner_radius_all(6)
	t.set_stylebox("background", "ProgressBar", pb_bg)

	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.88, 0.72, 0.28, 1.0)
	pb_fill.set_corner_radius_all(5)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	_theme_cache = t
	return t

static func apply_imperial_theme(root_control: Control) -> void:
	if root_control:
		root_control.theme = build_imperial_theme()

static func apply_display_font(ctrl: Control, font_size: int = -1, bold: bool = true) -> void:
	if not ctrl:
		return
	ctrl.add_theme_font_override("font", get_display_font(bold))
	if font_size > 0:
		ctrl.add_theme_font_size_override("font_size", font_size)

static func apply_ui_font(ctrl: Control, font_size: int = -1, weight: String = "semibold") -> void:
	if not ctrl:
		return
	ctrl.add_theme_font_override("font", get_ui_font(weight))
	if font_size > 0:
		ctrl.add_theme_font_size_override("font_size", font_size)

static func make_hero_cta_style(state: String = "normal") -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	match state:
		"hover":
			sb.bg_color = COL_EMERALD_HERO_HOVER
			sb.border_color = Color(1.0, 0.90, 0.54, 1.0)
		"pressed":
			sb.bg_color = COL_EMERALD_HERO_PRESS
			sb.border_color = COL_GOLD_ANTIQUE
		_:
			sb.bg_color = COL_EMERALD_HERO
			sb.border_color = COL_GOLD_BRIGHT
	sb.border_width_left = 3
	sb.border_width_top = 3
	sb.border_width_right = 3
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(28)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	sb.shadow_size = 10 if state != "pressed" else 4
	sb.shadow_offset = Vector2(0, 5 if state != "pressed" else 2)
	sb.content_margin_left = 32.0
	sb.content_margin_right = 32.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	return sb

static func make_imperial_card_style(state: String = "normal", radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	match state:
		"hover":
			sb.bg_color = COL_JADE_CARD_HOVER
			sb.border_color = COL_GOLD_BRIGHT
		"pressed":
			sb.bg_color = COL_JADE_CARD_PRESS
			sb.border_color = COL_GOLD_ANTIQUE
		_:
			sb.bg_color = COL_JADE_CARD
			sb.border_color = COL_GOLD_ANTIQUE
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	sb.shadow_size = 8 if state != "pressed" else 3
	sb.shadow_offset = Vector2(0, 4 if state != "pressed" else 1)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	return sb

static func make_lacquer_pill_style(state: String = "normal", radius: int = 20) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	match state:
		"hover":
			sb.bg_color = Color(0.085, 0.245, 0.185, 0.96)
			sb.border_color = COL_GOLD_BRIGHT
		"pressed":
			sb.bg_color = Color(0.045, 0.140, 0.105, 0.98)
			sb.border_color = COL_GOLD_ANTIQUE
		_:
			sb.bg_color = Color(0.052, 0.165, 0.125, 0.92)
			sb.border_color = COL_GOLD_ANTIQUE
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.44)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb

static func make_gold_accent_btn_style(state: String = "normal", radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	match state:
		"hover":
			sb.bg_color = Color(0.38, 0.28, 0.09, 0.98)
			sb.border_color = Color(1.0, 0.92, 0.55, 1.0)
		"pressed":
			sb.bg_color = Color(0.24, 0.18, 0.06, 0.98)
			sb.border_color = COL_GOLD_ANTIQUE
		_:
			sb.bg_color = Color(0.30, 0.22, 0.07, 0.96)
			sb.border_color = COL_GOLD_BRIGHT
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb

static func make_dock_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.155, 0.118, 0.96)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = COL_GOLD_BRIGHT
	sb.set_corner_radius_all(24)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb

static func make_dock_item_style(state: String = "normal") -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	match state:
		"hover":
			sb.bg_color = Color(0.14, 0.36, 0.26, 0.55)
			sb.border_color = COL_GOLD_SUBTLE
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
		"pressed":
			sb.bg_color = Color(0.18, 0.44, 0.31, 0.70)
			sb.border_color = COL_GOLD_BRIGHT
			sb.border_width_left = 1
			sb.border_width_top = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
		_:
			sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb

static func make_modal_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.135, 0.100, 0.98)
	sb.border_width_left = 3
	sb.border_width_top = 3
	sb.border_width_right = 3
	sb.border_width_bottom = 3
	sb.border_color = COL_GOLD_BRIGHT
	sb.set_corner_radius_all(18)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.78)
	sb.shadow_size = 20
	sb.shadow_offset = Vector2(0, 6)
	sb.content_margin_left = 24.0
	sb.content_margin_right = 24.0
	sb.content_margin_top = 20.0
	sb.content_margin_bottom = 20.0
	return sb

static func make_hud_bar_style(is_top: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.042, 0.125, 0.095, 0.92)
	if is_top:
		sb.border_width_bottom = 2
		sb.corner_radius_bottom_left = 12
		sb.corner_radius_bottom_right = 12
	else:
		sb.border_width_top = 2
		sb.corner_radius_top_left = 14
		sb.corner_radius_top_right = 14
	sb.border_color = COL_GOLD_ANTIQUE
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	sb.shadow_size = 10
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb

static func make_ruby_close_style(state: String = "normal") -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.80, 0.19, 0.20, 0.98) if state == "hover" else COL_RUBY_CLOSE
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = COL_GOLD_BRIGHT
	sb.set_corner_radius_all(16)
	return sb

static func style_button(btn: Button, variant: String = "card") -> void:
	if not btn:
		return
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	match variant:
		"hero":
			btn.add_theme_stylebox_override("normal", make_hero_cta_style("normal"))
			btn.add_theme_stylebox_override("hover", make_hero_cta_style("hover"))
			btn.add_theme_stylebox_override("pressed", make_hero_cta_style("pressed"))
			btn.add_theme_color_override("font_color", COL_IVORY_TEXT)
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.92, 1.0))
			btn.add_theme_color_override("font_shadow_color", Color(0.02, 0.08, 0.05, 0.85))
			btn.add_theme_constant_override("shadow_offset_y", 2)
			apply_display_font(btn, 22, true)
		"pill":
			btn.add_theme_stylebox_override("normal", make_lacquer_pill_style("normal"))
			btn.add_theme_stylebox_override("hover", make_lacquer_pill_style("hover"))
			btn.add_theme_stylebox_override("pressed", make_lacquer_pill_style("pressed"))
			btn.add_theme_color_override("font_color", COL_CHAMPAGNE_TEXT)
			btn.add_theme_constant_override("h_separation", 8)
			btn.add_theme_constant_override("icon_max_width", 28)
			apply_ui_font(btn, 14, "bold")
		"gold":
			btn.add_theme_stylebox_override("normal", make_gold_accent_btn_style("normal"))
			btn.add_theme_stylebox_override("hover", make_gold_accent_btn_style("hover"))
			btn.add_theme_stylebox_override("pressed", make_gold_accent_btn_style("pressed"))
			btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82, 1.0))
			apply_ui_font(btn, 15, "bold")
		"dock":
			btn.add_theme_stylebox_override("normal", make_dock_item_style("normal"))
			btn.add_theme_stylebox_override("hover", make_dock_item_style("hover"))
			btn.add_theme_stylebox_override("pressed", make_dock_item_style("pressed"))
			btn.add_theme_color_override("font_color", COL_CHAMPAGNE_TEXT)
			apply_ui_font(btn, 12, "semibold")
		"close":
			btn.add_theme_stylebox_override("normal", make_ruby_close_style("normal"))
			btn.add_theme_stylebox_override("hover", make_ruby_close_style("hover"))
			btn.add_theme_stylebox_override("pressed", make_ruby_close_style("normal"))
			btn.add_theme_color_override("font_color", COL_IVORY_TEXT)
		_:
			btn.add_theme_stylebox_override("normal", make_imperial_card_style("normal", 14))
			btn.add_theme_stylebox_override("hover", make_imperial_card_style("hover", 14))
			btn.add_theme_stylebox_override("pressed", make_imperial_card_style("pressed", 14))
			btn.add_theme_color_override("font_color", COL_IVORY_TEXT)
			apply_ui_font(btn, 15, "semibold")

static func make_gold_sheen_material(reduced_motion: bool = false) -> ShaderMaterial:
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	if ("swiftshader" in adapter) or ("llvmpipe" in adapter):
		return null
	var sh := load(SHADER_GOLD_SHEEN) as Shader
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("reduced_motion", 1.0 if reduced_motion else 0.0)
	return mat

static func attach_button_juice(btn: BaseButton, is_hero: bool = false) -> void:
	if not btn or btn.has_meta("_imperial_juiced"):
		return
	btn.set_meta("_imperial_juiced", true)
	var btn_id := btn.get_instance_id()
	btn.pivot_offset = btn.size * 0.5

	var update_pivot := func():
		var b := instance_from_id(btn_id) as BaseButton
		if b != null:
			b.pivot_offset = b.size * 0.5
	btn.resized.connect(update_pivot)

	var hover_scale := Vector2(1.035, 1.035) if is_hero else Vector2(1.03, 1.03)
	var press_scale := Vector2(0.955, 0.955) if is_hero else Vector2(0.96, 0.96)

	var anim_scale := func(target: Vector2, dur: float):
		var b := instance_from_id(btn_id) as BaseButton
		if b == null or not b.is_inside_tree():
			return
		var tree := Engine.get_main_loop() as SceneTree
		if tree and tree.root and tree.root.has_node("SaveManager"):
			if bool(tree.root.get_node("SaveManager").get_setting("reduced_motion", false)):
				b.scale = Vector2.ONE
				return
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", target, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	btn.button_down.connect(func(): anim_scale.call(press_scale, 0.08))
	btn.button_up.connect(func(): anim_scale.call(Vector2.ONE, 0.14))
	btn.mouse_entered.connect(func(): anim_scale.call(hover_scale, 0.12))
	btn.mouse_exited.connect(func(): anim_scale.call(Vector2.ONE, 0.12))
