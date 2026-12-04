extends Node

signal money_changed(amount: int)
signal raccoon_skin_changed
signal equipment_changed

const RACCOON_SKINS := {
	"default": "Обычный", "gold": "Золотистый", "firefighter": "Пожарный",
	"skeleton": "Скелет", "red_panda": "Красная панда",
	"tracksuit": "Гопник", "shark": "Акула",
}
var _raccoon_textures: Dictionary[String, Texture2D] = {}
var raccoon_skin := "default":
	set(value):
		raccoon_skin = value if RACCOON_SKINS.has(value) else "default"
		_raccoon_textures.clear()
		raccoon_skin_changed.emit()

func raccoon_texture(sheet: String) -> Texture2D:
	if not _raccoon_textures.has(sheet):
		var folder := "" if raccoon_skin in ["default", "gold"] else raccoon_skin + "/"
		_raccoon_textures[sheet] = load("res://textures/raccoon/" + folder + sheet + ".png")
	return _raccoon_textures[sheet]

func raccoon_tint() -> Color:
	return Color("#ffd48e") if raccoon_skin == "gold" else Color.WHITE

func raccoon_portrait_texture() -> AtlasTexture:
	var portrait := AtlasTexture.new()
	portrait.atlas = raccoon_texture("walk")
	var cell := portrait.atlas.get_size() / 4
	portrait.region = Rect2(Vector2(0, cell.y * 3), cell)
	portrait.filter_clip = true
	return portrait

const SAVE_PATH := "user://savegame.json"
const CREATOR_SLOT := 4
var selected_slot := 1
var difficulty := 1
const DIFFICULTIES := [
	{"name": "Под пивом", "hp": 0.70, "attack": 0.65, "item_limit": 2, "traffic_interval": 2.0, "items": {"medkit": 2, "strength": 1, "bomb": 0, "brick": 1, "adrenaline": 0}},
	{"name": "На подумать", "hp": 1.0, "attack": 1.0, "item_limit": 2, "traffic_interval": 1.55, "items": {"medkit": 1, "strength": 0, "bomb": 0, "brick": 1, "adrenaline": 0}},
	{"name": "Отчисление", "hp": 1.12, "attack": 1.20, "item_limit": 1, "traffic_interval": 1.25, "items": {"medkit": 1, "strength": 0, "bomb": 0, "brick": 0, "adrenaline": 0}},
]
const TRAINING_LEVEL := "training"
const FIRST_BATTLE_LEVEL := "Level 3"
const VICTORY_COINS := {"Level 3": 40, "Level 5": 50, "Level 7": 60, "Level 8": 70}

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
const EQUIPMENT := {
	"armor": {
		"armor_1": {"name": "Стальной нагрудник", "style": 0, "color": Color("8fb8d0"), "hp": 8, "defense": 3, "set": 1},
		"armor_2": {"name": "Жилет связиста", "style": 1, "color": Color("88ad77"), "hp": 12, "defense": 2, "set": 2},
		"armor_3": {"name": "Хоккейный панцирь", "style": 2, "color": Color("eab17f"), "hp": 13, "defense": 3, "set": 3},
		"armor_4": {"name": "Куртка курьера", "style": 1, "color": Color("e46f58"), "hp": 16, "defense": 2, "set": 4},
		"jacket": {"name": "Кожаная куртка", "style": 1, "color": Color("bf916f"), "hp": 15, "defense": 3},
		"armor_6": {"name": "Стёганый жилет", "style": 2, "color": Color("989bd0"), "hp": 20, "defense": 1},
		"armor_7": {"name": "Титановый нагрудник", "style": 0, "color": Color("c6d9d4"), "hp": 9, "defense": 4},
		"armor_8": {"name": "Походная безрукавка", "style": 1, "color": Color("d1b877"), "hp": 22, "defense": 0},
		"armor_9": {"name": "Панцирь вратаря", "style": 2, "color": Color("78a9cc"), "hp": 12, "defense": 4},
		"armor_10": {"name": "Сигнальный жилет", "style": 1, "color": Color("f3cd59"), "hp": 18, "defense": 2},
	},
	"weapon": {
		"weapon_1": {"name": "Учебная сабля", "sprite": 0, "attack": 4, "crit_percent": 12, "crit_multiplier": 1.5, "set": 1},
		"weapon_2": {"name": "Гаечный ключ", "sprite": 1, "attack": 3, "crit_percent": 18, "crit_multiplier": 1.5, "set": 2},
		"weapon_3": {"name": "Хоккейная клюшка", "sprite": 2, "attack": 2, "crit_percent": 15, "crit_multiplier": 1.5, "set": 3},
		"weapon_4": {"name": "Фонарь курьера", "sprite": 3, "attack": 3, "crit_percent": 15, "crit_multiplier": 1.5, "set": 4},
		"bat": {"name": "Бейсбольная бита", "sprite": 4, "attack": 4, "crit_percent": 20, "crit_multiplier": 1.5},
		"weapon_6": {"name": "Кузнечный молот", "sprite": 5, "attack": 6, "crit_percent": 5, "crit_multiplier": 1.6},
		"weapon_7": {"name": "Рапира", "sprite": 6, "attack": 2, "crit_percent": 24, "crit_multiplier": 1.6},
		"weapon_8": {"name": "Туристический топорик", "sprite": 7, "attack": 5, "crit_percent": 10, "crit_multiplier": 1.6},
		"weapon_9": {"name": "Теннисная ракетка", "sprite": 8, "attack": 1, "crit_percent": 15, "crit_multiplier": 2},
		"weapon_10": {"name": "Бамбуковый посох", "sprite": 9, "attack": 3, "crit_percent": 25, "crit_multiplier": 1.4},
	},
}
const SET_BONUSES := {
	1: {"hp": 5},
	2: {"defense": 1},
	3: {"attack": 2},
	4: {"crit_percent": 5},
}
var searched_dumpsters: Array[String] = []
var lab_stage := ""
var dance_steps: Array[int] = []
var dance_matched := false
var photo_requested := false
var garden_photo: Dictionary = {}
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
	"Level 7",
	"Level 8",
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
	raccoon_skin = "default"
	equipped.clear()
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
	_reset_quests()
	item_counts.assign(DIFFICULTIES[difficulty].items)
	has_saved_progress = true
	save_game()

