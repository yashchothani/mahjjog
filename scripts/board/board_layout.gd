class_name BoardLayout
extends RefCounted

## Manages 3D grid layouts for Mahjong Solitaire boards.
## Each tile occupies a 2x2 footprint in x and y, and 1 unit in z.

var name: String = ""
var positions: Array[Vector3i] = []
var tier: String = "Novice"

func _init(p_name: String = "", p_positions: Array[Vector3i] = [], p_tier: String = "Novice"):
	name = p_name
	positions = p_positions
	tier = p_tier

static func is_blocked_above(pos: Vector3i, all_positions: Array[Vector3i]) -> bool:
	for other in all_positions:
		if other.z > pos.z:
			# Must overlap in 2D footprint (width 2, height 2)
			if abs(other.x - pos.x) < 2 and abs(other.y - pos.y) < 2:
				return true
	return false

static func is_blocked_left(pos: Vector3i, all_positions: Array[Vector3i]) -> bool:
	for other in all_positions:
		if other.z == pos.z:
			# Touching left edge: other.x is 2 units to the left, and overlapping in y
			if other.x == pos.x - 2 and abs(other.y - pos.y) < 2:
				return true
	return false

static func is_blocked_right(pos: Vector3i, all_positions: Array[Vector3i]) -> bool:
	for other in all_positions:
		if other.z == pos.z:
			# Touching right edge: other.x is 2 units to the right, and overlapping in y
			if other.x == pos.x + 2 and abs(other.y - pos.y) < 2:
				return true
	return false

static func is_tile_free(pos: Vector3i, all_positions: Array[Vector3i]) -> bool:
	if is_blocked_above(pos, all_positions):
		return false
	var left_blocked = is_blocked_left(pos, all_positions)
	var right_blocked = is_blocked_right(pos, all_positions)
	return (not left_blocked) or (not right_blocked)

# ========================================================
# LAYOUT DEFINITIONS
# ========================================================

static var _layout_cache: Dictionary = {}

static func get_layout_by_id(id: int) -> BoardLayout:
	if _layout_cache.has(id):
		return _layout_cache[id]
	var layout: BoardLayout
	match id:
		1: layout = create_mini_turtle()
		2: layout = create_pyramid_small()
		3: layout = create_diamond()
		4: layout = create_cross()
		5: layout = create_garden_gateway()
		6: layout = create_twin_peaks()
		7: layout = create_fortress()
		8: layout = create_butterfly()
		9: layout = create_pagoda()
		10: layout = create_classic_turtle()
		_:
			layout = create_master_layout(id)
	_layout_cache[id] = layout
	return layout

static func create_mini_turtle():
	# 36 tiles - Fast, elegant tutorial and quick play layout
	var pos: Array[Vector3i] = []
	# Layer 0 (26 tiles)
	# Center 4x4 grid of 2x2 tiles
	for y in [2, 4, 6]:
		for x in [4, 6, 8, 10]:
			pos.append(Vector3i(x, y, 0)) # 12 tiles
	for y in [0, 8]:
		for x in [6, 8]:
			pos.append(Vector3i(x, y, 0)) # 4 tiles
	# Wing tiles on left and right
	pos.append(Vector3i(0, 4, 0))
	pos.append(Vector3i(2, 4, 0))
	pos.append(Vector3i(12, 4, 0))
	pos.append(Vector3i(14, 4, 0))
	# Flipper feet
	pos.append(Vector3i(2, 2, 0))
	pos.append(Vector3i(2, 6, 0))
	pos.append(Vector3i(12, 2, 0))
	pos.append(Vector3i(12, 6, 0))
	# Layer 1 (6 tiles)
	pos.append(Vector3i(6, 3, 1))
	pos.append(Vector3i(8, 3, 1))
	pos.append(Vector3i(6, 5, 1))
	pos.append(Vector3i(8, 5, 1))
	pos.append(Vector3i(4, 4, 1))
	pos.append(Vector3i(10, 4, 1))
	# Layer 2 (4 tiles)
	pos.append(Vector3i(6, 4, 2))
	pos.append(Vector3i(8, 4, 2))
	pos.append(Vector3i(7, 3, 2))
	pos.append(Vector3i(7, 5, 2))
	return BoardLayout.new("Mini Turtle", pos)

static func create_pyramid_small():
	# 34 tiles - stepped jade pyramid
	var pos: Array[Vector3i] = []
	# Layer 0 (6x4 = 24 tiles base)
	for y in range(0, 8, 2):
		for x in range(0, 12, 2):
			pos.append(Vector3i(x, y, 0))
	# Layer 1 (4x2 = 8 tiles step)
	for y in range(2, 6, 2):
		for x in range(2, 10, 2):
			pos.append(Vector3i(x, y, 1))
	# Layer 2 (2 tiles peak)
	pos.append(Vector3i(4, 3, 2))
	pos.append(Vector3i(6, 3, 2))
	return BoardLayout.new("Jade Pyramid", pos)

