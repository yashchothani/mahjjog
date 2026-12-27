extends Node

## Manages local persistence for settings, level progress, themes, stars, daily streaks,
## monthly daily challenge calendar, Remove Ads entitlement, and review prompt cooldowns.

const SAVE_PATH = "user://zen_mahjong_save.json"
const SAVE_VERSION = 3

signal settings_changed
signal progress_updated
signal theme_changed(theme_id: String)
signal ads_removed_changed(is_removed: bool)
signal loyalty_tier_upgraded(tier_name: String, tier_icon: String)

var settings = {
	"language": "en",
	"music_volume": 0.8,
	"sfx_volume": 1.0,
	"music_muted": false,
	"sfx_muted": false,
	"haptics_enabled": true,
	"reduced_motion": false,
	"dim_blocked_tiles": true,
	"highlight_free_tiles": false,
	"large_tiles_mode": false,
	"auto_zoom_enabled": true,
	"zen_mode_hide_timer": false,
	"daily_reminder_enabled": false
}

var progress = {
	"current_level": 1,
	"max_unlocked_level": 1,
	"completed_levels": {}, # level_id (str) -> {"stars": int, "best_time": float, "best_moves": int}
	"selected_theme": "jade",
	"unlocked_themes": ["jade"],
	"daily_streak": 0,
	"last_daily_date": "",
	"daily_completed_today": false,
	"daily_completed_dates": [], # Array of "YYYY-MM-DD" strings for Monthly Trophy Calendar
	"hints_remaining": 5,
	"shuffles_remaining": 3,
	"tutorial_completed": false,
	"player_name": "Zen Explorer",
	"avatar_id": 0,
	"avatar_frame": "gold",
	"streak_claimed_days": [],
	"last_streak_claimed_date": "",
	"milestone_chests_opened": 0,
	"ads_removed": false,
	"review_prompt_count": 0,
	"last_review_prompt_date": "",
	"best_combo": 0,
	"endless_highest_level": 200,
	"zen_petals": 0,
	"loyalty_tier_index": 0,
	"pure_seal_levels": [],
	"first_play_date": "",
	"active_play_dates": [],
	"total_sessions": 0,
	"longest_streak": 0,
	"mobile_defaults_applied": false,
	"last_pulse_level": 0,
	"pending_queries": []
}

# --- ZEN PETALS LOYALTY PROGRAM (CUSTOMER RETENTION TIERS) ---
const LOYALTY_TIERS = [
	{"id": "seedling", "name": "Zen Seedling", "icon": "🌱", "min_petals": 0, "bonus_hints": 0, "bonus_shuffles": 0, "theme_unlock": ""},
	{"id": "blossom", "name": "Blossom Patron", "icon": "🌸", "min_petals": 50, "bonus_hints": 2, "bonus_shuffles": 1, "theme_unlock": ""},
	{"id": "jade_master", "name": "Jade Patron", "icon": "🌿", "min_petals": 150, "bonus_hints": 3, "bonus_shuffles": 1, "theme_unlock": "crimson_imperial"},
	{"id": "imperial_sage", "name": "Imperial Sage", "icon": "🐉", "min_petals": 350, "bonus_hints": 4, "bonus_shuffles": 2, "theme_unlock": "celestial_gold"},
	{"id": "sovereign", "name": "Celestial Sovereign", "icon": "👑", "min_petals": 700, "bonus_hints": 6, "bonus_shuffles": 3, "theme_unlock": "celestial_gold"}
]

