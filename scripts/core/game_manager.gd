extends Node

## Global Game Controller coordinating scene changes, active level state,
## Daily Challenge date seeds, Endless Zen Mode, and transitions.

signal level_started(level_id: int)
signal level_completed(level_id: int, time_taken: float, moves: int)

var active_level_id: int = 1
var is_daily_challenge: bool = false
var daily_date_string: String = ""
var daily_seed_offset: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func start_level(level_id: int) -> void:
	active_level_id = level_id
	is_daily_challenge = false
	daily_seed_offset = 0
	get_tree().change_scene_to_file("res://scenes/gameplay/gameplay.tscn")
	level_started.emit(level_id)

func start_daily_challenge(date_override: String = "") -> void:
	is_daily_challenge = true
	var year: int
	var month: int
	var day: int
	if not date_override.is_empty():
		var parts = date_override.split("-")
		if parts.size() == 3:
			year = int(parts[0])
			month = int(parts[1])
			day = int(parts[2])
		else:
			var d = Time.get_date_dict_from_system()
			year = int(d.year)
			month = int(d.month)
			day = int(d.day)
	else:
		var date_dict = Time.get_date_dict_from_system()
		year = int(date_dict.year)
		month = int(date_dict.month)
		day = int(date_dict.day)
	daily_date_string = "%04d-%02d-%02d" % [year, month, day]
	var date_hash = year * 10000 + month * 100 + day
	# Rotate across 120 handcrafted boards with a unique daily tile seed
	active_level_id = (date_hash % 120) + 1
	daily_seed_offset = (date_hash % 997) + 1
	get_tree().change_scene_to_file("res://scenes/gameplay/gameplay.tscn")
	level_started.emit(active_level_id)

func start_endless_mode() -> void:
	var sm = get_node_or_null("/root/SaveManager")
	var next_endless = sm.get_endless_next_level() if (sm and sm.has_method("get_endless_next_level")) else 201
	start_level(next_endless)

func return_to_main_menu() -> void:
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_menu_music"):
		am.play_menu_music()
	get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn")

func open_level_select() -> void:
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_menu_music"):
		am.play_menu_music()
	get_tree().change_scene_to_file("res://scenes/menus/level_select.tscn")

func open_settings() -> void:
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_menu_music"):
		am.play_menu_music()
	get_tree().change_scene_to_file("res://scenes/settings/settings.tscn")