static func create_diamond():
	# 32 tiles diamond
	var pos: Array[Vector3i] = []
	var rows = [
		[6],
		[4, 6, 8],
		[2, 4, 6, 8, 10],
		[0, 2, 4, 6, 8, 10, 12],
		[2, 4, 6, 8, 10],
		[4, 6, 8],
		[6]
	]
	var y = 0
	for row in rows:
		for x in row:
			pos.append(Vector3i(x, y, 0))
		y += 2
	# Layer 1
	pos.append(Vector3i(6, 4, 1))
	pos.append(Vector3i(4, 6, 1))
	pos.append(Vector3i(6, 6, 1))
	pos.append(Vector3i(8, 6, 1))
	pos.append(Vector3i(6, 8, 1))
	pos.append(Vector3i(6, 6, 2)) # Layer 2 center
	pos.append(Vector3i(6, 2, 1))
	return BoardLayout.new("Champagne Diamond", pos)

static func create_cross():
	# 24 tiles
	var pos: Array[Vector3i] = []
	for x in range(0, 16, 2):
		pos.append(Vector3i(x, 6, 0))
	for y in [0, 2, 4, 8, 10, 12]:
		pos.append(Vector3i(6, y, 0))
		pos.append(Vector3i(8, y, 0))
	pos.append(Vector3i(6, 5, 1))
	pos.append(Vector3i(8, 5, 1))
	pos.append(Vector3i(6, 7, 1))
	pos.append(Vector3i(8, 7, 1))
	return BoardLayout.new("Golden Cross", pos)

static func create_garden_gateway():
	# 36 tiles Torii gate structure
	var pos: Array[Vector3i] = []
	for y in range(0, 12, 2):
		pos.append(Vector3i(2, y, 0))
		pos.append(Vector3i(10, y, 0))
	for x in range(0, 16, 2):
		pos.append(Vector3i(x, 0, 1))
	for x in range(2, 14, 2):
		pos.append(Vector3i(x, 2, 1))
	pos.append(Vector3i(0, 10, 0))
	pos.append(Vector3i(4, 10, 0))
	pos.append(Vector3i(8, 10, 0))
	pos.append(Vector3i(12, 10, 0))
	pos.append(Vector3i(2, 0, 2))
	pos.append(Vector3i(4, 0, 2))
	pos.append(Vector3i(6, 0, 2))
	pos.append(Vector3i(8, 0, 2))
	pos.append(Vector3i(10, 0, 2))
	pos.append(Vector3i(12, 0, 2))
	return BoardLayout.new("Garden Gateway", pos)

static func create_twin_peaks():
	# 40 tiles
	var pos: Array[Vector3i] = []
	for peak_offset in [0, 8]:
		for y in range(0, 6, 2):
			for x in range(0, 6, 2):
				pos.append(Vector3i(x + peak_offset, y, 0))
		for y in range(1, 5, 2):
			for x in range(1, 5, 2):
				pos.append(Vector3i(x + peak_offset, y, 1))
		pos.append(Vector3i(2 + peak_offset, 2, 2))
	for x in range(4, 10, 2):
		pos.append(Vector3i(x, 6, 0))
		pos.append(Vector3i(x, 8, 0))
	return BoardLayout.new("Twin Peaks", pos)

static func create_fortress():
	# 40 tiles
	var pos: Array[Vector3i] = []
	for x in range(0, 14, 2):
		pos.append(Vector3i(x, 0, 0))
		pos.append(Vector3i(x, 10, 0))
	for y in range(2, 10, 2):
		pos.append(Vector3i(0, y, 0))
		pos.append(Vector3i(12, y, 0))
	pos.append(Vector3i(0, 0, 1))
	pos.append(Vector3i(2, 0, 1))
	pos.append(Vector3i(10, 0, 1))
	pos.append(Vector3i(12, 0, 1))
	pos.append(Vector3i(0, 10, 1))
	pos.append(Vector3i(2, 10, 1))
	pos.append(Vector3i(10, 10, 1))
	pos.append(Vector3i(12, 10, 1))
	pos.append(Vector3i(4, 4, 0))
	pos.append(Vector3i(6, 4, 0))
	pos.append(Vector3i(8, 4, 0))
	pos.append(Vector3i(4, 6, 0))
	pos.append(Vector3i(6, 6, 0))
	pos.append(Vector3i(8, 6, 0))
	pos.append(Vector3i(6, 4, 1))
	pos.append(Vector3i(6, 6, 1))
	return BoardLayout.new("Jade Fortress", pos)

static func create_butterfly():
	# 48 tiles
	var pos: Array[Vector3i] = []
	var wing_shapes = [
		[2, 4],
		[0, 2, 4, 6],
		[0, 2, 4, 6],
		[2, 4]
	]
	var y = 0
	for row in wing_shapes:
		for x in row:
			pos.append(Vector3i(x, y, 0))
			pos.append(Vector3i(18 - x, y, 0))
		y += 2
	for body_y in range(0, 8, 2):
		pos.append(Vector3i(8, body_y, 0))
		pos.append(Vector3i(10, body_y, 0))
	pos.append(Vector3i(2, 2, 1))
	pos.append(Vector3i(4, 2, 1))
	pos.append(Vector3i(2, 4, 1))
	pos.append(Vector3i(4, 4, 1))
	pos.append(Vector3i(14, 2, 1))
	pos.append(Vector3i(16, 2, 1))
	pos.append(Vector3i(14, 4, 1))
	pos.append(Vector3i(16, 4, 1))
	pos.append(Vector3i(6, 0, 1))
	pos.append(Vector3i(12, 0, 1))
	pos.append(Vector3i(6, 6, 1))
	pos.append(Vector3i(12, 6, 1))
	return BoardLayout.new("Emerald Butterfly", pos)

