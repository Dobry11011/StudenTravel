extends Node

signal money_changed(amount: int)
signal raccoon_skin_changed
signal equipment_changed

const RACCOON_SKINS := {
	"default": "Обычный", "gold": "Золотистый", "firefighter": "Пожарный",
	"skeleton": "Скелет", "red_panda": "Красная панда",
	"tracksuit": "Гопник", "shark": "Акула", "disco": "Дискотечный енот",
	"reporter": "Енот-корреспондент", "cyclist": "Енот-велосипедист",
}
# Opaque height of the first pose in each walk row and the battle READY pose.
# The sheets share cell sizes, but the artwork has different padding.
const RACCOON_HEIGHTS := {
	"default": [125, 108, 104, 112, 111],
	"firefighter": [119, 120, 120, 129, 165],
	"skeleton": [128, 118, 118, 129, 165],
	"red_panda": [125, 111, 111, 125, 156],
	"tracksuit": [128, 109, 109, 129, 163],
	"shark": [122, 116, 116, 130, 165],
}

func raccoon_size_factor(row: int) -> float:
	var heights: Array = RACCOON_HEIGHTS.get("tracksuit" if raccoon_skin in ["disco", "reporter", "cyclist"] else raccoon_skin, RACCOON_HEIGHTS.default)
	return float(RACCOON_HEIGHTS.default[row]) / heights[row]

var _raccoon_textures: Dictionary[String, Texture2D] = {}
func skin_available(id: String) -> bool:
	if selected_slot == CREATOR_SLOT:
		return RACCOON_SKINS.has(id)
	match id:
		"disco": return disco_unlocked
		"reporter": return errands.paper == "reporter"
		"cyclist": return errands.bike in errands.GARAGE and errands.with_pet
	return RACCOON_SKINS.has(id)

var raccoon_skin := "default":
	set(value):
		raccoon_skin = value if skin_available(value) else "default"
		_raccoon_textures.clear()
		raccoon_skin_changed.emit()

func raccoon_texture(sheet: String) -> Texture2D:
	if not _raccoon_textures.has(sheet):
		var skin := "tracksuit" if raccoon_skin in ["disco", "reporter", "cyclist"] else raccoon_skin
		var folder := "" if skin in ["default", "gold"] else skin + "/"
		_raccoon_textures[sheet] = load("res://textures/raccoon/" + folder + sheet + ".png")
		if raccoon_skin == "disco" and sheet != "petting":
			_raccoon_textures[sheet] = QuestArt.disco(_raccoon_textures[sheet])
		if raccoon_skin in ["reporter", "cyclist"] and sheet != "petting":
			_raccoon_textures[sheet] = ErrandArt.costume(raccoon_skin, sheet)
	return _raccoon_textures[sheet]

func raccoon_tint() -> Color:
	return Color("#ffd48e") if raccoon_skin == "gold" else Color.WHITE

func raccoon_portrait_texture() -> AtlasTexture:
	if _raccoon_textures.has("portrait"):
		return _raccoon_textures["portrait"] as AtlasTexture
	var portrait := AtlasTexture.new()
	portrait.atlas = raccoon_texture("walk")
	var cell := portrait.atlas.get_size() / 4
	portrait.region = Rect2(Vector2(0, cell.y * 3), cell)
	var padding := (cell / raccoon_size_factor(3) - cell).round()
	portrait.margin = Rect2((padding / 2).round(), padding)
	portrait.filter_clip = true
	_raccoon_textures["portrait"] = portrait
	return portrait

