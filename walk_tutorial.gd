extends Node2D

@export var player: CharacterBody2D
@export var exit_zone: Area2D
@export var exit_hint := "Нажми «Взаимодействовать», чтобы открыть дверь."
@export var teach_movement := false
@export_multiline var intro_hint := ""

@onready var hud: Panel = $Overlay/HUD
@onready var hint: Label = $Overlay/HUD/Hint
@onready var marker: Node2D = $RouteMarker

var near_exit := false
var showing_intro := false
var start_position: Vector2


func _ready() -> void:
	set_physics_process(false)
	if not player or not exit_zone:
		marker.hide()
		return
	marker.global_position = exit_zone.interaction_position()
	exit_zone.body_entered.connect(_on_exit_proximity.bind(true))
	exit_zone.body_exited.connect(_on_exit_proximity.bind(false))
	if teach_movement:
		start_position = player.global_position
		set_physics_process(true)
		intro_hint = "Чтобы идти, тяни джойстик слева внизу или нажимай стрелки на клавиатуре."
	showing_intro = not intro_hint.is_empty()
	_update_hint()
	if showing_intro and not teach_movement:
		_schedule_hide()


func _physics_process(_delta: float) -> void:
	if player.global_position.distance_to(start_position) < 12.0:
		return
	set_physics_process(false)
	intro_hint = "Подойди к человеку или двери и нажми кнопку справа. Выход отмечен табличкой."
	_update_hint()
	_schedule_hide()


func _schedule_hide() -> void:
	var timer := create_tween()
	timer.tween_interval(9.0)
	timer.tween_callback(func() -> void:
		showing_intro = false
		_update_hint()
	)


func _on_exit_proximity(body: Node2D, nearby: bool) -> void:
	if body == player:
		near_exit = nearby
		marker.visible = not nearby
		_update_hint()


func _update_hint() -> void:
	hint.text = exit_hint if near_exit else intro_hint
	hud.visible = showing_intro or near_exit