static func create_pagoda():
	# 50 tiles
	var pos: Array[Vector3i] = []
	for x in range(2, 12, 2):
		for y in [6, 8]:
			pos.append(Vector3i(x, y, 0))
	for x in range(0, 14, 2):
		pos.append(Vector3i(x, 6, 1))
	for x in range(3, 11, 2):
		for y in [4, 6]:
			pos.append(Vector3i(x, y, 1))
	for x in range(1, 13, 2):
		pos.append(Vector3i(x, 4, 2))
	for x in range(4, 10, 2):
		for y in [2, 4]:
			pos.append(Vector3i(x, y, 2))
	for x in range(3, 13, 2):
		pos.append(Vector3i(x, 2, 3))
	pos.append(Vector3i(6, 0, 3))
	pos.append(Vector3i(7, 0, 3))
	pos.append(Vector3i(6, 1, 4))
	pos.append(Vector3i(7, 1, 4))
	pos.append(Vector3i(0, 8, 0))
	pos.append(Vector3i(12, 8, 0))
	pos.append(Vector3i(4, 10, 0))
	pos.append(Vector3i(8, 10, 0))
	return BoardLayout.new("Misty Pagoda", pos)

static func create_classic_turtle():
	# The legendary 144-tile Turtle layout!
	var pos: Array[Vector3i] = []
	for x in range(4, 24, 2):
		pos.append(Vector3i(x, 0, 0))
	for x in range(6, 22, 2):
		pos.append(Vector3i(x, 2, 0))
	for x in range(4, 24, 2):
		pos.append(Vector3i(x, 4, 0))
	pos.append(Vector3i(-2, 7, 0))
	pos.append(Vector3i(0, 7, 0))
	for x in range(2, 26, 2):
		pos.append(Vector3i(x, 6, 0))
	pos.append(Vector3i(26, 7, 0))
	pos.append(Vector3i(28, 7, 0))
	for x in range(2, 26, 2):
		pos.append(Vector3i(x, 8, 0))
	for x in range(4, 24, 2):
		pos.append(Vector3i(x, 10, 0))
	for x in range(6, 22, 2):
		pos.append(Vector3i(x, 12, 0))
	for x in range(4, 24, 2):
		pos.append(Vector3i(x, 14, 0))
	# Layer 1 (36 tiles): 6x6 grid in center
	for y in range(4, 16, 2):
		for x in range(8, 20, 2):
			pos.append(Vector3i(x, y, 1))
	# Layer 2 (16 tiles): 4x4 grid in center
	for y in range(6, 14, 2):
		for x in range(10, 18, 2):
			pos.append(Vector3i(x, y, 2))
	# Layer 3 (4 tiles): 2x2 grid in center
	for y in [8, 10]:
		for x in [12, 14]:
			pos.append(Vector3i(x, y, 3))
	# Layer 4 (Top cap)
	pos.append(Vector3i(13, 9, 4))
	pos.append(Vector3i(-4, 7, 0))
	pos.append(Vector3i(30, 7, 0))
	if pos.size() % 2 != 0:
		pos.pop_back()
	return BoardLayout.new("Classic Turtle", pos, "Novice")

# ========================================================
# 200-LEVEL SYSTEM & EXTRA-HARD GRANDMASTER/SOVEREIGN BUILDERS
# ========================================================

const MAX_CAMPAIGN_LEVEL: int = 200

