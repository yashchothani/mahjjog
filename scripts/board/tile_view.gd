class_name TileView
extends Control

## Visual component representing an interactive Mahjong tile.
## Supports active Zen Themes, Eye-Friendly Large Tiles / High Contrast mode,
## selection elevation, hint glow, and smooth animations.

signal tile_clicked(tile_view: TileView)

const MahjongTileData = preload("res://scripts/data/mahjong_tile_data.gd")
const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")

const TILE_WIDTH: float = 56.0
const TILE_HEIGHT: float = 74.0
const BEVEL_DEPTH: float = 6.0

var grid_pos: Vector3i = Vector3i.ZERO
var tile_data: MahjongTileData
var is_free: bool = true
var is_selected: bool = false
var is_hinted: bool = false

var base_scale: float = 1.0

# Internal nodes
var base_panel: Panel
var face_panel: Panel
var symbol_label: Label
var sub_label: Label
var corner_label: Label
var highlight_border: ReferenceRect
var glow_overlay: ColorRect
var _glow_mat: ShaderMaterial
var click_button: Button

func _init(p_grid_pos: Vector3i = Vector3i.ZERO, p_data: MahjongTileData = null):
	grid_pos = p_grid_pos
	tile_data = p_data
	custom_minimum_size = Vector2(TILE_WIDTH + BEVEL_DEPTH, TILE_HEIGHT + BEVEL_DEPTH)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_visuals()
	update_state()

func _ready() -> void:
	update_state()

func _get_save_manager() -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node("SaveManager"):
		return tree.root.get_node("SaveManager")
	return null

func _is_large_tiles_enabled() -> bool:
	var sm = _get_save_manager()
	if sm:
		return bool(sm.get_setting("large_tiles_mode", false))
	return false

func _get_theme_colors() -> Dictionary:
	var sm = _get_save_manager()
	if sm and sm.has_method("get_active_theme_def"):
		return sm.get_active_theme_def()
	return {
		"tile_bevel": Color(0.10, 0.20, 0.15, 1.0),
		"tile_face": Color(0.98, 0.96, 0.92, 1.0),
		"tile_border": Color(0.85, 0.78, 0.65, 1.0),
		"accent": Color(0.83, 0.68, 0.28, 1.0)
	}

func set_tile_data(p_pos: Vector3i, p_data: MahjongTileData) -> void:
	grid_pos = p_pos
	tile_data = p_data
	if is_inside_tree():
		_build_visuals()
		update_state()

func apply_visual_preferences() -> void:
	_build_visuals()
	update_state()

func set_base_scale(new_scale: float) -> void:
	base_scale = new_scale
	update_state()