# Build once per skin. The costume sheets have a static, front-facing pet
# beside the student's hand. Use left-facing poses that lean into each stroke.
func petting_texture() -> Texture2D:
	if raccoon_skin == "default":
		return raccoon_texture("petting")
	if _raccoon_textures.has("strokes"):
		return _raccoon_textures.strokes
	var pair := raccoon_texture("petting").get_image().duplicate() as Image
	pair.convert(Image.FORMAT_RGBA8)
	var walk := raccoon_texture("walk").get_image()
	walk.convert(Image.FORMAT_RGBA8)
	for pose in 4:
		var origin := Vector2i(pose % 2, pose / 2) * 128
		if raccoon_skin == "gold":
			for y in range(69, 110):
				for x in range(65, 112):
					var pixel := origin + Vector2i(x, y)
					pair.set_pixelv(pixel, pair.get_pixelv(pixel) * raccoon_tint())
			continue
		var hand := pair.get_region(Rect2i(origin + Vector2i(58, 64), Vector2i(22, 19)))
		pair.fill_rect(Rect2i(origin + Vector2i(70, 69), Vector2i(48, 44)), Color.TRANSPARENT)
		var pet := walk.get_region(Rect2i(pose * 144, 272, 144, 136))
		pet = pet.get_region(pet.get_used_rect())
		var height: int = [39, 36, 42, 39][pose]
		var width := roundi(float(height) * pet.get_width() / pet.get_height())
		pet.resize(width, height, Image.INTERPOLATE_LANCZOS)
		var left: int = [68, 64, 65, 69][pose]
		pair.blend_rect(pet, Rect2i(Vector2i.ZERO, pet.get_size()), origin + Vector2i(left, 110 - height))
		# Keep the hand in front of the ears, including the raised fingertips.
		if pose in [1, 2]:
			var fingers := Vector2i(17, 16) if pose == 1 else Vector2i(21, 9)
			pair.blend_rect(hand, Rect2i(Vector2i.ZERO, fingers), origin + Vector2i(58, 64))
	_raccoon_textures.strokes = ImageTexture.create_from_image(pair)
	return _raccoon_textures.strokes

const SAVE_PATH := "user://savegame.json"
const CREATOR_SLOT := 4
const MAP_SCENE := "res://Global_Map.tscn"
const INTRO_SCENES := ["res://Level 0.tscn", "res://corridor 1.tscn", "res://corridor 2.tscn", "res://level_1.tscn", "res://Level 2 (street).tscn"]
var resume_scene := MAP_SCENE
var selected_slot := 1
var difficulty := 1
const DIFFICULTIES := [
	{"name": "Под пивом", "hp": 0.70, "attack": 0.65, "item_limit": 2, "traffic_interval": 2.0, "items": {"medkit": 2, "strength": 1, "bomb": 0, "brick": 1, "adrenaline": 0}},
	{"name": "На подумать", "hp": 1.0, "attack": 1.0, "item_limit": 2, "traffic_interval": 1.55, "items": {"medkit": 1, "strength": 0, "bomb": 0, "brick": 1, "adrenaline": 0}},
	{"name": "Отчисление", "hp": 1.12, "attack": 1.20, "item_limit": 1, "traffic_interval": 1.25, "items": {"medkit": 1, "strength": 0, "bomb": 0, "brick": 0, "adrenaline": 0}},
]
const TRAINING_LEVEL := "training"
const COURTYARD_LEVEL := "Courtyard"
const HOSTEL_ENTRANCE_LEVEL := "Вход в общагу"
const ENDING_SCENE := "res://ending/home.tscn"
const FIRST_BATTLE_LEVEL := "Level 3"
const DUEL_LEVEL := "Level 7"
const NIGHT_STREET_LEVEL := "NightStreet"
const NIGHT_STREET_SCENE := "res://night_street.tscn"
const GARAGES_LEVEL := "Level 8"
const VICTORY_COINS := {COURTYARD_LEVEL: 40, "Level 3": 40, "Level 5": 50, "Level 7": 60, "Level 8": 70}

