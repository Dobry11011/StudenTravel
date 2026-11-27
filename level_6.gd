extends Node2D

const PLAYER_SPEED := 46.0
const DODGE_SPEED := 210.0
# Lower edge of the divider in the original 1280 x 720 bridge texture.
const DIVIDER_BOTTOM_PX := 354.0
const PLAYER_FEET_Y := 29.0
const LOWER_CURB_PX := 495.0
const ROUTE_LENGTH := 2304.0
const CAR_MARGIN := 80.0
const TRAFFIC_SPEED := [280.0, 310.0, 350.0]
const OUTER_LANES := [346.0, 422.0]
const CENTER_LANE := 384.0
const MIN_REACTION_TIME := 0.85
const MAP_SCENE := "res://Global_Map.tscn"

const CAR_TEXTURES: Array[Texture2D] = [
	preload("res://textures/level 6/car_1.png"),
	preload("res://textures/level 6/car_2.png"),
	preload("res://textures/level 6/car_3.png"),
	preload("res://textures/level 6/car_4.png"),
	preload("res://textures/level 6/car_5.png"),
	preload("res://textures/level 6/car_6.png"),
	preload("res://textures/level 6/car_7.png"),
	preload("res://textures/level 6/car_8.png"),
	preload("res://textures/level 6/car_9.png"),
]

class TrafficCar extends Sprite2D:
	var speed: float


@onready var player: CharacterBody2D = $Player
@onready var start_x := player.position.x
@onready var camera: Camera2D = $Camera2D
@onready var bridge: Sprite2D = $Bridge
@onready var player_sprite: AnimatedSprite2D = $Player/AnimatedSprite2D
@onready var up_button: Button = $DodgeControls/Arrows/Up
@onready var down_button: Button = $DodgeControls/Arrows/Down

var _cars: Array[TrafficCar] = []
var _traffic_waves := 0
var _spawn_timer := 0.8
var _game_over := false
var _finished := false
var _progress_label: Label
var _displayed_percent := 0
var _result_layer: CanvasLayer


func _ready() -> void:
	get_viewport().size_changed.connect(_resize_bridge)
	_resize_bridge()
	$Player/CanvasLayer/Joystick.hide()
	$Player/CanvasLayer/Joystick.set_process_input(false)
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	player_sprite.play("walk_side")
	player_sprite.flip_h = false
	_build_hud()


func _resize_bridge() -> void:
	var view_size := get_viewport_rect().size
	bridge.region_rect = Rect2(0, 0, (start_x + ROUTE_LENGTH + view_size.x) / bridge.scale.x, bridge.texture.get_height())


func _process(delta: float) -> void:
	if player.petting_pair.visible:
		return
	var vertical_input := Input.get_axis("ui_up", "ui_down")
	if up_button.button_pressed or down_button.button_pressed:
		vertical_input = float(down_button.button_pressed) - float(up_button.button_pressed)

	player.position.x = minf(player.position.x + PLAYER_SPEED * delta, start_x + ROUTE_LENGTH)
	var min_y := bridge.position.y + DIVIDER_BOTTOM_PX * bridge.scale.y - PLAYER_FEET_Y
	var max_y := bridge.position.y + LOWER_CURB_PX * bridge.scale.y - PLAYER_FEET_Y
	player.position.y = clampf(player.position.y + vertical_input * DODGE_SPEED * delta, min_y, max_y)
	player.z_index = floori(player.position.y + PLAYER_FEET_Y)
	camera.position.x = maxf(0.0, player.position.x - get_viewport_rect().size.x * 0.25)
	var percent := int((player.position.x - start_x) / ROUTE_LENGTH * 100.0)
	if percent != _displayed_percent:
		_displayed_percent = percent
		_progress_label.text = "ДО ФИНИША: %d%%" % percent

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_traffic_wave()
		_spawn_timer = GameState.DIFFICULTIES[GameState.difficulty].traffic_interval * randf_range(0.80, 1.0)

	_update_cars(delta)
	if player.position.x >= start_x + ROUTE_LENGTH:
		_show_result(true)