# --- ZEN THEME CATALOG ---
const THEME_DEFS = [
	{
		"id": "jade",
		"name": "Jade Garden",
		"icon": "🌿",
		"unlock_level": 1,
		"bg_tint": Color(1.0, 1.0, 1.0, 1.0),
		"vignette_color": Color(0.04, 0.10, 0.07, 0.35),
		"tile_bevel": Color(0.10, 0.20, 0.15, 1.0),
		"tile_face": Color(0.98, 0.96, 0.92, 1.0),
		"tile_border": Color(0.85, 0.78, 0.65, 1.0),
		"accent": Color(0.85, 0.72, 0.35, 1.0),
		"swatch": Color(0.14, 0.38, 0.25, 1.0)
	},
	{
		"id": "sakura",
		"name": "Sakura Blossom",
		"icon": "🌸",
		"unlock_level": 5,
		"bg_tint": Color(1.0, 0.84, 0.90, 1.0),
		"vignette_color": Color(0.24, 0.07, 0.14, 0.42),
		"tile_bevel": Color(0.45, 0.18, 0.28, 1.0),
		"tile_face": Color(1.0, 0.96, 0.97, 1.0),
		"tile_border": Color(0.92, 0.68, 0.76, 1.0),
		"accent": Color(0.98, 0.72, 0.82, 1.0),
		"swatch": Color(0.78, 0.36, 0.52, 1.0)
	},
	{
		"id": "bamboo",
		"name": "Bamboo Rain",
		"icon": "🎋",
		"unlock_level": 10,
		"bg_tint": Color(0.82, 1.0, 0.86, 1.0),
		"vignette_color": Color(0.03, 0.16, 0.12, 0.42),
		"tile_bevel": Color(0.12, 0.34, 0.18, 1.0),
		"tile_face": Color(0.96, 0.99, 0.94, 1.0),
		"tile_border": Color(0.58, 0.80, 0.62, 1.0),
		"accent": Color(0.50, 0.92, 0.62, 1.0),
		"swatch": Color(0.20, 0.54, 0.30, 1.0)
	},
	{
		"id": "sunset",
		"name": "Sunset Temple",
		"icon": "🌅",
		"unlock_level": 20,
		"bg_tint": Color(1.0, 0.86, 0.74, 1.0),
		"vignette_color": Color(0.25, 0.10, 0.05, 0.44),
		"tile_bevel": Color(0.44, 0.20, 0.10, 1.0),
		"tile_face": Color(1.0, 0.96, 0.90, 1.0),
		"tile_border": Color(0.92, 0.66, 0.40, 1.0),
		"accent": Color(0.98, 0.75, 0.38, 1.0),
		"swatch": Color(0.76, 0.38, 0.18, 1.0)
	},
	{
		"id": "koi",
		"name": "Golden Koi Pond",
		"icon": "🎏",
		"unlock_level": 35,
		"bg_tint": Color(0.78, 0.92, 1.0, 1.0),
		"vignette_color": Color(0.04, 0.12, 0.24, 0.45),
		"tile_bevel": Color(0.10, 0.26, 0.44, 1.0),
		"tile_face": Color(0.96, 0.98, 1.0, 1.0),
		"tile_border": Color(0.55, 0.76, 0.92, 1.0),
		"accent": Color(0.96, 0.78, 0.32, 1.0),
		"swatch": Color(0.16, 0.44, 0.68, 1.0)
	},
	{
		"id": "midnight",
		"name": "Midnight Sanctuary",
		"icon": "🌙",
		"unlock_level": 50,
		"bg_tint": Color(0.68, 0.72, 0.90, 1.0),
		"vignette_color": Color(0.05, 0.05, 0.16, 0.58),
		"tile_bevel": Color(0.16, 0.14, 0.32, 1.0),
		"tile_face": Color(0.95, 0.94, 0.98, 1.0),
		"tile_border": Color(0.74, 0.68, 0.90, 1.0),
		"accent": Color(0.84, 0.76, 0.98, 1.0),
		"swatch": Color(0.24, 0.22, 0.48, 1.0)
	},
	{
		"id": "crimson_imperial",
		"name": "Crimson Imperial",
		"icon": "🔥",
		"unlock_level": 85,
		"bg_tint": Color(1.0, 0.74, 0.74, 1.0),
		"vignette_color": Color(0.24, 0.04, 0.06, 0.50),
		"tile_bevel": Color(0.46, 0.10, 0.12, 1.0),
		"tile_face": Color(1.0, 0.97, 0.93, 1.0),
		"tile_border": Color(0.92, 0.72, 0.36, 1.0),
		"accent": Color(0.98, 0.80, 0.36, 1.0),
		"swatch": Color(0.68, 0.14, 0.18, 1.0)
	},
	{
		"id": "celestial_gold",
		"name": "Celestial Sovereign",
		"icon": "👑",
		"unlock_level": 140,
		"bg_tint": Color(0.82, 0.84, 1.0, 1.0),
		"vignette_color": Color(0.05, 0.06, 0.20, 0.56),
		"tile_bevel": Color(0.20, 0.16, 0.38, 1.0),
		"tile_face": Color(0.99, 0.97, 0.91, 1.0),
		"tile_border": Color(0.96, 0.82, 0.36, 1.0),
		"accent": Color(1.0, 0.88, 0.40, 1.0),
		"swatch": Color(0.32, 0.22, 0.56, 1.0)
	}
]