const BATTLE_ITEMS := {
	"medkit": {
		"name": "Снюс",
		"price": 35,
		"description": "Восстанавливает выбранному союзнику до 50 HP. При полном здоровье применить нельзя.",
		"icon": preload("res://textures/items/Снюс.png"),
		"initial": 2,
	},
	"strength": {
		"name": "Медавуха",
		"price": 45,
		"description": "Даёт выбранному союзнику +12 к атаке на два хода. Повторное применение обновляет срок действия бонуса.",
		"icon": preload("res://textures/items/Медавуха.png"),
		"initial": 2,
	},
	"bomb": {
		"name": "Карсар",
		"price": 55,
		"description": "Наносит 30 урона выбранному врагу и по 15 урона врагам на соседних клетках, включая диагональные.",
		"icon": preload("res://textures/items/Карсар.png"),
		"initial": 1,
	},
	"brick": {
		"name": "Кирпич",
		"price": 50,
		"description": "Оглушает одного выбранного врага. Этот враг пропускает свой ближайший ход.",
		"icon": preload("res://textures/items/Кирпич.png"),
		"initial": 2,
	},
	"adrenaline": {
		"name": "Энергетик Адреналин",
		"price": 65,
		"description": "Даёт союзнику одно дополнительное действие в этом раунде. Шаг не восстанавливается. Один раз на союзника за раунд.",
		"icon": preload("res://textures/items/Энергетик Адреналин.png"),
		"initial": 2,
	},
}

var item_counts: Dictionary[String, int] = {}
var equipped: Dictionary[String, String] = {}
var pending_equipment_names: Array[String] = []
const ErrandArt := preload("res://quests/errand_art.gd")
const QuestArt := preload("res://quests/reward_art.gd")
const DANCE_REWARD := "isaev"
const DANCE_GOAL := 3
const LAB_REWARD := "armor_4"
# Для находок level указывает локацию урны, для остальных вещей — уровень, который нужно пройти.
const EQUIPMENT := {
	"armor": {
		"armor_6": {"name": "Серое худи", "sprite": 5, "hp": 20, "defense": 1, "level": "Level 2 ( no fight )", "bin": "street_west"},
		"armor_2": {"name": "Спортивная толстовка", "sprite": 1, "hp": 12, "defense": 2, "set": 2, "level": TRAINING_LEVEL},
		"armor_3": {"name": "Деловой костюм", "sprite": 2, "hp": 13, "defense": 3, "set": 3, "level": FIRST_BATTLE_LEVEL},
		"jacket": {"name": "Полевая куртка", "sprite": 4, "hp": 15, "defense": 3, "level": "Level 4 ( no fight )", "bin": "garden_gazebo"},
		"armor_7": {"name": "Джинсовка с мехом", "sprite": 6, "hp": 9, "defense": 4, "level": "Level 4 ( no fight )", "bin": "garden_southwest"},
		"armor_4": {"name": "Худи ОмГТУ", "sprite": 3, "hp": 16, "defense": 2, "set": 4, "level": "Level 6 ( no fight )"},
		"armor_1": {"name": "Костюм пожарного", "sprite": 0, "hp": 8, "defense": 3, "set": 1, "level": DUEL_LEVEL},
		"armor_8": {"name": "Чёрный пуховик", "sprite": 7, "hp": 22, "defense": 0, "level": NIGHT_STREET_LEVEL, "bin": "night_street_west_garages"},
		"vest": {"name": "Жилетка журналиста", "sprite": 10, "hp": 18, "defense": 3},
		"coat": {"name": "Куртка механика", "sprite": 11, "hp": 25, "defense": 4},
		DANCE_REWARD: {"name": "Олимпийка Исаева", "sprite": 9, "hp": 15, "defense": 3, "crit_percent": 5},
		"armor_9": {"name": "Песочная парка", "sprite": 8, "hp": 12, "defense": 4, "level": NIGHT_STREET_LEVEL, "bin": "night_street_east_noticeboard"},
	},
	"weapon": {
		"weapon_2": {"name": "Пакет семечек", "sprite": 1, "attack": 3, "crit_percent": 18, "crit_multiplier": 1.5, "set": 2, "level": "Level 2 ( no fight )"},
		"weapon_10": {"name": "РГР по ЦГ", "sprite": 9, "attack": 3, "crit_percent": 25, "crit_multiplier": 1.4, "level": TRAINING_LEVEL},
		"weapon_3": {"name": "Ведомость с печатью", "sprite": 2, "attack": 2, "crit_percent": 15, "crit_multiplier": 1.5, "set": 3, "level": FIRST_BATTLE_LEVEL},
		"weapon_4": {"name": "Зачётка ОмГТУ", "sprite": 3, "attack": 3, "crit_percent": 15, "crit_multiplier": 1.5, "set": 4, "level": "Level 4 ( no fight )"},
		"bat": {"name": "Студенческий билет", "sprite": 4, "attack": 4, "crit_percent": 20, "crit_multiplier": 1.5, "level": "Level 5"},
		"weapon_7": {"name": "Нож", "sprite": 6, "attack": 2, "crit_percent": 24, "crit_multiplier": 1.6, "level": "Level 6 ( no fight )"},
		"weapon_1": {"name": "Огнетушитель", "sprite": 0, "attack": 4, "crit_percent": 12, "crit_multiplier": 1.5, "set": 1, "level": DUEL_LEVEL},
		"weapon_6": {"name": "Учебник C++", "sprite": 5, "attack": 6, "crit_percent": 5, "crit_multiplier": 1.6, "level": COURTYARD_LEVEL},
		"weapon_8": {"name": "Кошелёк", "sprite": 7, "attack": 5, "crit_percent": 10, "crit_multiplier": 1.6, "level": NIGHT_STREET_LEVEL},
		"weapon_9": {"name": "Ноутбук", "sprite": 8, "attack": 1, "crit_percent": 15, "crit_multiplier": 2, "level": GARAGES_LEVEL},
	},
}
const SET_BONUSES := {
	1: {"hp": 5},
	2: {"defense": 1},
	3: {"attack": 2},
	4: {"crit_percent": 5},
}
# Map locations with multiple exits remember which end the player left from.
var map_exits: Dictionary[String, String] = {}
var arrival_marker := ""
var searched_dumpsters: Array[String] = []
const Errands := preload("res://quests/errands.gd")
var errands := Errands.new()
var lab_stage := ""
var dance_wins := 0
var disco_unlocked := false
var _paused_by_aurora := false
var money := 0:
	set(value):
		if money != value:
			money = value
			money_changed.emit(money)