const LEVEL_NAMES = [
	"", # 0
	# --- TIER 1: NOVICE ZEN (Levels 1 - 20) ---
	"Mini Turtle", "Jade Pyramid", "Champagne Diamond", "Golden Cross", "Garden Gateway",
	"Twin Peaks", "Jade Fortress", "Emerald Butterfly", "Misty Pagoda", "Classic Turtle",
	"Zen Courtyard", "Bamboo Grove", "Lotus Pond", "Stone Lantern", "River Bridge",
	"Crane Pavilion", "Pine Terrace", "Wind Chime", "Autumn Gate", "Spring Meadow",
	# --- TIER 2: ADEPT TEMPLE (Levels 21 - 40) ---
	"Bronze Bell", "Stepped Ziggurat", "Silver Fortress", "Phoenix Wing", "Dragon Gate",
	"Mountain Pass", "Triple Pagoda", "Golden Mandala", "Tiger Keep", "Cloud Spire",
	"Moon Gate", "Solar Altar", "Shadow Labyrinth", "Cedar Forest", "Jade Dragon",
	"Crystal Palace", "Mystic Hourglass", "Serene Sanctuary", "Thunder Bastion", "Emperor's Terrace",
	# --- TIER 3: MASTER SANCTUARY (Levels 41 - 60) ---
	"Great Wall Fortress", "Twin Monoliths", "Celestial Astrolabe", "Spiral of Wisdom", "Dragon's Spine",
	"Imperial Citadel", "Temple of Heavens", "Maze of Silence", "Iron Bastion", "Golden Phoenix",
	"Five Sacred Peaks", "Obsidian Castle", "Crescent Citadel", "Grand Pagoda", "Star of the Orient",
	"Dragon's Eye", "Labyrinth of the Mind", "Sunken Temple", "Lotus Throne", "Celestial Wheel",
	# --- TIER 4: HIGH-IQ GRANDMASTER (Levels 61 - 80) ---
	"The Mind Labyrinth", "Ziggurat of Babel", "Double Dragon Claws", "The Forbidden City", "Yin-Yang Master",
	"Monolith of Eternity", "Imperial Dragon Altar", "Crown of the Sage", "The Grand Fortress", "Dragon's Cavern",
	"The Infinite Knot", "High-IQ Mind Trap", "Tower of Babel 144", "Master of the Winds 144", "Emperor's Grand Court 144",
	"Dragon & Tiger Clash 144", "Celestial Palace 144", "The Ultimate Labyrinth 144", "Nirvana Ascension 144", "Supreme Grandmaster 144",
	# --- TIER 5: EXTRA HARD — MYTHIC TRIALS (Levels 81 - 110) ---
	"Crimson Citadel", "Iron Pagoda", "Kitsune Shrine", "Jade Vault", "Twin Obelisks",
	"Shogun's Watchtower", "Shadow Fortress", "Mist of Kyoto", "Onyx Pavilion", "Tiger's Fang",
	"Ember Sanctum", "Bronze Labyrinth", "Gilded Cloister", "Storm Bastion", "Silent Monolith",
	"Phoenix Nest", "Scarlet Bridge", "Sunken Vault", "Crane's Spire", "Obsidian Wall",
	"Warden's Gate", "Amber Pyramid", "Echoing Cloister", "Dragonfly Keep", "Moonlit Citadel",
	"Thunder Pagoda", "Cursed Lantern", "Imperial Lock", "Shattered Crown", "Mythic Gate 144",
	# --- TIER 6: EXTRA HARD — CELESTIAL PEAKS (Levels 111 - 140) ---
	"Starlight Spire", "Heaven's Stair", "Astral Pagoda", "Cloud Monastery", "Eclipse Altar",
	"Comet Citadel", "Skyward Monolith", "Nebula Courtyard", "Solar Crown", "Lunar Bastion",
	"Zephyr Keep", "Halo Sanctuary", "Frosty Summit", "Aurora Bridge", "Twilight Vault",
	"Constellation Keep", "Dawn Obelisk", "Vortex Temple", "Zenith Tower", "Prism Fortress",
	"Solstice Shrine", "Aether Cloister", "Silver Pinnacle", "Stormcloud Spire", "Equinox Gate",
	"Celestial Mirror", "Radiant Spire", "Starfall Bastion", "Sky Sovereign", "Celestial Crown 144",
	# --- TIER 7: EXTRA HARD+ — DRAGON'S CRUCIBLE (Levels 141 - 170) ---
	"Wyrm's Spine", "Cinder Keep", "Molten Pagoda", "Bloodstone Vault", "Scales of Iron",
	"Dragon's Maw", "Ash Citadel", "Flame Spire", "Twin Wyrms", "Volcanic Altar",
	"Searing Labyrinth", "Roaring Bastion", "Ruby Monolith", "Ember Fortress", "Obsidian Claw",
	"Scorched Crown", "Fang Pavilion", "Dragonfire Keep", "Abyssal Gate", "Inferno Terrace",
	"Smoldering Tower", "Magma Sanctuary", "Crimson Ziggurat", "Tail of the Wyrm", "Crucible Peak",
	"Imperial Furnace", "Ashen Shrine", "Cinder Monolith", "Dragon's Heart", "Dragon Crucible 144",
	# --- TIER 8: SUPREME EXTRA HARD — SOVEREIGN SANCTUM (Levels 171 - 200) ---
	"Sovereign Gate 144", "Throne of Jade 144", "Eternal Vault 144", "Grand Astrolabe 144", "Crown of Silence 144",
	"Obsidian Spire 144", "Forbidden Vault 144", "Nine Heavens 144", "Emperor's Maze 144", "Imperial Citadel 144",
	"Sanctum of Light 144", "Dragon Emperor 144", "Timeless Pyramid 144", "Sacred Abyss 144", "Celestial Fortress 144",
	"Golden Monolith 144", "Master's Crucible 144", "Eclipse Palace 144", "Jade Sovereign 144", "Lotus Pinnacle 144",
	"Star of Eternity 144", "Twin Emperors 144", "Iron Nirvana 144", "Phoenix Ascent 144", "Sovereign Crown 144",
	"Apex Labyrinth 144", "Grand Celestial 144", "Mythic Eternity 144", "Ascended Master 144", "The Sovereign's Zen Temple 144"
]

const ENDLESS_TITLES = [
	"Endless Horizon", "Eternal Lotus", "Infinite Pagoda", "Celestial Bamboo",
	"Timeless Sanctuary", "Cloud Garden", "Serene Spire", "Jade Eternity"
]

static func get_tier_for_level(level_id: int) -> String:
	if level_id <= 20: return "Novice"
	if level_id <= 40: return "Adept"
	if level_id <= 60: return "Master"
	if level_id <= 80: return "Grandmaster"
	if level_id <= 110: return "Mythic"
	if level_id <= 140: return "Celestial"
	if level_id <= 170: return "Dragon Lord"
	if level_id <= 200: return "Sovereign"
	return "Endless"