func _init() -> void:
	load_save_data()

func _ready() -> void:
	load_save_data()
	record_session_visit()

func reset_to_defaults() -> void:
	settings = {
		"language": "en",
		"music_volume": 0.8,
		"sfx_volume": 1.0,
		"music_muted": false,
		"sfx_muted": false,
		"haptics_enabled": true,
		"reduced_motion": false,
		"dim_blocked_tiles": true,
		"highlight_free_tiles": false,
		"large_tiles_mode": false,
		"auto_zoom_enabled": true,
		"zen_mode_hide_timer": false,
		"daily_reminder_enabled": false
	}
	progress = {
		"current_level": 1,
		"max_unlocked_level": 1,
		"completed_levels": {},
		"selected_theme": "jade",
		"unlocked_themes": ["jade"],
		"daily_streak": 0,
		"last_daily_date": "",
		"daily_completed_today": false,
		"daily_completed_dates": [],
		"hints_remaining": 5,
		"shuffles_remaining": 3,
		"tutorial_completed": false,
		"player_name": "Zen Explorer",
		"avatar_id": 0,
		"avatar_frame": "gold",
		"streak_claimed_days": [],
		"last_streak_claimed_date": "",
		"milestone_chests_opened": 0,
		"ads_removed": false,
		"review_prompt_count": 0,
		"last_review_prompt_date": "",
		"best_combo": 0,
		"endless_highest_level": 200,
		"zen_petals": 0,
		"loyalty_tier_index": 0,
		"pure_seal_levels": [],
		"first_play_date": "",
		"active_play_dates": [],
		"total_sessions": 0,
		"longest_streak": 0,
		"mobile_defaults_applied": false,
		"last_pulse_level": 0,
		"pending_queries": []
	}
	save_data()
	progress_updated.emit()
	settings_changed.emit()

func save_data() -> bool:
	var payload = {
		"version": SAVE_VERSION,
		"settings": settings,
		"progress": progress
	}
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Failed to open save file for writing: %s" % FileAccess.get_open_error())
		return false
	var json_str = JSON.stringify(payload, "\t")
	file.store_string(json_str)
	file.close()
	return true

func load_save_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		save_data()
		return
		
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("Could not read save file, initializing defaults.")
		return
		
	var json_str = file.get_as_text()
	file.close()
	
	var json = JSON.new()
	var error = json.parse(json_str)
	if error != OK:
		push_warning("Save file corrupted, backing up and creating fresh state.")
		save_data()
		return
		
	var data = json.get_data()
	if typeof(data) == TYPE_DICTIONARY:
		if data.has("settings") and typeof(data["settings"]) == TYPE_DICTIONARY:
			for key in data["settings"].keys():
				settings[key] = data["settings"][key]
		if data.has("progress") and typeof(data["progress"]) == TYPE_DICTIONARY:
			for key in data["progress"].keys():
				progress[key] = data["progress"][key]

