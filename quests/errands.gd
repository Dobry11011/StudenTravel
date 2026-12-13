extends RefCounted

const STREET := "Level 2 ( no fight )"
const GARDEN := "Level 4 ( no fight )"
const BRIDGE := "Level 6 ( no fight )"
const POSTERS := ["west", "stairs", "east"]
const PARTS := ["pump", "bell", "wheel"]
const PRESS := {"vest": "Жилетка журналиста", "cash": "120 монет", "reporter": "Енот-корреспондент"}
const GARAGE := {"bike": "Велосипед", "coat": "Куртка механика", "cash": "150 монет"}

var paper := ""
var posters: Array[String] = []
var bike := ""
var parts: Array[String] = []
var with_pet := true

func snapshot() -> Dictionary:
	return {"paper": paper, "posters": posters, "bike": bike, "parts": parts, "with_pet": with_pet}

func restore(data: Dictionary) -> void:
	var press = data.get("paper")
	var garage = data.get("bike")
	if press in ["read", "collect"] or PRESS.has(press):
		paper = press
	if garage == "collect" or GARAGE.has(garage):
		bike = garage
	for key in POSTERS:
		if data.get("posters") is Array and key in data.posters:
			posters.append(key)
	for key in PARTS:
		if data.get("parts") is Array and key in data.parts:
			parts.append(key)
	with_pet = data.get("with_pet", true) == true

func needed(key: String) -> bool:
	if key in POSTERS:
		return paper == "collect" and key not in posters
	return key in PARTS and bike == "collect" and key not in parts

func collect(key: String, pet: bool) -> bool:
	if not needed(key):
		return false
	if key in POSTERS:
		posters.append(key)
	else:
		parts.append(key)
		with_pet = with_pet and pet
	return true

func ready_for_reward(press: bool) -> bool:
	if press:
		return paper == "collect" and posters.size() == POSTERS.size()
	return bike == "collect" and parts.size() == PARTS.size()

func badge(level: String, state: Node) -> String:
	match level:
		STREET:
			if state.lab_stage == "found": return "✓"
			if needed("bell") or (paper == "collect" and not ready_for_reward(true)): return "?"
			if state.lab_stage == "": return "!"
		GARDEN:
			if ready_for_reward(true): return "✓"
			if state.lab_stage == "asked" or paper == "read" or needed("pump"): return "?"
		BRIDGE:
			if needed("wheel"): return "?"
		state.NIGHT_STREET_LEVEL:
			if paper == "": return "!"
		state.GARAGES_LEVEL:
			if level in state.completed_levels:
				if ready_for_reward(false): return "✓"
				if bike == "": return "!"
	if level in [STREET, GARDEN, state.NIGHT_STREET_LEVEL] and state.dance_wins < state.DANCE_GOAL:
		return "!" if state.dance_wins == 0 else "?"
	return ""
