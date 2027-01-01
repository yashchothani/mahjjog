class_name BoardView
extends Control

## Coordinates the 2D layout, Smart Dynamic Auto-Zoom, Zen Flow combo streaks,
## match particles, Auto-Finish cascade, guaranteed-solvable reshuffle, and undo stack.

signal pairs_changed(remaining_pairs: int)
signal move_made(moves_count: int)
signal board_cleared
signal no_moves_left
signal combo_changed(combo_count: int, max_combo: int)
signal auto_finish_available_changed(available: bool)
signal blocked_tile_tapped(reason: String)
signal user_zoom_changed(zoom_level: float)
signal board_scale_changed(base_fit_scale: float, current_user_zoom: float)

const MahjongTileData = preload("res://scripts/data/mahjong_tile_data.gd")
const BoardLayout = preload("res://scripts/board/board_layout.gd")
const BoardGenerator = preload("res://scripts/board/board_generator.gd")
const TileView = preload("res://scripts/board/tile_view.gd")
const MatchVFX = preload("res://scripts/vfx/match_vfx.gd")

const STEP_X: float = 28.0
const STEP_Y: float = 37.0
const LAYER_OFFSET_X: float = -4.0
const LAYER_OFFSET_Y: float = -6.0
const COMBO_WINDOW_MSEC: int = 5000

var active_tiles: Dictionary = {} # Vector3i -> TileView
var initial_tile_map: Dictionary = {} # Vector3i -> MahjongTileData (saved for level restart)
var selected_tile: TileView = null
var undo_stack: Array[Dictionary] = [] # Array of {pos1, data1, pos2, data2}
var moves_count: int = 0
var current_level_id: int = 1
var is_interactive: bool = true
var solution_pairs: Array[Array] = []
var initial_solution_pairs: Array[Array] = []

# Combo & Auto-Finish state
var combo_count: int = 0
var max_combo_in_level: int = 0
var _last_match_time_msec: int = 0
var _is_auto_finishing: bool = false
var _auto_finish_available: bool = false
var _auto_finish_tween: Tween = null
var _zoom_tweens: Array[Tween] = []
var _active_fx_nodes: Array[Control] = []
var _last_layout_signature: String = ""

# Pinch-to-zoom & pan state for dense mobile 144-tile boards
var user_zoom: float = 1.0
var last_base_fit_scale: float = 1.0
var user_pan: Vector2 = Vector2.ZERO
var _touch_points: Dictionary = {} # touch_index -> Vector2
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: float = 1.0
var _drag_moved: bool = false
var _last_tap_msec: int = 0

func _ready() -> void:
	custom_minimum_size = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_PASS
	var sm = _get_save_manager()
	if sm:
		if sm.has_signal("settings_changed") and not sm.settings_changed.is_connected(_on_visual_prefs_changed):
			sm.settings_changed.connect(_on_visual_prefs_changed)
		if sm.has_signal("theme_changed") and not sm.theme_changed.is_connected(_on_theme_changed):
			sm.theme_changed.connect(_on_theme_changed)

func _exit_tree() -> void:
	_kill_active_tweens()
	for fx in _active_fx_nodes:
		if is_instance_valid(fx):
			fx.queue_free()
	_active_fx_nodes.clear()
	var sm = _get_save_manager()
	if sm:
		if sm.has_signal("settings_changed") and sm.settings_changed.is_connected(_on_visual_prefs_changed):
			sm.settings_changed.disconnect(_on_visual_prefs_changed)
		if sm.has_signal("theme_changed") and sm.theme_changed.is_connected(_on_theme_changed):
			sm.theme_changed.disconnect(_on_theme_changed)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_center_board(false)

func _get_save_manager() -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node("SaveManager"):
		return tree.root.get_node("SaveManager")
	return null

func _get_audio_manager() -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node("AudioManager"):
		return tree.root.get_node("AudioManager")
	return null

func _play_sfx(sound_name: String) -> void:
	var am = _get_audio_manager()
	if am:
		am.play_sfx(sound_name)

func _trigger_haptic(duration_ms: int = 18) -> void:
	var sm = _get_save_manager()
	if sm and not bool(sm.get_setting("haptics_enabled", true)):
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)