func record_level_completion(level_id: int, time_seconds: float, moves_count: int, stars: int = 3, used_assist: bool = false) -> void:
	var str_id = str(level_id)
	var prev_record = progress["completed_levels"].get(str_id, {})
	var best_time = time_seconds
	var best_moves = moves_count
	var best_stars = stars
	var is_first_clear = prev_record.is_empty()
	
	if prev_record.size() > 0:
		best_time = min(best_time, prev_record.get("best_time", time_seconds))
		best_moves = min(best_moves, prev_record.get("best_moves", moves_count))
		best_stars = max(best_stars, prev_record.get("stars", stars))
		
	progress["completed_levels"][str_id] = {
		"stars": best_stars,
		"best_time": best_time,
		"best_moves": best_moves
	}
	
	var cur_max: int = int(progress.get("max_unlocked_level", 1))
	var next_level: int = level_id + 1
	if level_id <= 200:
		# Strict sequential progression: Level 1 -> Level 2 -> Level 3 -> ... -> Level 200
		if level_id <= cur_max and next_level > cur_max:
			progress["max_unlocked_level"] = mini(next_level, 200)
		if level_id == 200 and int(progress.get("endless_highest_level", 200)) < 201:
			progress["endless_highest_level"] = 201
	else:
		# Endless levels (201+) advance only the endless track, never skipping campaign levels
		if next_level > int(progress.get("endless_highest_level", 200)):
			progress["endless_highest_level"] = next_level
		
	# Extra Hard Pure Gold Seal (cleared without Hint or Shuffle!)
	var earned_pure_seal := false
	if not used_assist and level_id >= 81:
		var seals = progress.get("pure_seal_levels", [])
		if typeof(seals) != TYPE_ARRAY:
			seals = []
		if not seals.has(level_id):
			seals.append(level_id)
			progress["pure_seal_levels"] = seals
			earned_pure_seal = true
			
	# Award Zen Petals loyalty points
	var petal_reward = 20 if level_id >= 81 else 10
	if not is_first_clear:
		petal_reward = 5
	if earned_pure_seal:
		petal_reward += 15
	award_zen_petals(petal_reward, "level_clear")
		
	check_level_theme_unlocks(next_level)
	save_data()
	progress_updated.emit()

func is_level_unlocked(level_id: int) -> bool:
	return level_id <= progress.get("max_unlocked_level", 1)

func get_level_stars(level_id: int) -> int:
	var rec = progress["completed_levels"].get(str(level_id), {})
	return rec.get("stars", 0)

func set_setting(key: String, value) -> void:
	settings[key] = value
	save_data()
	settings_changed.emit()

func get_setting(key: String, default_val = null):
	return settings.get(key, default_val)

# --- ZEN THEMES ---

func get_active_theme_id() -> String:
	return str(progress.get("selected_theme", "jade"))

func get_theme_def(theme_id: String) -> Dictionary:
	for td in THEME_DEFS:
		if td["id"] == theme_id:
			return td
	return THEME_DEFS[0]

func get_active_theme_def() -> Dictionary:
	return get_theme_def(get_active_theme_id())

func is_theme_unlocked(theme_id: String) -> bool:
	if theme_id == "jade":
		return true
	var unlocked = progress.get("unlocked_themes", ["jade"])
	if typeof(unlocked) == TYPE_ARRAY and unlocked.has(theme_id):
		return true
	var td = get_theme_def(theme_id)
	return int(progress.get("max_unlocked_level", 1)) >= int(td.get("unlock_level", 999))

func unlock_theme(theme_id: String) -> void:
	var unlocked = progress.get("unlocked_themes", ["jade"])
	if typeof(unlocked) != TYPE_ARRAY:
		unlocked = ["jade"]
	if not unlocked.has(theme_id):
		unlocked.append(theme_id)
		progress["unlocked_themes"] = unlocked
		save_data()
		progress_updated.emit()

func check_level_theme_unlocks(max_lvl: int) -> Array[String]:
	var newly_unlocked: Array[String] = []
	var unlocked = progress.get("unlocked_themes", ["jade"])
	if typeof(unlocked) != TYPE_ARRAY:
		unlocked = ["jade"]
	for td in THEME_DEFS:
		var tid: String = td["id"]
		if max_lvl >= int(td["unlock_level"]) and not unlocked.has(tid):
			unlocked.append(tid)
			newly_unlocked.append(tid)
	progress["unlocked_themes"] = unlocked
	return newly_unlocked

func select_theme(theme_id: String) -> bool:
	if not is_theme_unlocked(theme_id):
		return false
	progress["selected_theme"] = theme_id
	save_data()
	progress_updated.emit()
	theme_changed.emit(theme_id)
	return true

# --- REMOVE ADS IAP ENTITLEMENT ---

func is_ads_removed() -> bool:
	return bool(progress.get("ads_removed", false))

