extends Node2D

@export var player: CharacterBody2D
@export var exit_zone: Area2D
@export var approach_hint := "Подойди к выходу."
@export var exit_hint := "Нажми «Взаимодействовать», чтобы открыть дверь."

@onready var hint: Label = $Overlay/HUD/Hint
@onready var marker: Node2D = $RouteMarker


func _ready() -> void:
	marker.global_position = exit_zone.interaction_position()
	hint.text = approach_hint
	exit_zone.body_entered.connect(_on_exit_proximity.bind(true))
	exit_zone.body_exited.connect(_on_exit_proximity.bind(false))


func _on_exit_proximity(body: Node2D, nearby: bool) -> void:
	if body == player:
		hint.text = exit_hint if nearby else approach_hint
		marker.visible = not nearby
