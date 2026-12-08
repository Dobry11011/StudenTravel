extends Node2D

@export var player: CharacterBody2D
@export var exit_zone: Area2D
@export var exit_hint := "Нажми «Взаимодействовать», чтобы открыть дверь."
@export_multiline var intro_hint := ""

@onready var hud: Panel = $Overlay/HUD
@onready var hint: Label = $Overlay/HUD/Hint
@onready var marker: Node2D = $RouteMarker

var near_exit := false
var showing_intro := false


func _ready() -> void:
	marker.global_position = exit_zone.interaction_position()
	exit_zone.body_entered.connect(_on_exit_proximity.bind(true))
	exit_zone.body_exited.connect(_on_exit_proximity.bind(false))
	showing_intro = not intro_hint.is_empty()
	_update_hint()
	if showing_intro:
		await get_tree().create_timer(9.0, false).timeout
		showing_intro = false
		_update_hint()


func _on_exit_proximity(body: Node2D, nearby: bool) -> void:
	if body == player:
		near_exit = nearby
		marker.visible = not nearby
		_update_hint()


func _update_hint() -> void:
	hint.text = intro_hint if showing_intro else exit_hint
	hud.visible = showing_intro or near_exit