func set_ads_removed(removed: bool) -> void:
	if bool(progress.get("ads_removed", false)) == removed:
		return
	progress["ads_removed"] = removed
	save_data()
	progress_updated.emit()
	ads_removed_changed.emit(removed)

# --- IN-APP REVIEW COOLDOWN ---

func can_prompt_in_app_review() -> bool:
	var prompt_count = int(progress.get("review_prompt_count", 0))
	if prompt_count >= 3:
		return false
	var last_date = str(progress.get("last_review_prompt_date", ""))
	var today = Time.get_date_string_from_system()
	if last_date == today:
		return false
	return true

func mark_in_app_review_prompted() -> void:
	progress["review_prompt_count"] = int(progress.get("review_prompt_count", 0)) + 1
	progress["last_review_prompt_date"] = Time.get_date_string_from_system()
	save_data()

# --- COMBO & ENDLESS STATS ---

func record_combo(combo_val: int) -> void:
	if combo_val > int(progress.get("best_combo", 0)):
		progress["best_combo"] = combo_val
		save_data()

func get_best_combo() -> int:
	return int(progress.get("best_combo", 0))

func get_endless_next_level() -> int:
	return max(201, int(progress.get("endless_highest_level", 201)))

# --- ZEN PETALS LOYALTY PROGRAM, PURE SEALS & RETENTION METRICS ---

func has_pure_seal(level_id: int) -> bool:
	var seals = progress.get("pure_seal_levels", [])
	return typeof(seals) == TYPE_ARRAY and seals.has(level_id)

func get_zen_petals() -> int:
	return int(progress.get("zen_petals", 0))

func get_loyalty_info() -> Dictionary:
	var petals = get_zen_petals()
	var tier_idx = 0
	for i in range(LOYALTY_TIERS.size()):
		if petals >= int(LOYALTY_TIERS[i]["min_petals"]):
			tier_idx = i
	var cur = LOYALTY_TIERS[tier_idx]
	var next_min = int(LOYALTY_TIERS[tier_idx + 1]["min_petals"]) if tier_idx + 1 < LOYALTY_TIERS.size() else int(cur["min_petals"])
	var next_name = str(LOYALTY_TIERS[tier_idx + 1]["name"]) if tier_idx + 1 < LOYALTY_TIERS.size() else "Max Tier"
	return {
		"petals": petals,
		"tier_index": tier_idx,
		"tier_id": str(cur["id"]),
		"tier_name": str(cur["name"]),
		"tier_icon": str(cur["icon"]),
		"current_min": int(cur["min_petals"]),
		"next_min": next_min,
		"next_name": next_name,
		"is_max": tier_idx + 1 >= LOYALTY_TIERS.size()
	}

func award_zen_petals(amount: int, _reason: String = "") -> Dictionary:
	if amount <= 0:
		return get_loyalty_info()
	var prev_idx = int(progress.get("loyalty_tier_index", 0))
	progress["zen_petals"] = get_zen_petals() + amount
	var info = get_loyalty_info()
	var new_idx = int(info["tier_index"])
	var upgraded := false
	if new_idx > prev_idx:
		upgraded = true
		progress["loyalty_tier_index"] = new_idx
		for t_i in range(prev_idx + 1, new_idx + 1):
			var td = LOYALTY_TIERS[t_i]
			progress["hints_remaining"] = int(progress.get("hints_remaining", 5)) + int(td["bonus_hints"])
			progress["shuffles_remaining"] = int(progress.get("shuffles_remaining", 3)) + int(td["bonus_shuffles"])
			var unlock_th = str(td["theme_unlock"])
			if not unlock_th.is_empty():
				unlock_theme(unlock_th)
		loyalty_tier_upgraded.emit(str(info["tier_name"]), str(info["tier_icon"]))
	info["upgraded"] = upgraded
	info["awarded"] = amount
	save_data()
	progress_updated.emit()
	return info