func load_slot(slot: int) -> void:
	raccoon_skin = "default"
	equipped.clear()
	raccoon_joined = false
	selected_slot = clampi(slot, 1, CREATOR_SLOT)
	current_level_name = LEVEL_ORDER[0]
	completed_levels.clear()
	unlocked_levels = [LEVEL_ORDER[0]]
	money = 0
	searched_dumpsters.clear()
	_reset_quests()
	difficulty = 1
	item_counts.assign(DIFFICULTIES[difficulty].items)
	has_saved_progress = false
	var path := slot_path(selected_slot)
	if selected_slot == 1 and not FileAccess.file_exists(path) and FileAccess.file_exists(SAVE_PATH):
		path = SAVE_PATH
	load_game(path)
	equipment_changed.emit()

func _reset_quests() -> void:
	lab_stage = ""
	dance_steps.clear()
	dance_matched = false
	photo_requested = false
	garden_photo.clear()

func set_lab_stage(stage: String) -> void:
	lab_stage = stage
	save_game()

func _load_quests(data: Dictionary) -> void:
	var stage = data.get("lab", "")
	if stage in ["asked", "found", "returned", "kept"]:
		lab_stage = stage
	var steps = data.get("dance", [])
	if steps is Array and steps.size() == 3:
		for step in steps:
			if not (step is float or step is int) or step < 0 or step > 2 or int(step) != step:
				break
			dance_steps.append(int(step))
		if dance_steps.size() != 3:
			dance_steps.clear()
	dance_matched = dance_steps.size() == 3 and data.get("matched") == true
	photo_requested = data.get("requested") == true
	var shot = data.get("photo", {})
	if shot is Dictionary and shot.get("center") is float and shot.get("zoom") is float and shot.get("beat") is float:
		garden_photo = {"center": clampf(shot.center, 0, 1), "zoom": clampf(shot.zoom, 1, 3), "beat": fposmod(shot.beat, 4.0)}