func _build_visuals() -> void:
	for child in get_children():
		child.queue_free()
		
	var large_mode = _is_large_tiles_enabled()
	var theme_colors = _get_theme_colors()
	var bevel_color: Color = theme_colors.get("tile_bevel", Color(0.10, 0.20, 0.15, 1.0))
	var face_color: Color = Color(1.0, 0.99, 0.96, 1.0) if large_mode else theme_colors.get("tile_face", Color(0.98, 0.96, 0.92, 1.0))
	var border_color: Color = Color(0.28, 0.24, 0.18, 1.0) if large_mode else theme_colors.get("tile_border", Color(0.85, 0.78, 0.65, 1.0))
	var accent_color: Color = theme_colors.get("accent", Color(0.83, 0.68, 0.28, 1.0))
		
	# 1. 3D Imperial Jade Depth Base Layer (Progressive multi-layer elevation shadow)
	var z_depth := mini(grid_pos.z, 5)
	var base_style = StyleBoxFlat.new()
	base_style.bg_color = bevel_color.darkened(0.05 * float(max(0, 2 - z_depth)))
	base_style.border_width_right = 1
	base_style.border_width_bottom = 2
	base_style.border_color = accent_color.darkened(0.35) if z_depth >= 2 else bevel_color.darkened(0.35)
	base_style.corner_radius_top_left = 7
	base_style.corner_radius_top_right = 7
	base_style.corner_radius_bottom_left = 7
	base_style.corner_radius_bottom_right = 7
	base_style.shadow_color = Color(0, 0, 0, minf(0.68, 0.46 + float(z_depth) * 0.05))
	base_style.shadow_size = 5 + z_depth
	base_style.shadow_offset = Vector2(2 + mini(z_depth, 2), 4 + mini(z_depth, 3))
	
	base_panel = Panel.new()
	base_panel.position = Vector2(BEVEL_DEPTH * 0.5, BEVEL_DEPTH)
	base_panel.size = Vector2(TILE_WIDTH, TILE_HEIGHT)
	base_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_panel.add_theme_stylebox_override("panel", base_style)
	add_child(base_panel)
	
	# 2. Sculpted Porcelain Face (Subtle height luminance so upper layers pop cleanly)
	var face_style = StyleBoxFlat.new()
	face_style.bg_color = face_color.darkened(0.05) if z_depth == 0 else face_color.lightened(minf(0.04, float(z_depth) * 0.01))
	face_style.border_width_left = 2 if large_mode else 1
	face_style.border_width_top = 2 if large_mode else 1
	face_style.border_width_right = 3 if large_mode else 2
	face_style.border_width_bottom = 3 if large_mode else 2
	face_style.border_color = border_color
	face_style.corner_radius_top_left = 6
	face_style.corner_radius_top_right = 6
	face_style.corner_radius_bottom_left = 6
	face_style.corner_radius_bottom_right = 6
	
	face_panel = Panel.new()
	face_panel.position = Vector2.ZERO
	face_panel.size = Vector2(TILE_WIDTH, TILE_HEIGHT)
	face_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_panel.add_theme_stylebox_override("panel", face_style)
	add_child(face_panel)

	# 2b. Subtle ceramic porcelain top-edge gloss sheen
	var gloss_bar = ColorRect.new()
	gloss_bar.position = Vector2(4, 3)
	gloss_bar.size = Vector2(TILE_WIDTH - 8, 12)
	gloss_bar.color = Color(1.0, 1.0, 0.98, 0.42)
	gloss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_panel.add_child(gloss_bar)
	
	# 3. Inner Antique Gold / Accent Inset Hairline Frame
	var inner_box = ReferenceRect.new()
	inner_box.position = Vector2(3, 3)
	inner_box.size = Vector2(TILE_WIDTH - 6, TILE_HEIGHT - 6)
	inner_box.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.52 if large_mode else 0.42)
	inner_box.border_width = 1.2 if large_mode else 1.0
	inner_box.editor_only = false
	inner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_panel.add_child(inner_box)
	
	# 4. Corner helper badge (e.g. "1B", "9C", "E") — larger & darker in Eye-Friendly mode
	corner_label = Label.new()
	corner_label.position = Vector2(4, 2)
	corner_label.size = Vector2(26 if large_mode else 20, 16 if large_mode else 14)
	corner_label.text = _get_corner_text()
	corner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ImperialUITheme.apply_ui_font(corner_label, 12 if large_mode else 9, "bold")
	corner_label.add_theme_color_override("font_color", Color(0.12, 0.12, 0.12, 0.96) if large_mode else Color(0.32, 0.30, 0.25, 0.85))
	face_panel.add_child(corner_label)
	
	# 5. Main Glyph / Symbol
	var has_sub = tile_data != null and tile_data.secondary_text != ""
	symbol_label = Label.new()
	if has_sub:
		symbol_label.position = Vector2(2, 10 if large_mode else 9)
		symbol_label.size = Vector2(TILE_WIDTH - 4, 38 if large_mode else 35)
	else:
		symbol_label.position = Vector2(2, 8 if large_mode else 10)
		symbol_label.size = Vector2(TILE_WIDTH - 4, TILE_HEIGHT - 16 if large_mode else TILE_HEIGHT - 20)
		
	symbol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	symbol_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	symbol_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	symbol_label.text = tile_data.symbol if tile_data else "?"
	symbol_label.add_theme_font_override("font", ImperialUITheme.get_tile_font())
	
	# Adjust font size according to symbol length and Eye-Friendly Large Tile mode
	var sym_len = symbol_label.text.length()
	var font_sz = 31 if large_mode else 26
	if not has_sub:
		if large_mode:
			font_sz = 40 if sym_len <= 1 else 28
		else:
			font_sz = 34 if sym_len <= 1 else 24
	elif sym_len > 1:
		font_sz = 24 if large_mode else 20
	symbol_label.add_theme_font_size_override("font_size", font_sz)
	if tile_data:
		var p_col = tile_data.primary_color
		if large_mode:
			# Deepen saturation & contrast slightly for eye comfort
			p_col = p_col.darkened(0.12)
		symbol_label.add_theme_color_override("font_color", p_col)
		if large_mode:
			symbol_label.add_theme_constant_override("outline_size", 1)
			symbol_label.add_theme_color_override("font_outline_color", p_col)
	face_panel.add_child(symbol_label)
	
	# 6. Secondary text (e.g. "萬", "竹", "●")
	if has_sub:
		sub_label = Label.new()
		sub_label.position = Vector2(2, 46 if large_mode else 44)
		sub_label.size = Vector2(TILE_WIDTH - 4, 24)
		sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_label.text = tile_data.secondary_text
		sub_label.add_theme_font_override("font", ImperialUITheme.get_tile_font())
		var sub_font_sz = 16 if large_mode else 14
		if sub_label.text.length() > 3:
			sub_font_sz = 12 if large_mode else 10
		sub_label.add_theme_font_size_override("font_size", sub_font_sz)
		if tile_data:
			var s_col = tile_data.secondary_color.darkened(0.12) if large_mode else tile_data.secondary_color
			sub_label.add_theme_color_override("font_color", s_col)
		face_panel.add_child(sub_label)
	else:
		sub_label = null
	
	# 7. Animated Rim-Glow Shader Overlay (Selection Gold / Hint Emerald)
	glow_overlay = ColorRect.new()
	glow_overlay.position = Vector2(-4, -4)
	glow_overlay.size = Vector2(TILE_WIDTH + 8, TILE_HEIGHT + 8)
	glow_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow_overlay.visible = false
	var glow_sh := load(ImperialUITheme.SHADER_TILE_GLOW) as Shader
	if glow_sh:
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = glow_sh
		glow_overlay.material = _glow_mat
	else:
		_glow_mat = null
	face_panel.add_child(glow_overlay)

	# 7b. Crisp Highlight / Blocker Border
	highlight_border = ReferenceRect.new()
	highlight_border.position = Vector2(-2, -2)
	highlight_border.size = Vector2(TILE_WIDTH + 4, TILE_HEIGHT + 4)
	highlight_border.border_color = Color(1.0, 0.84, 0.0, 0.0)
	highlight_border.border_width = 3.5 if large_mode else 3.0
	highlight_border.editor_only = false
	highlight_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_panel.add_child(highlight_border)

	# 8. Interactive Touch / Click Overlay Button
	click_button = Button.new()
	click_button.name = "ClickButton"
	click_button.flat = true
	click_button.position = Vector2.ZERO
	click_button.size = custom_minimum_size
	click_button.focus_mode = Control.FOCUS_NONE
	click_button.mouse_filter = Control.MOUSE_FILTER_STOP
	click_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	
	var empty_style = StyleBoxEmpty.new()
	click_button.add_theme_stylebox_override("normal", empty_style)
	click_button.add_theme_stylebox_override("pressed", empty_style)
	click_button.add_theme_stylebox_override("hover", empty_style)
	click_button.add_theme_stylebox_override("focus", empty_style)
	click_button.add_theme_stylebox_override("disabled", empty_style)
	
	click_button.pressed.connect(_on_button_pressed)
	add_child(click_button)