func _on_visual_prefs_changed() -> void:
	_last_layout_signature = ""
	for tile in active_tiles.values():
		if is_instance_valid(tile):
			tile.apply_visual_preferences()
	_center_board(false)

func _on_theme_changed(_theme_id: String) -> void:
	_on_visual_prefs_changed()

func _kill_active_tweens() -> void:
	if _auto_finish_tween and _auto_finish_tween.is_valid():
		_auto_finish_tween.kill()
	_auto_finish_tween = null
	for tw in _zoom_tweens:
		if tw and tw.is_valid():
			tw.kill()
	_zoom_tweens.clear()

func setup_level(level_id: int, seed_offset: int = 0) -> void:
	current_level_id = level_id
	clear_board()
	
	var gen_result = BoardGenerator.generate_level(level_id, seed_offset)
	if not gen_result.success:
		push_error("Failed to generate solvable level %d!" % level_id)
		return
		
	# Save initial layout for restart
	initial_tile_map.clear()
	for pos in gen_result.tile_map.keys():
		initial_tile_map[pos] = MahjongTileData.create_clone(gen_result.tile_map[pos])
		
	solution_pairs = gen_result.solution_pairs.duplicate()
	initial_solution_pairs = gen_result.solution_pairs.duplicate()
	_populate_from_map(gen_result.tile_map)

func restart_level() -> void:
	clear_board()
	if initial_tile_map.is_empty():
		setup_level(current_level_id)
		return
		
	var clone_map: Dictionary = {}
	for pos in initial_tile_map.keys():
		clone_map[pos] = MahjongTileData.create_clone(initial_tile_map[pos])
		
	solution_pairs = initial_solution_pairs.duplicate()
	_populate_from_map(clone_map)

func _populate_from_map(tile_map: Dictionary) -> void:
	user_zoom = 1.0
	user_pan = Vector2.ZERO
	_touch_points.clear()
	user_zoom_changed.emit(1.0)
	# Sort positions by layer z ascending so higher-layer tiles are added on top in tree order
	var sorted_positions = tile_map.keys()
	sorted_positions.sort_custom(func(a, b):
		if a.z != b.z:
			return a.z < b.z # Bottom layers first, top layers last
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x
	)
	
	for pos in sorted_positions:
		var data = tile_map[pos]
		_spawn_tile(pos, data)
		
	_center_board(false)
	update_all_tile_states()
	
	moves_count = 0
	combo_count = 0
	max_combo_in_level = 0
	_last_match_time_msec = 0
	_is_auto_finishing = false
	_auto_finish_available = false
	_last_layout_signature = ""
	undo_stack.clear()
	selected_tile = null
	is_interactive = true
	
	move_made.emit(moves_count)
	pairs_changed.emit(active_tiles.size() / 2)
	combo_changed.emit(0, 0)
	auto_finish_available_changed.emit(false)

func _spawn_tile(pos: Vector3i, data: MahjongTileData) -> TileView:
	var tile = TileView.new(pos, data)
	tile.tile_clicked.connect(_on_tile_clicked)
	add_child(tile)
	active_tiles[pos] = tile
	return tile

func _sort_children_by_layer() -> void:
	var children = get_children()
	children.sort_custom(func(a, b):
		if not (a is TileView) or not (b is TileView):
			return false
		if a.grid_pos.z != b.grid_pos.z:
			return a.grid_pos.z < b.grid_pos.z
		if a.grid_pos.y != b.grid_pos.y:
			return a.grid_pos.y < b.grid_pos.y
		return a.grid_pos.x < b.grid_pos.x
	)
	for i in range(children.size()):
		move_child(children[i], i)

