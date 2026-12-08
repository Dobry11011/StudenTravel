extends "res://interaction_area.gd"

const DialoguePanel := preload("res://quests/quest_panel.tscn")
@export var speakers: PackedStringArray
@export var meeting_place := ""
@export var reach := Vector2.ZERO
@export var portrait_sheet: Texture2D
@export var portrait_regions: Dictionary[String, Rect2i] = {}

func _ready() -> void:
	super._ready()
	if reach != Vector2.ZERO:
		var area := RectangleShape2D.new()
		area.size = reach
		interaction_shape.shape = area

func interaction_prompt() -> String:
	return "Поговорить" if not speakers.is_empty() else "Взаимодействовать"

func interact() -> void:
	var panel := DialoguePanel.instantiate()
	for speaker in portrait_regions:
		panel.set_portrait_region(speaker, portrait_sheet, portrait_regions[speaker])
	var lecturer := get_node_or_null("Lecturer") as Sprite2D
	if lecturer and speakers.size() == 1:
		panel.set_actor_portrait(speakers[0], lecturer)
	get_tree().current_scene.add_child(panel)
	panel.converse(speakers, meeting_place)