func _on_button_pressed() -> void:
	tile_clicked.emit(self)

func _get_corner_text() -> String:
	if tile_data == null:
		return ""
	match tile_data.suit:
		"bamboo": return "%sB" % tile_data.value
		"dots": return "%sD" % tile_data.value
		"characters": return "%sC" % tile_data.value
		"winds": return tile_data.value.substr(0, 1).to_upper()
		"dragons": return tile_data.value.substr(0, 1).to_upper()
		"flowers": return "FL"
		"seasons": return "SN"
	return ""

func _is_dimming_enabled() -> bool:
	var sm = _get_save_manager()
	if sm:
		return bool(sm.get_setting("dim_blocked_tiles", true))
	return true

func update_state() -> void:
	if face_panel == null:
		return
		
	var dim_blocked = _is_dimming_enabled()
	var large_mode = _is_large_tiles_enabled()
	
	if not is_free and dim_blocked:
		modulate = Color(0.62, 0.62, 0.62, 0.85) if large_mode else Color(0.70, 0.70, 0.70, 0.88)
	else:
		modulate = Color(1.0, 1.0, 1.0, 1.0)
		
	if click_button:
		click_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_free else Control.CURSOR_ARROW
		
	var sm = _get_save_manager()
	var reduced_motion = bool(sm.get_setting("reduced_motion", false)) if sm else false
	if is_selected:
		face_panel.position = Vector2(0, -BEVEL_DEPTH)
		if highlight_border:
			highlight_border.border_color = Color(1.0, 0.86, 0.30, 1.0)
		if glow_overlay:
			glow_overlay.visible = true
			if _glow_mat:
				_glow_mat.set_shader_parameter("rim_color", Color(1.0, 0.86, 0.34, 0.96))
				_glow_mat.set_shader_parameter("reduced_motion", 1.0 if reduced_motion else 0.0)
		scale = Vector2(base_scale * 1.05, base_scale * 1.05)
		z_index = grid_pos.z * 10 + 5
	elif is_hinted:
		face_panel.position = Vector2.ZERO
		if highlight_border:
			highlight_border.border_color = Color(0.24, 0.94, 0.52, 0.98)
		if glow_overlay:
			glow_overlay.visible = true
			if _glow_mat:
				_glow_mat.set_shader_parameter("rim_color", Color(0.24, 0.96, 0.56, 0.96))
				_glow_mat.set_shader_parameter("reduced_motion", 1.0 if reduced_motion else 0.0)
		scale = Vector2(base_scale * 1.02, base_scale * 1.02)
		z_index = grid_pos.z * 10 + 2
	else:
		face_panel.position = Vector2.ZERO
		if highlight_border:
			highlight_border.border_color = Color(1.0, 0.84, 0.0, 0.0)
		if glow_overlay:
			glow_overlay.visible = false
		scale = Vector2(base_scale, base_scale)
		z_index = grid_pos.z * 10

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tile_clicked.emit(self)
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		tile_clicked.emit(self)
		accept_event()