static func is_extra_hard_level(level_id: int) -> bool:
	return level_id >= 81 and level_id <= MAX_CAMPAIGN_LEVEL

static func get_difficulty_profile(level_id: int) -> String:
	if level_id <= 40: return "normal"
	if level_id <= 80: return "hard"
	if level_id <= 140: return "extra_hard"
	return "supreme"

static func get_max_layer_count(layout: BoardLayout) -> int:
	if layout == null or layout.positions.is_empty():
		return 1
	var max_z := 0
	for p in layout.positions:
		if p.z > max_z:
			max_z = p.z
	return max_z + 1

static func get_level_name(level_id: int) -> String:
	if level_id >= 1 and level_id < LEVEL_NAMES.size():
		return LEVEL_NAMES[level_id]
	var endless_idx = level_id - (MAX_CAMPAIGN_LEVEL + 1)
	var base_title = ENDLESS_TITLES[posmod(endless_idx, ENDLESS_TITLES.size())]
	return "%s #%d" % [base_title, level_id]

static func create_master_layout(level_id: int) -> BoardLayout:
	var lvl_name = get_level_name(level_id)
	var tier = get_tier_for_level(level_id)
	
	# Endless Zen Journey (Levels 201+): varied procedural architecture
	if level_id > MAX_CAMPAIGN_LEVEL:
		var endless_idx = level_id - (MAX_CAMPAIGN_LEVEL + 1)
		if endless_idx % 4 == 3:
			var sov_layout = _build_sovereign_temple_144(lvl_name, endless_idx % 4)
			sov_layout.tier = "Endless"
			return sov_layout
		var endless_pairs = 54 + (endless_idx % 5) * 4
		var endless_z = 5 + (endless_idx % 3)
		match endless_idx % 4:
			0: return _build_citadel(lvl_name, "Endless", endless_pairs, endless_z)
			1: return _build_labyrinth_vault(lvl_name, "Endless", endless_pairs, endless_z)
			2: return _build_imperial_crown(lvl_name, "Endless", endless_pairs, endless_z)
			_: return _build_twin_dragons(lvl_name, "Endless", endless_pairs, endless_z)
	
	# Tier 8: Supreme Sovereign (Levels 171 - 200): Full 144-tile 6-8 layer temples
	if level_id >= 171:
		return _build_sovereign_temple_144(lvl_name, level_id - 171)
		
	# Tier 7: Dragon's Crucible (Levels 141 - 170): Extra Hard+ 140-144 tiles, 6-7 layers
	if level_id >= 141:
		var pairs = 70 if level_id < 156 else 72
		var max_z = 6 if level_id < 156 else 7
		match (level_id - 141) % 4:
			0: return _build_twin_dragons(lvl_name, tier, pairs, max_z)
			1: return _build_labyrinth_vault(lvl_name, tier, pairs, max_z)
			2: return _build_citadel(lvl_name, tier, pairs, max_z)
			_: return _build_imperial_crown(lvl_name, tier, pairs, max_z)
			
	# Tier 6: Celestial Peaks (Levels 111 - 140): Extra Hard 132-144 tiles, 6-7 layers
	if level_id >= 111:
		var pairs = 66 + int((level_id - 111) / 5)
		pairs = mini(pairs, 72)
		var max_z = 6 if level_id < 126 else 7
		match (level_id - 111) % 4:
			0: return _build_imperial_crown(lvl_name, tier, pairs, max_z)
			1: return _build_citadel(lvl_name, tier, pairs, max_z)
			2: return _build_twin_dragons(lvl_name, tier, pairs, max_z)
			_: return _build_labyrinth_vault(lvl_name, tier, pairs, max_z)
			
	# Tier 5: Mythic Trials (Levels 81 - 110): Extra Hard 120-144 tiles, 5-6 layers
	if level_id >= 81:
		var pairs = 60 + int((level_id - 81) / 3)
		pairs = mini(pairs, 72)
		var max_z = 5 if level_id < 96 else 6
		match (level_id - 81) % 4:
			0: return _build_citadel(lvl_name, tier, pairs, max_z)
			1: return _build_labyrinth_vault(lvl_name, tier, pairs, max_z)
			2: return _build_twin_dragons(lvl_name, tier, pairs, max_z)
			_: return _build_imperial_crown(lvl_name, tier, pairs, max_z)
	
	# Grandmaster 144-tile apex challenges (Levels 73 to 80)
	if level_id >= 73:
		return _build_grandmaster_144(lvl_name, level_id - 73)
		
	var target_pairs = 20
	var max_z = 3
	if level_id <= 20:
		target_pairs = 20 + (level_id - 10) * 1
		max_z = 3
	elif level_id <= 40:
		target_pairs = 34 + (level_id - 20) * 1
		max_z = 4
	elif level_id <= 60:
		target_pairs = 48 + int((level_id - 40) * 0.7)
		max_z = 5
	else:
		target_pairs = 60 + int((level_id - 60) * 0.8)
		max_z = 5 if level_id <= 68 else 6
		
	var style_idx = level_id % 4
	match style_idx:
		0: return _build_pyramid(lvl_name, tier, target_pairs, max_z)
		1: return _build_pagoda(lvl_name, tier, target_pairs, max_z)
		2: return _build_diamond(lvl_name, tier, target_pairs, max_z)
		_: return _build_spires(lvl_name, tier, target_pairs, max_z)