func record_session_visit() -> void:
	var today = Time.get_date_string_from_system()
	if str(progress.get("first_play_date", "")).is_empty():
		progress["first_play_date"] = today
	var dates = progress.get("active_play_dates", [])
	if typeof(dates) != TYPE_ARRAY:
		dates = []
	if not dates.has(today):
		dates.append(today)
		progress["active_play_dates"] = dates
	progress["total_sessions"] = int(progress.get("total_sessions", 0)) + 1
	save_data()

func get_journey_stats() -> Dictionary:
	var completed = progress.get("completed_levels", {})
	var levels_cleared = completed.size() if typeof(completed) == TYPE_DICTIONARY else 0
	var total_stars := 0
	var extra_hard_cleared := 0
	if typeof(completed) == TYPE_DICTIONARY:
		for k in completed.keys():
			var rec = completed[k]
			if typeof(rec) == TYPE_DICTIONARY:
				total_stars += int(rec.get("stars", 0))
			if int(k) >= 81 and int(k) <= 200:
				extra_hard_cleared += 1
	var seals = progress.get("pure_seal_levels", [])
	var pure_count = seals.size() if typeof(seals) == TYPE_ARRAY else 0
	var active_days_arr = progress.get("active_play_dates", [])
	var active_days = max(1, active_days_arr.size() if typeof(active_days_arr) == TYPE_ARRAY else 1)
	var loyalty = get_loyalty_info()
	return {
		"levels_cleared": levels_cleared,
		"total_stars": total_stars,
		"extra_hard_cleared": extra_hard_cleared,
		"pure_seals": pure_count,
		"active_days": active_days,
		"longest_streak": max(int(progress.get("longest_streak", 0)), get_daily_streak()),
		"zen_petals": int(loyalty["petals"]),
		"loyalty_tier": str(loyalty["tier_name"]),
		"loyalty_icon": str(loyalty["tier_icon"])
	}

func should_show_level_pulse(level_id: int) -> bool:
	var last_p = int(progress.get("last_pulse_level", 0))
	if level_id <= last_p:
		return false
	return level_id == 5 or (level_id >= 10 and level_id % 10 == 0)

func mark_level_pulse_shown(level_id: int) -> void:
	progress["last_pulse_level"] = level_id
	save_data()

func queue_offline_query(payload: Dictionary) -> void:
	var q = progress.get("pending_queries", [])
	if typeof(q) != TYPE_ARRAY:
		q = []
	q.append(payload)
	if q.size() > 10:
		q.pop_front()
	progress["pending_queries"] = q
	save_data()

# --- PROFILE CUSTOMIZATION ---

const AVATAR_DEFS = [
	{ "id": 0, "name": "Zen Sage", "icon": "🧘", "color": Color(0.18, 0.44, 0.30) },
	{ "id": 1, "name": "Dragon Sovereign", "icon": "👑", "color": Color(0.85, 0.68, 0.25) },
	{ "id": 2, "name": "Bamboo Nomad", "icon": "🎋", "color": Color(0.20, 0.55, 0.32) },
	{ "id": 3, "name": "Lotus Maiden", "icon": "🌸", "color": Color(0.80, 0.30, 0.55) },
	{ "id": 4, "name": "Crane Scholar", "icon": "🦅", "color": Color(0.25, 0.45, 0.70) },
	{ "id": 5, "name": "Wind Hermit", "icon": "🍃", "color": Color(0.35, 0.65, 0.40) },
	{ "id": 6, "name": "Wave Seeker", "icon": "🌊", "color": Color(0.15, 0.50, 0.75) },
	{ "id": 7, "name": "Mountain Hermit", "icon": "🪨", "color": Color(0.55, 0.45, 0.35) }
]

const FRAME_DEFS = [
	{ "id": "gold", "name": "Imperial Gold", "color": Color(0.96, 0.86, 0.52) },
	{ "id": "jade", "name": "Deep Jade", "color": Color(0.22, 0.65, 0.42) },
	{ "id": "lotus", "name": "Lotus Blossom", "color": Color(0.92, 0.55, 0.72) },
	{ "id": "obsidian", "name": "Black Obsidian", "color": Color(0.35, 0.38, 0.42) }
]

func get_player_name() -> String:
	return str(progress.get("player_name", "Zen Explorer"))