const LEVEL_ORDER: Array[String] = [
	"Level 2 ( no fight )",
	"Level 3",
	"Level 4 ( no fight )",
	"Level 5",
	"Level 6 ( no fight )",
	DUEL_LEVEL,
	NIGHT_STREET_LEVEL,
	GARAGES_LEVEL,
	"Level 9 ( no fight )",
]

# Имя текущего узла на карте, где находится игрок.
var current_level_name: String = LEVEL_ORDER[0]

# Список пройденных уровней (по именам узлов на карте)
var completed_levels: Array[String] = []
# Список открытых уровней
var unlocked_levels: Array[String] = [LEVEL_ORDER[0]]

var has_saved_progress: bool = false
var raccoon_joined := false

func _ready() -> void:
	load_slot(1)
	get_tree().scene_changed.connect(_on_scene_changed)

func _on_scene_changed() -> void:
	var scene := get_tree().current_scene.scene_file_path
	if scene == NIGHT_STREET_SCENE and COURTYARD_LEVEL not in unlocked_levels:
		unlocked_levels.append(COURTYARD_LEVEL)
		save_game()
	elif has_saved_progress and resume_scene != MAP_SCENE and scene != resume_scene and (scene in INTRO_SCENES or scene == MAP_SCENE):
		resume_scene = scene
		save_game()

func slot_path(slot: int) -> String:
	return "user://savegame_slot_%d.json" % slot

func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot)) or (slot == 1 and FileAccess.file_exists(SAVE_PATH))

func delete_slot(slot: int) -> bool:
	if slot < 1 or slot > CREATOR_SLOT or not slot_exists(slot):
		return false
	var paths := [slot_path(slot)]
	if slot == 1:
		paths.append(SAVE_PATH)
	var removed := false
	for path in paths:
		if FileAccess.file_exists(path):
			var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			if error != OK:
				push_error("Не удалось удалить сохранение: %s" % path)
				return false
			removed = true
	if removed and slot == selected_slot:
		has_saved_progress = false
	return removed