static func _add_pos_pair(pos_array: Array[Vector3i], p1: Vector3i, p2: Vector3i) -> void:
	if p1 != p2 and not pos_array.has(p1) and not pos_array.has(p2):
		pos_array.append(p1)
		pos_array.append(p2)

static func _build_pyramid(p_name: String, p_tier: String, target_pairs: int, max_z: int, cx: int = 12, cy: int = 6) -> BoardLayout:
	var pos: Array[Vector3i] = []
	var base_rx = int(clamp(sqrt(target_pairs / 4.0), 2.0, 5.0))
	for z in range(max_z):
		var rx = max(1, base_rx - z)
		var ry = max(1, rx - 1)
		for dy in range(-ry, ry + 1):
			var cur_w = max(1, rx - abs(dy))
			for dx in range(1, cur_w + 1):
				if pos.size() < target_pairs * 2:
					_add_pos_pair(pos, Vector3i(cx - dx * 2, cy + dy * 2, z), Vector3i(cx + dx * 2, cy + dy * 2, z))
			if dy > 0 and pos.size() < target_pairs * 2:
				_add_pos_pair(pos, Vector3i(cx, cy - dy * 2, z), Vector3i(cx, cy + dy * 2, z))
	var wing = base_rx + 1
	while pos.size() < target_pairs * 2 and wing <= 12:
		_add_pos_pair(pos, Vector3i(cx - wing * 2, cy, 0), Vector3i(cx + wing * 2, cy, 0))
		wing += 1
	return BoardLayout.new(p_name, pos, p_tier)

static func _build_pagoda(p_name: String, p_tier: String, target_pairs: int, max_z: int, cx: int = 12, cy: int = 6) -> BoardLayout:
	var pos: Array[Vector3i] = []
	var base_w = int(clamp(sqrt(target_pairs / 4.5), 2.0, 5.0))
	for z in range(max_z):
		var is_eave = (z % 2 == 0)
		var ew = max(1, base_w - int(z / 2) + (1 if is_eave else 0))
		var eh = max(1, base_w - int(z / 2))
		for dy in range(-eh, eh + 1):
			for dx in range(1, ew + 1):
				if pos.size() < target_pairs * 2:
					_add_pos_pair(pos, Vector3i(cx - dx * 2, cy + dy * 2, z), Vector3i(cx + dx * 2, cy + dy * 2, z))
			if dy > 0 and pos.size() < target_pairs * 2:
				_add_pos_pair(pos, Vector3i(cx, cy - dy * 2, z), Vector3i(cx, cy + dy * 2, z))
	var wing = base_w + 1
	while pos.size() < target_pairs * 2 and wing <= 12:
		_add_pos_pair(pos, Vector3i(cx - wing * 2, cy, 0), Vector3i(cx + wing * 2, cy, 0))
		wing += 1
	return BoardLayout.new(p_name, pos, p_tier)

static func _build_diamond(p_name: String, p_tier: String, target_pairs: int, max_z: int, cx: int = 12, cy: int = 6) -> BoardLayout:
	var pos: Array[Vector3i] = []
	var base_r = int(clamp(sqrt(target_pairs / 3.5), 2.0, 5.0))
	for z in range(max_z):
		var r = max(1, base_r - z)
		for dy in range(-r, r + 1):
			var max_dx = max(1, r - abs(dy))
			for dx in range(1, max_dx + 1):
				if pos.size() < target_pairs * 2:
					_add_pos_pair(pos, Vector3i(cx - dx * 2, cy + dy * 2, z), Vector3i(cx + dx * 2, cy + dy * 2, z))
			if dy > 0 and pos.size() < target_pairs * 2:
				_add_pos_pair(pos, Vector3i(cx, cy - dy * 2, z), Vector3i(cx, cy + dy * 2, z))
	var wing = base_r + 1
	while pos.size() < target_pairs * 2 and wing <= 12:
		_add_pos_pair(pos, Vector3i(cx - wing * 2, cy, 0), Vector3i(cx + wing * 2, cy, 0))
		wing += 1
	return BoardLayout.new(p_name, pos, p_tier)

static func _build_spires(p_name: String, p_tier: String, target_pairs: int, max_z: int, cx: int = 12, cy: int = 6) -> BoardLayout:
	var pos: Array[Vector3i] = []
	var sep = 3
	var sw = max(1, int(clamp(sqrt(target_pairs / 10.0), 1.0, 3.0)))
	for dx in range(1, sep + sw + 2):
		if pos.size() < target_pairs * 2:
			_add_pos_pair(pos, Vector3i(cx + dx * 2, cy, 0), Vector3i(cx - dx * 2, cy, 0))
	for sx in [sep + sw]:
		for z in range(1, max_z):
			var rz = max(1, sw - z + 1)
			for dy in range(-rz, rz + 1):
				for dx in range(1, rz + 1):
					if pos.size() < target_pairs * 2:
						_add_pos_pair(pos, Vector3i(cx + sx * 2 + dx * 2, cy + dy * 2, z), Vector3i(cx - (sx * 2 + dx * 2), cy + dy * 2, z))
	var wing = sep + sw + 2
	while pos.size() < target_pairs * 2 and wing <= 12:
		_add_pos_pair(pos, Vector3i(cx - wing * 2, cy, 0), Vector3i(cx + wing * 2, cy, 0))
		wing += 1
	return BoardLayout.new(p_name, pos, p_tier)