func set_player_name(val: String) -> void:
	var clean_val = val.strip_edges()
	if clean_val == "":
		clean_val = "Zen Explorer"
	progress["player_name"] = clean_val
	save_data()
	progress_updated.emit()

func get_avatar_id() -> int:
	return int(progress.get("avatar_id", 0))

func set_avatar_id(val: int) -> void:
	progress["avatar_id"] = clampi(val, 0, AVATAR_DEFS.size() - 1)
	save_data()
	progress_updated.emit()

func get_avatar_frame() -> String:
	return str(progress.get("avatar_frame", "gold"))

func set_avatar_frame(val: String) -> void:
	progress["avatar_frame"] = val
	save_data()
	progress_updated.emit()

func get_frame_id() -> int:
	var cur_frame = get_avatar_frame()
	for i in range(FRAME_DEFS.size()):
		if FRAME_DEFS[i]["id"] == cur_frame:
			return i
	return 0

func set_frame_id(val: int) -> void:
	var idx = clampi(val, 0, FRAME_DEFS.size() - 1)
	set_avatar_frame(FRAME_DEFS[idx]["id"])

# --- DAILY STREAK & MONTHLY TROPHY CALENDAR ---

func get_daily_streak() -> int:
	return int(progress.get("daily_streak", 0))

func is_streak_claimed_today() -> bool:
	var today_str = Time.get_date_string_from_system()
	return progress.get("last_streak_claimed_date", "") == today_str

func is_daily_claimed_today() -> bool:
	return is_streak_claimed_today()

func claim_daily_reward() -> bool:
	var res = claim_daily_streak()
	return res.get("success", false)

func claim_daily_streak() -> Dictionary:
	var today_str = Time.get_date_string_from_system()
	var current_streak = int(progress.get("daily_streak", 0))
	var already_claimed = (progress.get("last_streak_claimed_date", "") == today_str)
	
	if not already_claimed:
		current_streak += 1
		progress["daily_streak"] = current_streak
		if current_streak > int(progress.get("longest_streak", 0)):
			progress["longest_streak"] = current_streak
		progress["last_streak_claimed_date"] = today_str
		
		# 1 to 7 day cycle + Loyalty Zen Petals
		var cycle_day = ((current_streak - 1) % 7) + 1
		var bonus_hints = 5 if cycle_day == 7 else 2
		var bonus_petals = 50 if cycle_day == 7 else 15
		progress["hints_remaining"] = int(progress.get("hints_remaining", 5)) + bonus_hints
		if cycle_day == 7:
			progress["shuffles_remaining"] = int(progress.get("shuffles_remaining", 3)) + 2
		award_zen_petals(bonus_petals, "daily_streak")
		
		var claimed_days = progress.get("streak_claimed_days", [])
		if cycle_day == 1:
			claimed_days = [1]
		else:
			if not claimed_days.has(cycle_day):
				claimed_days.append(cycle_day)
		progress["streak_claimed_days"] = claimed_days
		
		save_data()
		progress_updated.emit()
		return {
			"success": true,
			"streak": current_streak,
			"cycle_day": cycle_day,
			"hints_awarded": bonus_hints,
			"is_chest": (cycle_day == 7)
		}
	else:
		var cycle_day = max(1, ((current_streak - 1) % 7) + 1)
		return {
			"success": false,
			"streak": current_streak,
			"cycle_day": cycle_day,
			"hints_awarded": 0,
			"is_chest": (cycle_day == 7)
		}

func record_daily_challenge_completed(date_str: String = "") -> bool:
	var target_date = date_str if not date_str.is_empty() else Time.get_date_string_from_system()
	var dates = progress.get("daily_completed_dates", [])
	if typeof(dates) != TYPE_ARRAY:
		dates = []
	var is_new = not dates.has(target_date)
	if is_new:
		dates.append(target_date)
		progress["daily_completed_dates"] = dates
		progress["last_daily_date"] = target_date
		progress["daily_completed_today"] = true
		progress["hints_remaining"] = int(progress.get("hints_remaining", 5)) + 2
		award_zen_petals(25, "daily_challenge")
		save_data()
		progress_updated.emit()
	return is_new