func start_new_game(slot: int, difficulty_id: int) -> void:
	resume_scene = MAP_SCENE if slot == CREATOR_SLOT else INTRO_SCENES[0]
	raccoon_skin = "default"
	equipped.clear()
	pending_equipment_names.clear()
	equipment_changed.emit()
	raccoon_joined = false
	selected_slot = slot
	difficulty = clampi(difficulty_id, 0, DIFFICULTIES.size() - 1)
	current_level_name = LEVEL_ORDER[0]
	completed_levels.clear()
	unlocked_levels = [LEVEL_ORDER[0]]
	if slot == CREATOR_SLOT:
		unlocked_levels.assign(LEVEL_ORDER)
	money = 1_000_000 if slot == CREATOR_SLOT else 0
	searched_dumpsters.clear()
	map_exits.clear()
	arrival_marker = ""
	_reset_quests()
	item_counts.assign(DIFFICULTIES[difficulty].items)
	has_saved_progress = true
	save_game()

func load_slot(slot: int) -> void:
	resume_scene = MAP_SCENE
	raccoon_skin = "default"
	equipped.clear()
	pending_equipment_names.clear()
	raccoon_joined = false
	selected_slot = clampi(slot, 1, CREATOR_SLOT)
	current_level_name = LEVEL_ORDER[0]
	completed_levels.clear()
	unlocked_levels = [LEVEL_ORDER[0]]
	money = 0
	searched_dumpsters.clear()
	map_exits.clear()
	arrival_marker = ""
	_reset_quests()
	difficulty = 1
	item_counts.assign(DIFFICULTIES[difficulty].items)
	has_saved_progress = false
	var path := slot_path(selected_slot)
	if selected_slot == 1 and not FileAccess.file_exists(path) and FileAccess.file_exists(SAVE_PATH):
		path = SAVE_PATH
	load_game(path)
	equipment_changed.emit()

func collect_errand(key: String) -> bool:
	if not errands.collect(key, has_raccoon_companion()):
		return false
	save_game()
	return true

func claim_errand(press: bool, reward: String) -> bool:
	if not errands.ready_for_reward(press):
		return false
	if press and reward in Errands.PRESS:
		errands.paper = reward
		if reward == "vest": money += 50
		if reward == "cash": money += 120
	elif not press and reward in Errands.GARAGE:
		errands.bike = reward
		if reward == "cash": money += 150
	else:
		return false
	save_game()
	return true

func _reset_quests() -> void:
	errands = Errands.new()
	lab_stage = ""
	dance_wins = 0
	disco_unlocked = false

func set_lab_stage(stage: String, guided := false) -> bool:
	var allowed := {"": ["asked"], "asked": ["found"], "found": ["kept", "returned"]}
	if stage not in allowed.get(lab_stage, []):
		return false
	lab_stage = stage
	if stage == "returned":
		money += 30
	elif stage == "found" and guided and has_raccoon_companion():
		money += 15
	save_game()
	return true

func record_dance(matched: bool) -> String:
	var reward := ""
	if matched and dance_wins < DANCE_GOAL:
		dance_wins += 1
		if dance_wins == 1:
			money += 35
			reward = "coins"
		elif dance_wins == DANCE_GOAL:
			reward = DANCE_REWARD
	elif not matched and has_raccoon_companion() and not disco_unlocked:
		disco_unlocked = true
		reward = "disco"
	else:
		return ""
	save_game()
	return reward

func _load_quests(data: Dictionary) -> void:
	if data.get("errands") is Dictionary:
		errands = Errands.new()
		errands.restore(data.errands)
	var stage = data.get("lab", "")
	if stage in ["asked", "found", "returned", "kept"]:
		lab_stage = stage
	var wins: Variant = data.get("wins", 0)
	if wins is int or wins is float:
		dance_wins = clampi(int(wins), 0, DANCE_GOAL)
	disco_unlocked = data.get("disco") == true

