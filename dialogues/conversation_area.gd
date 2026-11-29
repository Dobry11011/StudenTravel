extends "res://interaction_area.gd"

const DialoguePanel := preload("res://quests/quest_panel.tscn")
@export var speakers: PackedStringArray
@export var meeting_place := ""
@export var reach := Vector2.ZERO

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
	get_tree().current_scene.add_child(panel)
	panel.converse(speakers, meeting_place)