var _shake_tween: Tween = null
var _blocker_tween: Tween = null
var _original_position_x: float = NAN

func flash_blocker_cue() -> void:
	if not highlight_border or not is_inside_tree():
		return
	if _blocker_tween and _blocker_tween.is_valid():
		_blocker_tween.kill()
	highlight_border.border_color = Color(1.0, 0.48, 0.16, 0.98)
	_blocker_tween = create_tween()
	_blocker_tween.tween_interval(0.38)
	_blocker_tween.tween_callback(func():
		if is_instance_valid(self):
			update_state()
	)

func play_match_animation() -> void:
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	if _blocker_tween and _blocker_tween.is_valid():
		_blocker_tween.kill()
	var tween = create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector2(base_scale * 1.2, base_scale * 1.2), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)

func play_invalid_shake() -> void:
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
		if not is_nan(_original_position_x):
			position.x = _original_position_x
	_original_position_x = position.x
	_shake_tween = create_tween()
	_shake_tween.tween_property(self, "position:x", _original_position_x - 5.0, 0.04)
	_shake_tween.tween_property(self, "position:x", _original_position_x + 5.0, 0.04)
	_shake_tween.tween_property(self, "position:x", _original_position_x, 0.04)
	_shake_tween.tween_callback(func(): _original_position_x = NAN)