func is_equipment_unlocked(slot: String, id: String) -> bool:
	if not EQUIPMENT.has(slot) or not EQUIPMENT[slot].has(id):
		return false
	if selected_slot == CREATOR_SLOT:
		return true
	var item: Dictionary = EQUIPMENT[slot][id]
	if id == "vest": return errands.paper == id
	if id == "coat": return errands.bike == id
	if id == DANCE_REWARD:
		return dance_wins >= DANCE_GOAL
	if item.has("bin"):
		return item.bin in searched_dumpsters
	if id == LAB_REWARD and lab_stage == "returned":
		return true
	return item.level in completed_levels

func equip(slot: String, id: String) -> void:
	if not EQUIPMENT.has(slot):
		return
	if id.is_empty():
		equipped.erase(slot)
	elif is_equipment_unlocked(slot, id):
		equipped[slot] = id
	else:
		return
	equipment_changed.emit()

func equipped_item(slot: String) -> Dictionary:
	return EQUIPMENT[slot].get(equipped.get(slot, ""), {})

func active_equipment_set() -> int:
	var armor_set: int = equipped_item("armor").get("set", 0)
	return armor_set if equipped_item("weapon").get("set", 0) == armor_set else 0

func equipment_stat(slot: String, stat: String) -> int:
	var bonus: Dictionary = SET_BONUSES.get(active_equipment_set(), {})
	return int(equipped_item(slot).get(stat, 0)) + int(bonus.get(stat, 0))

func hero_max_hp(base_hp: int = 85) -> int:
	var hp := 999 if selected_slot == CREATOR_SLOT else base_hp
	return hp + equipment_stat("armor", "hp")

func hero_attack(base_attack: int = 32) -> int:
	var attack := 999 if selected_slot == CREATOR_SLOT else base_attack
	return attack + equipment_stat("weapon", "attack")

func hero_defense() -> int:
	return equipment_stat("armor", "defense")

func hero_crit_percent() -> int:
	return equipment_stat("weapon", "crit_percent") + int(equipped_item("armor").get("crit_percent", 0)) + (10 if lab_stage == "kept" else 0)

func hero_crit_multiplier() -> float:
	return float(equipped_item("weapon").get("crit_multiplier", 1.5 if hero_crit_percent() > 0 else 1.0))

func buy_battle_item(item_id: String) -> bool:
	if not BATTLE_ITEMS.has(item_id) or not item_counts.has(item_id):
		return false
	var price: int = BATTLE_ITEMS[item_id].price
	if money < price:
		return false

	item_counts[item_id] += 1
	money -= price
	save_game()
	return true

func search_dumpster(dumpster_id: String, coin_range: Vector2i) -> Dictionary:
	if dumpster_id.is_empty() or dumpster_id in searched_dumpsters:
		return {}
	var loot := {"coins": randi_range(coin_range.x, coin_range.y)}
	if equipped.get("armor") == "vest":
		loot.coins += roundi(loot.coins * 0.1)
	for id in EQUIPMENT.armor:
		var armor: Dictionary = EQUIPMENT.armor[id]
		if armor.get("bin") == dumpster_id and not is_equipment_unlocked("armor", id):
			loot.armor = armor.name
			break
	searched_dumpsters.append(dumpster_id)
	money += loot.coins
	save_game()
	return loot

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()
		if what == NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()
	# Aurora's Wayland backend sends focus events on application switches.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("aurora_phone"):
		save_game()
		if not get_tree().paused:
			_paused_by_aurora = true
			get_tree().paused = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and _paused_by_aurora:
		_paused_by_aurora = false
		get_tree().paused = false

func has_raccoon_companion() -> bool:
	return raccoon_joined

func is_level_unlocked(level_name_on_map: String) -> bool:
	if selected_slot != CREATOR_SLOT and level_name_on_map == FIRST_BATTLE_LEVEL and TRAINING_LEVEL not in completed_levels:
		return false
	return level_name_on_map in unlocked_levels

