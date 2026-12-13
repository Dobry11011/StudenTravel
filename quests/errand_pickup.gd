extends "res://interaction_area.gd"

@export var key := ""
const PanelScene := preload("res://quests/quest_panel.tscn")
const Art := preload("res://quests/errand_art.gd")

func _ready() -> void:
	if not GameState.errands.needed(key):
		queue_free()
		return
	super._ready()
	var icon := Sprite2D.new()
	icon.texture = Art.symbol("pump" if key == "pump" else "poster")
	icon.scale = Vector2.ONE * (0.34 if key == "pump" else 0.26)
	icon.position.y = -10 if key == "pump" else -28
	icon.z_index = 2
	add_child(icon)
	var mark := Label.new()
	mark.text = "?"
	mark.position = Vector2(-6, icon.position.y - 47)
	mark.add_theme_font_size_override("font_size", 22)
	mark.add_theme_color_override("font_color", Color("#7ae2ff"))
	mark.add_theme_constant_override("outline_size", 6)
	mark.z_index = 3
	add_child(mark)
	var bob := create_tween().set_loops()
	bob.tween_property(mark, "position:y", mark.position.y - 5, 0.55)
	bob.tween_property(mark, "position:y", mark.position.y, 0.55)

func interaction_prompt() -> String:
	if key == "pump":
		return "Попросить енота" if GameState.has_raccoon_companion() else "Достать насос"
	return "Снять газету"

func interact() -> void:
	if not GameState.collect_errand(key): return
	var panel := PanelScene.instantiate()
	get_tree().current_scene.add_child(panel)
	var q := GameState.errands
	if key == "pump":
		var line := "Енот пролез под скамейку и выкатил насос. На ручке нацарапано «Гараж № 28»." if GameState.has_raccoon_companion() else "Под скамейкой лежит насос с надписью «Гараж № 28»."
		panel.reward_card("Насос", "Детали · %d/3" % q.parts.size(), Art.symbol("pump"), line, "Легендарный велосипед")
	else:
		var line := "Вернись к Газетчику на скамейке в сквере." if q.ready_for_reward(true) else "Остальные экземпляры висят у входа в университет и на досках объявлений."
		panel.reward_card("Газеты · %d/3" % q.posters.size(), "Экземпляр снят", Art.symbol("poster"), line, "Газета завтрашнего дня")
	panel.back()
	queue_free()