func equip(slot: String, id: String) -> void:
	if not EQUIPMENT.has(slot):
		return
	if id.is_empty():
		equipped.erase(slot)
	elif EQUIPMENT[slot].has(id):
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
	return equipment_stat("weapon", "crit_percent")

func hero_crit_multiplier() -> float:
	return float(equipped_item("weapon").get("crit_multiplier", 1.0))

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

func search_dumpster(dumpster_id: String, coin_range: Vector2i) -> int:
	if dumpster_id.is_empty() or dumpster_id in searched_dumpsters:
		return 0
	searched_dumpsters.append(dumpster_id)
	var coins := randi_range(coin_range.x, coin_range.y)
	money += coins
	save_game()
	return coins

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()
		if what == NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()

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
	var save_file := FileAccess.open(slot_path(selected_slot), FileAccess.WRITE)
	if save_file == null:
		push_error("Не удалось открыть файл сохранения: %s" % SAVE_PATH)
		return

	var save_data := {
		"current_level_name": current_level_name,
		"completed_levels": completed_levels,
		"raccoon_joined": raccoon_joined,
		"unlocked_levels": unlocked_levels,
		"item_counts": item_counts,
		"equipped": equipped,
		"raccoon_skin": raccoon_skin,
		"money": money,
		"searched_dumpsters": searched_dumpsters,
		"quests": {"lab": lab_stage, "dance": dance_steps, "matched": dance_matched,
			"requested": photo_requested, "photo": garden_photo},
		"difficulty": difficulty,
	}
	save_file.store_string(JSON.stringify(save_data))
	save_file.close()
	has_saved_progress = true

func load_game(path: String) -> void:
	if not FileAccess.file_exists(path):
		return

	var save_file := FileAccess.open(path, FileAccess.READ)
	if save_file == null:
		push_error("Не удалось открыть файл сохранения: %s" % SAVE_PATH)
		return

	var save_data = JSON.parse_string(save_file.get_as_text())
	save_file.close()
	if not save_data is Dictionary:
		push_error("Файл сохранения повреждён: ожидался JSON-объект")
		return
	difficulty = clampi(int(save_data.get("difficulty", 1)), 0, DIFFICULTIES.size() - 1)
	var quests = save_data.get("quests", {})
	if quests is Dictionary:
		_load_quests(quests)
	item_counts.assign(DIFFICULTIES[difficulty].items)

	var saved_money: Variant = save_data.get("money", 0)
	equipped.clear()
	var saved_equipment: Variant = save_data.get("equipped", {})
	raccoon_skin = str(save_data.get("raccoon_skin", "default"))
	if saved_equipment is Dictionary:
		for slot in EQUIPMENT:
			var id: Variant = saved_equipment.get(slot)
			if id is String and EQUIPMENT[slot].has(id):
				equipped[slot] = id
	if saved_money is int or saved_money is float:
		money = maxi(int(saved_money), 0)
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
	if saved_current_level is String and saved_current_level in LEVEL_ORDER:
		current_level_name = saved_current_level

	var saved_completed_levels: Variant = save_data.get("completed_levels", [])
	if saved_completed_levels is Array:
		completed_levels.clear()
		for level_name in saved_completed_levels:
			if level_name is String and (level_name in LEVEL_ORDER or level_name == TRAINING_LEVEL):
				completed_levels.append(level_name)

	var saved_unlocked_levels: Variant = save_data.get("unlocked_levels", [LEVEL_ORDER[0]])
	# Older saves awarded the companion after level 3, including slots that skipped training.
	raccoon_joined = TRAINING_LEVEL in completed_levels or save_data.get("raccoon_joined", FIRST_BATTLE_LEVEL in completed_levels) == true
	if saved_unlocked_levels is Array:
		unlocked_levels.clear()
		for level_name in saved_unlocked_levels:
			if level_name is String and level_name in LEVEL_ORDER:
				unlocked_levels.append(level_name)
		if unlocked_levels.is_empty():
			unlocked_levels.append(LEVEL_ORDER[0])

	has_saved_progress = true