static func _build_grandmaster_144(p_name: String, variant: int, cx: int = 12, cy: int = 7) -> BoardLayout:
	var pos: Array[Vector3i] = []
	# Layer 0 Base (84 tiles)
	for x in range(cx - 10, cx + 12, 2):
		for y in range(cy - 6, cy + 8, 2):
			if abs(x - cx) + abs(y - cy) <= 12:
				if not pos.has(Vector3i(x, y, 0)):
					pos.append(Vector3i(x, y, 0))
	# Layer 0 Outer Wings (4 tiles)
	_add_pos_pair(pos, Vector3i(cx - 14, cy, 0), Vector3i(cx + 14, cy, 0))
	_add_pos_pair(pos, Vector3i(cx - 12, cy, 0), Vector3i(cx + 12, cy, 0))
	
	# Layer 1 (36 tiles: 6x6 grid)
	for x in range(cx - 6, cx + 6, 2):
		for y in range(cy - 6, cy + 6, 2):
			if not pos.has(Vector3i(x, y, 1)):
				pos.append(Vector3i(x, y, 1))
			
	# Layer 2 (16 tiles: 4x4 grid)
	for x in range(cx - 4, cx + 4, 2):
		for y in range(cy - 4, cy + 4, 2):
			if not pos.has(Vector3i(x, y, 2)):
				pos.append(Vector3i(x, y, 2))
			
	# Layer 3 (4 tiles: 2x2 grid)
	for x in [cx - 2, cx]:
		for y in [cy - 2, cy]:
			if not pos.has(Vector3i(x, y, 3)):
				pos.append(Vector3i(x, y, 3))
			
	# Layer 4 Pinnacle Cap (2 tiles)
	_add_pos_pair(pos, Vector3i(cx - 1, cy - 1, 4), Vector3i(cx - 1, cy + 1, 4))
	
	# Layer 5 Monolith Spire for variant >= 1 (2 tiles)
	if variant >= 1:
		_add_pos_pair(pos, Vector3i(cx - 1, cy, 5), Vector3i(cx - 1, cy - 2, 5))
		
	if pos.size() % 2 != 0:
		pos.pop_back()
		
	return BoardLayout.new(p_name, pos, "Grandmaster")

# ========================================================
# EXTRA-HARD ARCHITECTURAL BUILDERS (LEVELS 81 - 200)
# Deep multi-layer lock-key structures (5 to 8 layers, 120 - 144 tiles)
# ========================================================

static func _pad_even_wings(pos: Array[Vector3i], target_tiles: int, cx: int, cy: int) -> void:
	# Cleanly fills symmetric outer ring slots if a builder needs extra pairs to reach target_tiles
	var row_offsets = [0, -2, 2, -4, 4, -6, 6, -8, 8]
	for ry in row_offsets:
		if ry > 0 and pos.size() + 2 <= target_tiles:
			_add_pos_pair(pos, Vector3i(cx, cy - ry, 0), Vector3i(cx, cy + ry, 0))
		for rx in range(2, 18, 2):
			if pos.size() >= target_tiles:
				return
			_add_pos_pair(pos, Vector3i(cx - rx, cy + ry, 0), Vector3i(cx + rx, cy + ry, 0))
	if pos.size() % 2 != 0:
		pos.pop_back()

static func _build_citadel(p_name: String, p_tier: String, target_pairs: int, max_z: int, cx: int = 12, cy: int = 6) -> BoardLayout:
	# Fortress perimeter wall + deep stepped central keep (guaranteed 5-7 vertical layers!)
	var pos: Array[Vector3i] = []
	var target_tiles = target_pairs * 2
	# Reserve the central multi-layer keep (Layers 0..max_z) first so tall stacks ALWAYS materialize
	for z in range(max_z):
		var rx = maxi(1, 4 - int((z + 1) / 2))
		var ry = maxi(1, 2 - int(z / 2))
		for dy in range(-ry, ry + 1):
			for dx in range(1, rx + 1):
				if pos.size() + 2 <= target_tiles - 2:
					_add_pos_pair(pos, Vector3i(cx - dx * 2, cy + dy * 2, z), Vector3i(cx + dx * 2, cy + dy * 2, z))
			if dy > 0 and pos.size() + 2 <= target_tiles - 2:
				_add_pos_pair(pos, Vector3i(cx, cy - dy * 2, z), Vector3i(cx, cy + dy * 2, z))
	# Pinnacle cap at max_z - 1 or max_z
	_add_pos_pair(pos, Vector3i(cx - 1, cy, max_z), Vector3i(cx + 1, cy, max_z))
	# Fill remaining pairs on Layer 0 courtyard & wings
	_pad_even_wings(pos, target_tiles, cx, cy)
	return BoardLayout.new(p_name, pos, p_tier)