func _spawn_traffic_wave() -> void:
	var speed: float = TRAFFIC_SPEED[GameState.difficulty]
	# Leave enough time after the car becomes visible to change lanes.
	var right_edge := camera.position.x + get_viewport_rect().size.x
	if (right_edge - player.position.x - 67.0) / (speed + PLAYER_SPEED) < MIN_REACTION_TIME:
		return
	_traffic_waves += 1
	var feet_y := player.position.y + PLAYER_FEET_Y
	var lane := CENTER_LANE
	for outer: float in OUTER_LANES:
		if absf(feet_y - outer) < absf(feet_y - lane):
			lane = outer
	var spawn_x := right_edge + CAR_MARGIN
	_add_car(spawn_x, lane, speed)

	# Paired cars occupy adjacent lanes so the opposite outer lane stays open.
	var pair_interval := 5 - GameState.difficulty
	if _traffic_waves % pair_interval == 0:
		var second_lane: float = OUTER_LANES.pick_random() if lane == CENTER_LANE else CENTER_LANE
		_add_car(spawn_x, second_lane, speed)


func _add_car(spawn_x: float, lane: float, speed: float) -> void:
	var car := TrafficCar.new()
	car.speed = speed
	car.texture = CAR_TEXTURES.pick_random()
	car.scale = Vector2.ONE * (112.0 / car.texture.get_width())
	car.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	car.position = Vector2(spawn_x, lane)
	car.z_index = floori(lane)
	add_child(car)
	_cars.append(car)


func _update_cars(delta: float) -> void:
	# Match each car against the player's body near the character's feet.
	var player_center := player.position + Vector2(-16.0, PLAYER_FEET_Y)
	for index in range(_cars.size() - 1, -1, -1):
		var car := _cars[index]
		car.position.x -= car.speed * delta
		var separation := player_center - car.position
		if absf(separation.x) < 67.0 and absf(separation.y) < 38.0:
			_show_result(false)
			return

		if car.position.x < camera.position.x - CAR_MARGIN:
			car.queue_free()
			_cars.remove_at(index)


func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	var hud := Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(hud)

	_progress_label = Label.new()
	_progress_label.position = Vector2(24, 18)
	_progress_label.add_theme_font_size_override("font_size", 24)
	_progress_label.add_theme_color_override("font_color", Color.WHITE)
	_progress_label.text = "ДО ФИНИША: 0%"
	hud.add_child(_with_shadow(_progress_label))

	var help := Label.new()
	help.position = Vector2(24, 52)
	help.add_theme_font_size_override("font_size", 17)
	help.add_theme_color_override("font_color", Color("fff0c5"))
	help.text = "Удерживай ↑ или ↓, чтобы уклониться"
	hud.add_child(_with_shadow(help))


func _with_shadow(label: Label) -> Label:
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label


func _show_result(won: bool) -> void:
	if _game_over or _finished:
		return
	_game_over = not won
	_finished = won
	$DodgeControls.hide()
	$Player/CanvasLayer.hide()
	set_process(false)
	GameSettings.vibrate_result(won)
	player_sprite.stop()
	if won:
		GameState.complete_current_level()

	_result_layer = CanvasLayer.new()
	_result_layer.layer = 20
	add_child(_result_layer)
	var overlay := ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.72)
	_result_layer.add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(390, 250)
	center.add_child(panel)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 16)
	panel.add_child(contents)

	var title := Label.new()
	title.text = "Мост пройден!" if won else "Ты попал под машину!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	contents.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Отлично, путь свободен." if won else "Попробуй ещё раз и уворачивайся от машин."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contents.add_child(subtitle)

	var action := Button.new()
	action.custom_minimum_size.y = 48
	action.text = "Продолжить" if won else "Заново"
	action.pressed.connect(_on_result_action_pressed)
	contents.add_child(action)

	var map_button := Button.new()
	map_button.custom_minimum_size.y = 42
	map_button.text = "На карту"
	map_button.pressed.connect(_on_map_pressed)
	contents.add_child(map_button)


func _on_result_action_pressed() -> void:
	if _finished:
		get_tree().change_scene_to_file(MAP_SCENE)
	else:
		get_tree().reload_current_scene()


func _on_map_pressed() -> void:
	get_tree().change_scene_to_file(MAP_SCENE)