func _center_board(animate: bool = false) -> void:
	if active_tiles.is_empty():
		return
		
	var sm = _get_save_manager()
	var auto_zoom = bool(sm.get_setting("auto_zoom_enabled", true)) if sm else true
	var large_tiles = bool(sm.get_setting("large_tiles_mode", false)) if sm else false
	var reduced_motion = bool(sm.get_setting("reduced_motion", false)) if sm else false
	
	var min_x = 999999.0
	var max_x = -999999.0
	var min_y = 999999.0
	var max_y = -999999.0
	
	# Account for full TileView footprint (TILE_WIDTH + BEVEL_DEPTH) so zoomed tiles never clip edges
	var full_w = TileView.TILE_WIDTH + TileView.BEVEL_DEPTH
	var full_h = TileView.TILE_HEIGHT + TileView.BEVEL_DEPTH
	for pos in active_tiles.keys():
		var px = pos.x * STEP_X + pos.z * LAYER_OFFSET_X
		var py = pos.y * STEP_Y + pos.z * LAYER_OFFSET_Y
		min_x = min(min_x, px)
		max_x = max(max_x, px + full_w)
		min_y = min(min_y, py)
		max_y = max(max_y, py + full_h)
		
	var board_width = max(1.0, max_x - min_x)
	var board_height = max(1.0, max_y - min_y)
	
	# Balanced margins on compact mobile screens so tiles stay huge while never kissing HUD bars!
	var compact_screen = (size.x < 680.0 or size.y < 520.0)
	var pad_x = 14.0 if compact_screen else 24.0
	var pad_y = 14.0 if compact_screen else 20.0
	var available_w = max(80.0, size.x - pad_x * 2.0)
	var available_h = max(80.0, size.y - pad_y * 2.0)
	
	# Smart Auto-Zoom & Eye-Friendly Big Tile scaling — always strictly bounded at zoom 1.0!
	var max_scale = 1.25 if compact_screen else 1.05
	if large_tiles:
		max_scale = (2.15 if auto_zoom else 1.75) if compact_screen else (1.75 if auto_zoom else 1.40)
	elif auto_zoom:
		max_scale = 1.85 if compact_screen else 1.48
		
	var base_fit_scale = min(max_scale, min(available_w / board_width, available_h / board_height))
	last_base_fit_scale = base_fit_scale
	var fit_scale = base_fit_scale * clampf(user_zoom, 1.0, 2.2)
	board_scale_changed.emit(base_fit_scale, user_zoom)
	
	# Clamp user pan so the board never drifts off screen when zoomed in
	if user_zoom <= 1.02:
		user_pan = Vector2.ZERO
	else:
		var max_pan_x = maxf(0.0, (board_width * fit_scale - available_w) * 0.55)
		var max_pan_y = maxf(0.0, (board_height * fit_scale - available_h) * 0.55)
		user_pan.x = clampf(user_pan.x, -max_pan_x, max_pan_x)
		user_pan.y = clampf(user_pan.y, -max_pan_y, max_pan_y)
	
	var target_center_x = size.x * 0.5 + user_pan.x
	var target_center_y = size.y * 0.5 + user_pan.y
	var offset_x = target_center_x - ((board_width * fit_scale) * 0.5 + min_x * fit_scale)
	var offset_y = target_center_y - ((board_height * fit_scale) * 0.5 + min_y * fit_scale)

	# Skip redundant repositioning when board bounds & scale did not change (most matches!)
	var layout_sig := "%.1f|%.1f|%.3f|%.1f|%.1f" % [min_x, min_y, fit_scale, offset_x, offset_y]
	if animate and layout_sig == _last_layout_signature:
		return
	_last_layout_signature = layout_sig
	
	for tw in _zoom_tweens:
		if tw and tw.is_valid():
			tw.kill()
	_zoom_tweens.clear()
	
	var should_tween = animate and not reduced_motion and is_inside_tree()
	var batch_tw: Tween = null
	
	for pos in active_tiles.keys():
		var tile = active_tiles[pos]
		if not is_instance_valid(tile):
			continue
		var px = (pos.x * STEP_X + pos.z * LAYER_OFFSET_X) * fit_scale + offset_x
		var py = (pos.y * STEP_Y + pos.z * LAYER_OFFSET_Y) * fit_scale + offset_y
		var target_pos = Vector2(px, py)
		tile.z_index = pos.z * 10
		if should_tween and (tile.position.distance_to(target_pos) > 2.0 or abs(tile.base_scale - fit_scale) > 0.015):
			tile.base_scale = fit_scale
			if batch_tw == null:
				batch_tw = create_tween().set_parallel(true)
				_zoom_tweens.append(batch_tw)
			batch_tw.tween_property(tile, "position", target_pos, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			batch_tw.tween_property(tile, "scale", Vector2(fit_scale, fit_scale), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			tile.position = target_pos
			tile.set_base_scale(fit_scale)

func _is_pos_free_fast(pos: Vector3i, max_z: int) -> bool:
	# O(1) dictionary lookup instead of O(N) full-board scan!
	for z in range(pos.z + 1, max_z + 1):
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				if active_tiles.has(Vector3i(pos.x + dx, pos.y + dy, z)):
					return false
	var left_blocked := false
	for dy in [-1, 0, 1]:
		if active_tiles.has(Vector3i(pos.x - 2, pos.y + dy, pos.z)):
			left_blocked = true
			break
	if not left_blocked:
		return true
	for dy in [-1, 0, 1]:
		if active_tiles.has(Vector3i(pos.x + 2, pos.y + dy, pos.z)):
			return false
	return true

func update_all_tile_states() -> void:
	var max_z := 0
	for p in active_tiles.keys():
		if p.z > max_z:
			max_z = p.z
	for pos in active_tiles.keys():
		var tile = active_tiles[pos]
		var now_free := _is_pos_free_fast(pos, max_z)
		if tile.is_free != now_free or tile._last_state_key.is_empty():
			tile.is_free = now_free
			tile.update_state()

func set_user_zoom(new_zoom: float, animate: bool = false) -> void:
	var clamped = clampf(new_zoom, 1.0, 2.2)
	if absf(clamped - user_zoom) < 0.01:
		return
	user_zoom = clamped
	if user_zoom <= 1.02:
		user_zoom = 1.0
		user_pan = Vector2.ZERO
	user_zoom_changed.emit(user_zoom)
	_center_board(animate)

func reset_user_zoom() -> void:
	user_zoom = 1.0
	user_pan = Vector2.ZERO
	user_zoom_changed.emit(1.0)
	_center_board(true)

func _input(event: InputEvent) -> void:
	if not is_interactive or _is_auto_finishing or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var ev_pos = event.position
		if event.pressed:
			if get_global_rect().has_point(ev_pos):
				_touch_points[event.index] = ev_pos
				_drag_moved = false
				if _touch_points.size() == 2:
					var pts = _touch_points.values()
					_pinch_start_dist = maxf(10.0, pts[0].distance_to(pts[1]))
					_pinch_start_zoom = user_zoom
		else:
			_touch_points.erase(event.index)
			if _touch_points.size() < 2:
				_pinch_start_dist = 0.0
	elif event is InputEventScreenDrag:
		if _touch_points.has(event.index):
			_touch_points[event.index] = event.position
			if _touch_points.size() == 2 and _pinch_start_dist > 0.0:
				var pts = _touch_points.values()
				var cur_dist = maxf(10.0, pts[0].distance_to(pts[1]))
				var ratio = cur_dist / _pinch_start_dist
				set_user_zoom(_pinch_start_zoom * ratio, false)
				_drag_moved = true
			elif _touch_points.size() == 1 and user_zoom > 1.02:
				user_pan += event.relative
				_drag_moved = true
				_center_board(false)

func _highlight_blockers_for(pos: Vector3i) -> String:
	var all_pos: Array[Vector3i] = []
	for p in active_tiles.keys():
		all_pos.append(p)
	var above_blockers: Array[TileView] = []
	var side_blockers: Array[TileView] = []
	for other in all_pos:
		if other.z > pos.z and abs(other.x - pos.x) < 2 and abs(other.y - pos.y) < 2:
			above_blockers.append(active_tiles[other])
		elif other.z == pos.z and abs(other.y - pos.y) < 2 and (other.x == pos.x - 2 or other.x == pos.x + 2):
			side_blockers.append(active_tiles[other])
	if not above_blockers.is_empty():
		for b in above_blockers:
			if is_instance_valid(b) and b.has_method("flash_blocker_cue"):
				b.flash_blocker_cue()
		return "Blocked from above — clear the top tile first!"
	if not side_blockers.is_empty():
		for b in side_blockers:
			if is_instance_valid(b) and b.has_method("flash_blocker_cue"):
				b.flash_blocker_cue()
		return "Blocked on left & right — open one side first!"
	return "This tile is locked — open a side or clear above!"

func _on_tile_clicked(tile: TileView) -> void:
	if not is_interactive or _is_auto_finishing:
		return
		
	_clear_hints()
	
	if not tile.is_free:
		tile.play_invalid_shake()
		_play_sfx("tile_invalid")
		var reason = _highlight_blockers_for(tile.grid_pos)
		blocked_tile_tapped.emit(reason)
		return
		
	if selected_tile == null:
		selected_tile = tile
		tile.is_selected = true
		tile.update_state()
		_play_sfx("tile_select")
		_trigger_haptic(12)
		return
		
	if selected_tile == tile:
		selected_tile.is_selected = false
		selected_tile.update_state()
		selected_tile = null
		_play_sfx("tile_click")
		return
		
	if MahjongTileData.tiles_match(selected_tile.tile_data, tile.tile_data):
		_handle_valid_match(selected_tile, tile)
	else:
		selected_tile.is_selected = false
		selected_tile.update_state()
		
		selected_tile = tile
		tile.is_selected = true
		tile.update_state()
		_play_sfx("tile_select")
		_trigger_haptic(12)

func _handle_valid_match(t1: TileView, t2: TileView) -> void:
	var half_tile = Vector2(TileView.TILE_WIDTH * 0.5, TileView.TILE_HEIGHT * 0.5) * t1.base_scale
	var pos1 = t1.position + half_tile
	var pos2 = t2.position + half_tile
	
	undo_stack.append({
		"pos1": t1.grid_pos,
		"data1": t1.tile_data,
		"pos2": t2.grid_pos,
		"data2": t2.tile_data
	})
	
	active_tiles.erase(t1.grid_pos)
	active_tiles.erase(t2.grid_pos)
	selected_tile = null
	
	moves_count += 1
	move_made.emit(moves_count)
	
	# Zen Flow Combo Tracking
	var now_msec = Time.get_ticks_msec()
	if _last_match_time_msec > 0 and (now_msec - _last_match_time_msec) <= COMBO_WINDOW_MSEC:
		combo_count += 1
	else:
		combo_count = 1
	_last_match_time_msec = now_msec
	if combo_count > max_combo_in_level:
		max_combo_in_level = combo_count
		var sm = _get_save_manager()
		if sm and sm.has_method("record_combo"):
			sm.record_combo(max_combo_in_level)
	combo_changed.emit(combo_count, max_combo_in_level)
	
	# Ascending pentatonic match chime & subtle petal particles
	var am = _get_audio_manager()
	if am and am.has_method("play_combo_match"):
		am.play_combo_match(combo_count)
	else:
		_play_sfx("tile_match")
	_trigger_haptic(20)
	_spawn_match_burst(pos1, pos2)
	
	t1.play_match_animation()
	t2.play_match_animation()
	
	update_all_tile_states()
	pairs_changed.emit(active_tiles.size() / 2)
	
	if active_tiles.is_empty():
		is_interactive = false
		_is_auto_finishing = false
		_set_auto_finish_available(false)
		_play_sfx("victory")
		board_cleared.emit()
	else:
		var sm = _get_save_manager()
		var auto_zoom = bool(sm.get_setting("auto_zoom_enabled", true)) if sm else true
		if auto_zoom and not _is_auto_finishing:
			_center_board(true)
		_check_moves_remaining()
		_update_auto_finish_state()

func _spawn_match_burst(pos1: Vector2, pos2: Vector2) -> void:
	if not is_inside_tree():
		return
	var sm = _get_save_manager()
	if sm and bool(sm.get_setting("reduced_motion", false)):
		return
	MatchVFX.spawn_match_fx(self, pos1, pos2, combo_count, _active_fx_nodes)

func _check_moves_remaining() -> void:
	if find_hint_pair().is_empty():
		no_moves_left.emit()

func _build_active_tile_map() -> Dictionary:
	var m: Dictionary = {}
	for pos in active_tiles.keys():
		m[pos] = active_tiles[pos].tile_data
	return m

## Returns true when <= 10 pairs remain, the board is clearly solvable, and the player can cascade-finish.
func can_auto_finish() -> bool:
	if _is_auto_finishing or active_tiles.size() < 2 or active_tiles.size() > 20:
		return false
	var free_count = 0
	var all_flat = true
	for pos in active_tiles.keys():
		if pos.z > 0:
			all_flat = false
		if active_tiles[pos].is_free:
			free_count += 1
	var mostly_free = float(free_count) / float(active_tiles.size()) >= 0.70
	if not (all_flat or mostly_free):
		return false
	return BoardGenerator.solver_can_solve(_build_active_tile_map())

func _set_auto_finish_available(avail: bool) -> void:
	if _auto_finish_available != avail:
		_auto_finish_available = avail
		auto_finish_available_changed.emit(avail)

func _update_auto_finish_state() -> void:
	if _is_auto_finishing:
		_set_auto_finish_available(false)
		return
	_set_auto_finish_available(can_auto_finish())

## Executes one auto-finish match synchronously (also used by automated tests).
func execute_auto_finish_step() -> bool:
	var pair = find_hint_pair()
	if pair.size() == 2:
		_handle_valid_match(pair[0], pair[1])
		return true
	return false

## Rapidly cascades remaining matches off the board with musical pentatonic chimes!
func start_auto_finish() -> bool:
	if _is_auto_finishing or not can_auto_finish():
		return false
	_is_auto_finishing = true
	is_interactive = false
	_set_auto_finish_available(false)
	_schedule_next_auto_finish_step()
	return true

func _schedule_next_auto_finish_step() -> void:
	if not _is_auto_finishing or active_tiles.is_empty():
		_is_auto_finishing = false
		return
	if _auto_finish_tween and _auto_finish_tween.is_valid():
		_auto_finish_tween.kill()
	_auto_finish_tween = create_tween()
	_auto_finish_tween.tween_interval(0.16)
	_auto_finish_tween.tween_callback(func():
		if not _is_auto_finishing or active_tiles.is_empty():
			return
		if execute_auto_finish_step() and not active_tiles.is_empty():
			_schedule_next_auto_finish_step()
		else:
			_is_auto_finishing = false
			if not active_tiles.is_empty():
				is_interactive = true
	)

func find_hint_pair() -> Array[TileView]:
	# 1. Prefer pairs from the proven solution path to guarantee deadlock-free progression
	for pair in solution_pairs:
		var p1: Vector3i = pair[0]
		var p2: Vector3i = pair[1]
		if active_tiles.has(p1) and active_tiles.has(p2):
			var t1: TileView = active_tiles[p1]
			var t2: TileView = active_tiles[p2]
			if t1.is_free and t2.is_free:
				return [t1, t2]

	# 2. General fallback: search any matching free tiles
	var free_tiles: Array[TileView] = []
	for tile in active_tiles.values():
		if tile.is_free:
			free_tiles.append(tile)
			
	for i in range(free_tiles.size()):
		var t1 = free_tiles[i]
		for j in range(i + 1, free_tiles.size()):
			var t2 = free_tiles[j]
			if MahjongTileData.tiles_match(t1.tile_data, t2.tile_data):
				return [t1, t2]
	return []

func has_active_hint() -> bool:
	var hinted_count := 0
	for tile in active_tiles.values():
		if is_instance_valid(tile) and tile.is_hinted:
			hinted_count += 1
			if hinted_count >= 2:
				return true
	return false

func pulse_active_hint() -> void:
	if not is_inside_tree():
		return
	var sm = _get_save_manager()
	var reduced_motion = bool(sm.get_setting("reduced_motion", false)) if sm else false
	for tile in active_tiles.values():
		if is_instance_valid(tile) and tile.is_hinted:
			tile.update_state()
			if not reduced_motion:
				var base = Vector2(tile.base_scale, tile.base_scale)
				var tw = create_tween()
				tw.tween_property(tile, "scale", base * 1.12, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(tile, "scale", base, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				_zoom_tweens.append(tw)

func request_hint() -> bool:
	_clear_hints()
	var pair = find_hint_pair()
	if pair.size() == 2:
		pair[0].is_hinted = true
		pair[1].is_hinted = true
		pair[0].update_state()
		pair[1].update_state()
		_play_sfx("hint")
		return true
	return false

func _clear_hints() -> void:
	for tile in active_tiles.values():
		if tile.is_hinted:
			tile.is_hinted = false
			tile.update_state()

func undo_move() -> bool:
	if undo_stack.is_empty() or _is_auto_finishing:
		return false
		
	var last_move = undo_stack.pop_back()
	if selected_tile:
		selected_tile.is_selected = false
		selected_tile.update_state()
		selected_tile = null
		
	_clear_hints()
	
	_spawn_tile(last_move["pos1"], last_move["data1"])
	_spawn_tile(last_move["pos2"], last_move["data2"])
	
	_sort_children_by_layer()
	_center_board(false)
	update_all_tile_states()
	
	moves_count = max(0, moves_count - 1)
	combo_count = 0
	move_made.emit(moves_count)
	pairs_changed.emit(active_tiles.size() / 2)
	combo_changed.emit(0, max_combo_in_level)
	_update_auto_finish_state()
	
	_play_sfx("undo")
	return true

## Guaranteed-solvable reshuffle of remaining tiles!
## Uses reverse-peeling on remaining coordinates so reshuffling NEVER lands in another deadlock.
func shuffle_remaining_tiles() -> bool:
	if active_tiles.size() < 2 or _is_auto_finishing:
		return false
		
	_clear_hints()
	if selected_tile:
		selected_tile.is_selected = false
		selected_tile.update_state()
		selected_tile = null
		
	# Pair up existing remaining MahjongTileData objects
	var pool: Array[MahjongTileData] = []
	for pos in active_tiles.keys():
		pool.append(active_tiles[pos].tile_data)
		
	var matched_pairs: Array = []
	while pool.size() >= 2:
		var first = pool.pop_back()
		var found_idx = -1
		for i in range(pool.size()):
			if MahjongTileData.tiles_match(first, pool[i]):
				found_idx = i
				break
		if found_idx >= 0:
			var second = pool[found_idx]
			pool.remove_at(found_idx)
			matched_pairs.append([first, second])
		else:
			var fallback_second = pool.pop_back()
			matched_pairs.append([first, fallback_second])
			
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	for i in range(matched_pairs.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = matched_pairs[i]
		matched_pairs[i] = matched_pairs[j]
		matched_pairs[j] = tmp
		
	# Reverse-peel remaining positions so the shuffled board is guaranteed solvable
	var sim_positions: Array[Vector3i] = []
	for p in active_tiles.keys():
		sim_positions.append(p)
		
	var new_solution: Array[Array] = []
	var new_assignment: Dictionary = {}
	var pair_idx = 0
	
	while sim_positions.size() >= 2 and pair_idx < matched_pairs.size():
		var free_positions: Array[Vector3i] = []
		for p in sim_positions:
			if BoardLayout.is_tile_free(p, sim_positions):
				free_positions.append(p)
		if free_positions.size() < 2:
			# Fallback sort by z descending if remaining shape is degenerate
			sim_positions.sort_custom(func(a, b): return a.z > b.z if a.z != b.z else a.x < b.x)
			free_positions = [sim_positions[0], sim_positions[1]]
		else:
			free_positions.sort_custom(func(a, b): return a.z > b.z if a.z != b.z else a.x < b.x)
		
		var top_n = mini(free_positions.size(), 6)
		var i1 = rng.randi_range(0, top_n - 1)
		var p1 = free_positions[i1]
		free_positions.remove_at(i1)
		var top_n2 = mini(free_positions.size(), 6)
		var i2 = rng.randi_range(0, top_n2 - 1)
		var p2 = free_positions[i2]
		
		var pair_data = matched_pairs[pair_idx]
		pair_idx += 1
		new_assignment[p1] = pair_data[0]
		new_assignment[p2] = pair_data[1]
		new_solution.append([p1, p2])
		sim_positions.erase(p1)
		sim_positions.erase(p2)
		
	for p in new_assignment.keys():
		if active_tiles.has(p):
			active_tiles[p].tile_data = new_assignment[p]
			active_tiles[p]._build_visuals()
			
	solution_pairs = new_solution
	_center_board(false)
	update_all_tile_states()
	_update_auto_finish_state()
	_play_sfx("shuffle")
	return true

func clear_board() -> void:
	_kill_active_tweens()
	_is_auto_finishing = false
	_auto_finish_available = false
	for fx in _active_fx_nodes:
		if is_instance_valid(fx):
			fx.queue_free()
	_active_fx_nodes.clear()
	for tile in active_tiles.values():
		if is_instance_valid(tile):
			tile.queue_free()
	for child in get_children():
		if child is TileView and is_instance_valid(child):
			child.queue_free()
	active_tiles.clear()
	undo_stack.clear()
	solution_pairs.clear()
	selected_tile = null