func select_level(level_name_on_map: String) -> bool:
	if not is_level_unlocked(level_name_on_map):
		return false

	current_level_name = level_name_on_map
	save_game()
	return true

func complete_current_level() -> int:
	var current_index := LEVEL_ORDER.find(current_level_name)
	var next_level_name := ""
	if current_index >= 0 and current_index + 1 < LEVEL_ORDER.size():
		next_level_name = LEVEL_ORDER[current_index + 1]

	return complete_level(current_level_name, next_level_name)

# Вызывай эту функцию в конце любого уровня при победе
func complete_level(level_name_on_map: String, next_level_name_on_map: String = "") -> int:
	if level_name_on_map == TRAINING_LEVEL:
		raccoon_joined = true
	var coins := 0
	if not level_name_on_map in completed_levels:
		for slot in EQUIPMENT:
			for id in EQUIPMENT[slot]:
				var item: Dictionary = EQUIPMENT[slot][id]
				if item.get("level") == level_name_on_map and not item.has("bin") and not is_equipment_unlocked(slot, id):
					pending_equipment_names.append(item.name)
		completed_levels.append(level_name_on_map)
		coins = VICTORY_COINS.get(level_name_on_map, 0)
		money += coins
	
	if next_level_name_on_map != "":
		if not next_level_name_on_map in unlocked_levels:
			unlocked_levels.append(next_level_name_on_map)

	save_game()
	return coins

func save_game() -> void:
	if not has_saved_progress:
		return
	var path := slot_path(selected_slot)
	var pending := path + ".tmp"
	var save_file := FileAccess.open(pending, FileAccess.WRITE)
	if save_file == null:
		push_error("Не удалось открыть файл сохранения: %s" % slot_path(selected_slot))
		return

	var save_data := {
		"resume_scene": resume_scene,
		"current_level_name": current_level_name,
		"completed_levels": completed_levels,
		"raccoon_joined": raccoon_joined,
		"unlocked_levels": unlocked_levels,
		"item_counts": item_counts,
		"equipped": equipped,
		"raccoon_skin": raccoon_skin,
		"money": money,
		"searched_dumpsters": searched_dumpsters,
		"map_exits": map_exits,
		"quests": {"errands": errands.snapshot(), "lab": lab_stage, "wins": dance_wins, "disco": disco_unlocked},
		"difficulty": difficulty,
	}
	var written := save_file.store_string(JSON.stringify(save_data))
	save_file.flush()
	written = written and save_file.get_error() == OK
	save_file.close()
	if not written or DirAccess.rename_absolute(pending, path) != OK:
		push_error("Не удалось записать сохранение: %s" % path)
		DirAccess.remove_absolute(pending)