static func _build_labyrinth_vault(p_name: String, p_tier: String, target_pairs: int, max_z: int, cx: int = 12, cy: int = 6) -> BoardLayout:
	# Interlocking horizontal corridors with staggered half-unit overlays (5-7 vertical layers!)
	var pos: Array[Vector3i] = []
	var target_tiles = target_pairs * 2
	# Core base (Layer 0)
	for dy in [-4, -2, 0, 2, 4]:
		for dx in range(2, 10, 2):
			if pos.size() + 2 <= target_tiles - 40:
				_add_pos_pair(pos, Vector3i(cx - dx, cy + dy, 0), Vector3i(cx + dx, cy + dy, 0))
	# Staggered half-offset upper layers lock 2 tiles beneath each upper tile
	for z in range(1, max_z):
		var shift = z % 2
		var span_x = maxi(2, 8 - z)
		var span_y = maxi(0, 4 - z)
		for dy in range(-span_y, span_y + 1, 2):
			for dx in range(2, span_x + 1, 2):
				if pos.size() + 2 <= target_tiles - 2:
					_add_pos_pair(pos, Vector3i(cx - dx + shift, cy + dy, z), Vector3i(cx + dx - shift, cy + dy, z))
	_add_pos_pair(pos, Vector3i(cx, cy - 1, max_z), Vector3i(cx, cy + 1, max_z))
	_pad_even_wings(pos, target_tiles, cx, cy)
	return BoardLayout.new(p_name, pos, p_tier)

static func _build_twin_dragons(p_name: String, p_tier: String, target_pairs: int, max_z: int, cx: int = 12, cy: int = 6) -> BoardLayout:
	# Dual towering 5-8 layer dragon pillars linked by a central bridge
	var pos: Array[Vector3i] = []
	var target_tiles = target_pairs * 2
	# Build dual symmetric tall towers first (z = 0..max_z) with clean stepped taper
	for z in range(0, max_z + 1):
		var r = 2 if z == 0 else (1 if z <= 2 else 0)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if pos.size() + 2 <= target_tiles:
					var left_p = Vector3i(cx - 6 + dx * 2, cy + dy * 2, z)
					var right_p = Vector3i(cx + 6 - dx * 2, cy + dy * 2, z)
					_add_pos_pair(pos, left_p, right_p)
	# Fill central bridge & dragon wings on Layer 0
	_pad_even_wings(pos, target_tiles, cx, cy)
	return BoardLayout.new(p_name, pos, p_tier)

static func _build_imperial_crown(p_name: String, p_tier: String, target_pairs: int, max_z: int, cx: int = 12, cy: int = 6) -> BoardLayout:
	# Three-spired crown structure (center sovereign tower + twin flanking bastions)
	var pos: Array[Vector3i] = []
	var target_tiles = target_pairs * 2
	# High triple peaks first (z = 1..max_z)
	for z in range(1, max_z + 1):
		if pos.size() + 2 <= target_tiles:
			_add_pos_pair(pos, Vector3i(cx - 6, cy, z), Vector3i(cx + 6, cy, z))
		if pos.size() + 2 <= target_tiles:
			_add_pos_pair(pos, Vector3i(cx, cy - 2, z), Vector3i(cx, cy + 2, z))
		if z <= 3:
			for dy in [-2, 0, 2]:
				for dx in [2, 4]:
					if pos.size() + 2 <= target_tiles - 32:
						_add_pos_pair(pos, Vector3i(cx - dx, cy + dy, z), Vector3i(cx + dx, cy + dy, z))
	# Broad Layer 0 foundation & wings
	_pad_even_wings(pos, target_tiles, cx, cy)
	return BoardLayout.new(p_name, pos, p_tier)

static func _build_sovereign_temple_144(p_name: String, variant: int, cx: int = 12, cy: int = 6) -> BoardLayout:
	# Supreme 144-tile (72 pairs), 6 to 8 layer master temples for Levels 171 - 200
	var pos: Array[Vector3i] = []
	var style = variant % 4
	var max_z = 6 if variant < 15 else 7
	if style == 0:
		# Sovereign Grand Ziggurat (144 tiles, 7-8 layers)
		for z in range(1, max_z):
			var rx = maxi(1, 5 - z)
			var ry = maxi(1, 3 - int(z / 2))
			for dy in range(-ry, ry + 1):
				for dx in range(1, rx + 1):
					if pos.size() + 2 <= 90:
						_add_pos_pair(pos, Vector3i(cx - dx * 2, cy + dy * 2, z), Vector3i(cx + dx * 2, cy + dy * 2, z))
		_add_pos_pair(pos, Vector3i(cx - 1, cy, max_z), Vector3i(cx + 1, cy, max_z))
		_pad_even_wings(pos, 144, cx, cy)
	elif style == 1:
		return _build_twin_dragons(p_name, "Sovereign", 72, max_z, cx, cy)
	elif style == 2:
		return _build_labyrinth_vault(p_name, "Sovereign", 72, max_z, cx, cy)
	else:
		return _build_imperial_crown(p_name, "Sovereign", 72, max_z, cx, cy)
	return BoardLayout.new(p_name, pos, "Sovereign")