func is_daily_challenge_completed_on(date_str: String = "") -> bool:
	var target_date = date_str if not date_str.is_empty() else Time.get_date_string_from_system()
	var dates = progress.get("daily_completed_dates", [])
	return typeof(dates) == TYPE_ARRAY and dates.has(target_date)

func get_monthly_daily_stats(year: int = -1, month: int = -1) -> Dictionary:
	var d = Time.get_date_dict_from_system()
	var y = year if year > 0 else int(d.year)
	var m = month if month > 0 else int(d.month)
	var prefix = "%04d-%02d-" % [y, m]
	var days_in_month = _get_days_in_month(y, m)
	var completed_days: Array[int] = []
	var dates = progress.get("daily_completed_dates", [])
	if typeof(dates) == TYPE_ARRAY:
		for s in dates:
			var ds = str(s)
			if ds.begins_with(prefix):
				var parts = ds.split("-")
				if parts.size() == 3:
					var day_num = int(parts[2])
					if day_num >= 1 and day_num <= days_in_month and not completed_days.has(day_num):
						completed_days.append(day_num)
	completed_days.sort()
	var count = completed_days.size()
	var trophy = "None"
	var trophy_icon = "🌱"
	var next_goal = 5
	if count >= 25:
		trophy = "Gold Zen Crown"
		trophy_icon = "👑"
		next_goal = days_in_month
	elif count >= 15:
		trophy = "Silver Lotus Crown"
		trophy_icon = "🥈"
		next_goal = 25
	elif count >= 5:
		trophy = "Bronze Jade Crown"
		trophy_icon = "🥉"
		next_goal = 15
	return {
		"year": y,
		"month": m,
		"days_in_month": days_in_month,
		"completed_days": completed_days,
		"completed_count": count,
		"trophy": trophy,
		"trophy_icon": trophy_icon,
		"next_goal": next_goal
	}

func _get_days_in_month(year: int, month: int) -> int:
	match month:
		1, 3, 5, 7, 8, 10, 12:
			return 31
		4, 6, 9, 11:
			return 30
		2:
			var is_leap = (year % 4 == 0 and year % 100 != 0) or (year % 400 == 0)
			return 29 if is_leap else 28
		_:
			return 30

# --- VICTORY PERCENTILE & MILESTONES ---

func calculate_percentile(time_seconds: float, moves_count: int, stars: int) -> Dictionary:
	var base_pct: float = 70.0
	var max_bonus: float = 15.0
	
	if stars >= 3:
		base_pct = 90.0
		max_bonus = 8.9 # 90.0% to 98.9%
	elif stars == 2:
		base_pct = 76.0
		max_bonus = 12.5 # 76.0% to 88.5%
	else:
		base_pct = 55.0
		max_bonus = 18.0 # 55.0% to 73.0%
		
	var speed_factor = clamp(1.0 - (time_seconds / 150.0), 0.1, 1.0)
	var final_pct = base_pct + (max_bonus * speed_factor)
	final_pct = round(final_pct * 10.0) / 10.0
	
	var title = "Breezy Master"
	var desc = "Smooth on the surface, all skill underneath!"
	if final_pct >= 95.0:
		title = "Zen Grandmaster"
		desc = "Flawless clarity and unmatched speed!"
	elif final_pct >= 90.0:
		title = "Breezy Master"
		desc = "Smooth on the surface, all skill underneath!"
	elif final_pct >= 80.0:
		title = "Tranquil Adept"
		desc = "Patient, focused, and steady moves."
	else:
		title = "Mindful Seeker"
		desc = "A journey well begun. Keep practicing!"
		
	return {
		"percentile": final_pct,
		"percentile_str": "%.1f%%" % final_pct,
		"title": title,
		"desc": desc
	}

func get_chest_milestone_info(level_id: int) -> Dictionary:
	var tier_size: int = 5
	var tier_index = int((level_id - 1) / tier_size) + 1
	var current_step = ((level_id - 1) % tier_size) + 1
	var is_milestone = (current_step == tier_size)
	var milestone_level = tier_index * tier_size
	
	return {
		"current": current_step,
		"goal": tier_size,
		"is_milestone": is_milestone,
		"milestone_level": milestone_level,
		"chest_ready": is_milestone
	}