func load_game(path: String) -> void:
	if not FileAccess.file_exists(path):
		return

	var save_file := FileAccess.open(path, FileAccess.READ)
	if save_file == null:
		push_error("Не удалось открыть файл сохранения: %s" % path)
		return

	var save_data = JSON.parse_string(save_file.get_as_text())
	save_file.close()
	if not save_data is Dictionary:
		push_error("Файл сохранения повреждён: ожидался JSON-объект")
		return
	var saved_difficulty: Variant = save_data.get("difficulty", 1)
	if save_data.get("resume_scene") in INTRO_SCENES:
		resume_scene = save_data.resume_scene
	if saved_difficulty is int or saved_difficulty is float or (saved_difficulty is String and saved_difficulty.is_valid_int()):
		difficulty = clampi(int(saved_difficulty), 0, DIFFICULTIES.size() - 1)
	var quests = save_data.get("quests", {})
	if quests is Dictionary:
		_load_quests(quests)
	item_counts.assign(DIFFICULTIES[difficulty].items)

	var saved_money: Variant = save_data.get("money", 0)
	equipped.clear()
	raccoon_skin = str(save_data.get("raccoon_skin", "default"))
	if saved_money is int or saved_money is float:
		money = maxi(int(saved_money), 0)
	# Legacy saves contain the final decision and only the last dance.
	if quests is Dictionary and not quests.has("wins"):
		if lab_stage == "returned":
			money += 30
		if quests.get("matched") == true:
			dance_wins = 1
			money += 35
		elif quests.get("dance") is Array and quests.dance.size() == 3 and save_data.get("raccoon_joined") == true:
			disco_unlocked = true
	var exits = save_data.get("map_exits", {})
	if exits is Dictionary:
		for location in exits:
			if location is String and exits[location] is String and exits[location].is_valid_identifier():
				map_exits[location] = exits[location]
	var saved_dumpsters: Variant = save_data.get("searched_dumpsters", [])
	if saved_dumpsters is Array:
		searched_dumpsters.clear()
		for dumpster_id in saved_dumpsters:
			if dumpster_id is String and not dumpster_id in searched_dumpsters:
				searched_dumpsters.append(dumpster_id)

	var saved_items: Variant = save_data.get("item_counts", {})
	if saved_items is Dictionary:
		for item_id in BATTLE_ITEMS:
			var count: Variant = saved_items.get(item_id)
			if count is int or count is float:
				item_counts[item_id] = maxi(int(count), 0)

	var saved_current_level: Variant = save_data.get("current_level_name", LEVEL_ORDER[0])
	if saved_current_level is String and (saved_current_level in LEVEL_ORDER or saved_current_level == COURTYARD_LEVEL):
		current_level_name = saved_current_level

	var saved_completed_levels: Variant = save_data.get("completed_levels", [])
	if saved_completed_levels is Array:
		completed_levels.clear()
		for level_name in saved_completed_levels:
			if level_name is String and (level_name in LEVEL_ORDER or level_name in [TRAINING_LEVEL, COURTYARD_LEVEL, HOSTEL_ENTRANCE_LEVEL]):
				completed_levels.append(level_name)

	var saved_unlocked_levels: Variant = save_data.get("unlocked_levels", [LEVEL_ORDER[0]])
	# Older saves awarded the companion after level 3, including slots that skipped training.
	raccoon_joined = TRAINING_LEVEL in completed_levels or save_data.get("raccoon_joined", FIRST_BATTLE_LEVEL in completed_levels) == true
	if saved_unlocked_levels is Array:
		unlocked_levels.clear()
		for level_name in saved_unlocked_levels:
			if level_name is String and (level_name in LEVEL_ORDER or level_name == COURTYARD_LEVEL):
				unlocked_levels.append(level_name)
		if unlocked_levels.is_empty():
			unlocked_levels.append(LEVEL_ORDER[0])

	# Saves made before Night Street could unlock Garages directly after the duel.
	if selected_slot == CREATOR_SLOT or DUEL_LEVEL in completed_levels:
		if NIGHT_STREET_LEVEL not in unlocked_levels:
			unlocked_levels.append(NIGHT_STREET_LEVEL)
	# Older saves recorded the last selected location and the exit used there.
	if COURTYARD_LEVEL not in unlocked_levels and (
		NIGHT_STREET_LEVEL in completed_levels or current_level_name == NIGHT_STREET_LEVEL or NIGHT_STREET_SCENE in map_exits
	):
		unlocked_levels.append(COURTYARD_LEVEL)
	if selected_slot != CREATOR_SLOT and NIGHT_STREET_LEVEL not in completed_levels and GARAGES_LEVEL not in completed_levels:
		unlocked_levels.erase(GARAGES_LEVEL)
		if current_level_name == GARAGES_LEVEL:
			current_level_name = DUEL_LEVEL

	# Проверяем старую экипировку только после загрузки уровней, квестов и обысканных урн.
	var saved_equipment: Variant = save_data.get("equipped", {})
	if saved_equipment is Dictionary:
		for slot in EQUIPMENT:
			var id: Variant = saved_equipment.get(slot)
			if id is String and is_equipment_unlocked(slot, id):
				equipped[slot] = id

	has_saved_progress = true
