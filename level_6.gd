extends Node2D

const PLAYER_SPEED := 46.0
const DODGE_SPEED := 210.0
# Lower edge of the divider in the original 1280 x 720 bridge texture.
const DIVIDER_BOTTOM_PX := 354.0
const PLAYER_FEET_Y := 29.0
# Keep the walking line on the asphalt, inside the upper traffic lane.
const DIVIDER_CLEARANCE := 14.0
const LOWER_CURB_PX := 495.0
const ROUTE_LENGTH := 2304.0
const CAR_MARGIN := 80.0
const CAR_WIDTH := 112.0
const TRAFFIC_SPEED := [280.0, 310.0, 350.0]
const OUTER_LANES := [344.0, 422.0]
const CENTER_LANE := 384.0
const MIN_REACTION_TIME := 0.85
const MAP_SCENE := "res://Global_Map.tscn"

const TAXI := preload("res://textures/level 6/car_6.png")
const PATROL := preload("res://textures/level 6/car_7.png")
const COIN := preload("res://textures/currency_coin.png")
const SIREN := preload("res://bridge_siren.wav")
const CIVILIAN_TEXTURES: Array[Texture2D] = [
	preload("res://textures/level 6/car_1.png"),
	preload("res://textures/level 6/car_2.png"),
	preload("res://textures/level 6/car_3.png"),
	preload("res://textures/level 6/car_4.png"),
	preload("res://textures/level 6/car_5.png"),
	preload("res://textures/level 6/car_8.png"),
	preload("res://textures/level 6/car_9.png"),
]

class TrafficCar extends Sprite2D:
	var speed: float

	var destination_y: float
	var signal_time := 0.0
	var changing_lane := false

	func signal_turn(target: float, warning: float) -> void:
		destination_y = target
		signal_time = warning
		changing_lane = true
		queue_redraw()

	func advance(delta: float) -> void:
		position.x -= speed * delta
		if changing_lane:
			signal_time -= delta
			if signal_time <= 0.0:
				position.y = move_toward(position.y, destination_y, 85.0 * delta)
				z_index = floori(position.y)
				changing_lane = not is_equal_approx(position.y, destination_y)
			queue_redraw()

	func _draw() -> void:
		if changing_lane:
			# Keep the arrow readable at game scale, above the front indicator.
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE / scale)
			var lamp := Vector2(-45, -7)
			var direction := signf(destination_y - position.y)
			var color := Color("#ffcc49") if cos(signal_time * 16.0) > 0.0 else Color("#ad6416")
			draw_circle(lamp, 4, color)
			var tip := Vector2(-45, -26)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 6 * direction),
				tip + Vector2(-7, -5 * direction), tip + Vector2(7, -5 * direction)]), color)

	func touches_feet(feet: Vector2) -> bool:
		if absf(position.x - feet.x) > CAR_WIDTH * 0.5 + 4.0:
			return false
		# Sample the narrow support area between the shoes in world coordinates.
		for dx: float in [-4.0, 0.0, 4.0]:
			var point := to_local(feet + Vector2(dx, 0.0))
			if get_rect().has_point(point) and is_pixel_opaque(point):
				return true
		return false


@onready var player: CharacterBody2D = $Player
@onready var start_x := player.position.x
@onready var camera: Camera2D = $Camera2D
@onready var bridge: Sprite2D = $Bridge
@onready var barrier: Sprite2D = $Barrier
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
var _coins: Array[Sprite2D] = []
var _wheel: Sprite2D
var _wheel_caught := false
var _wheel_at := 18
var _wheel_notice: Label
var _collected := 0
var _coin_label := Label.new()
var _hint := Label.new()
var _siren := AudioStreamPlayer.new()
var _finale_started := false
var _patrol_delay := -1.0
var _dodge_touches: Dictionary[int, int] = {}
var _pending_dodge := 0


func _ready() -> void:
	get_viewport().size_changed.connect(_resize_bridge)
	_resize_bridge()
	$Player/CanvasLayer/Joystick.hide()
	$Player/CanvasLayer/Joystick.set_process_input(false)
	if OS.has_feature("aurora_phone"):
		# Keep the lower button away from the screen edge. Handle each finger
		# directly so the emulated mouse cannot press or release it again.
		var arrows: VBoxContainer = $DodgeControls/Arrows
		arrows.offset_left = 40
		arrows.grow_vertical = Control.GROW_DIRECTION_BEGIN
		arrows.offset_bottom = -36
		for button: Button in [up_button, down_button]:
			button.custom_minimum_size = Vector2(112, 78)
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.toggle_mode = true
	else:
		set_process_input(false)
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	_siren.stream = SIREN
	_siren.volume_db = -10.0
	add_child(_siren)
	player_sprite.play("walk_side")
	player_sprite.flip_h = false
	_build_hud()


func _resize_bridge() -> void:
	var view_size := get_viewport_rect().size
	bridge.region_rect = Rect2(0, 0, (start_x + ROUTE_LENGTH + view_size.x) / bridge.scale.x, bridge.texture.get_height())


func _input(event: InputEvent) -> void:
	if _game_over or _finished or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_handle_dodge(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag and _dodge_touches.has(event.index):
		_handle_dodge(event.index, event.position, true)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_dodge(-1, event.position, event.pressed, event.canceled)


func _handle_dodge(finger: int, pos: Vector2, pressed: bool, canceled := false) -> void:
	if not pressed or canceled:
		if not _dodge_touches.erase(finger):
			return
		if canceled:
			_pending_dodge = 0
	else:
		var direction := 0
		if down_button.get_global_rect().grow(6).has_point(pos):
			direction = 1
		elif up_button.get_global_rect().grow(6).has_point(pos):
			direction = -1
		if direction == 0 or direction == _dodge_touches.get(finger, 0):
			return
		_dodge_touches[finger] = direction
	get_viewport().set_input_as_handled()
	# The newest finger takes priority until it lifts.
	var held: int = _dodge_touches.values().back() if not _dodge_touches.is_empty() else 0
	# A quick tap can start and end between two physics ticks.
	if held != 0:
		_pending_dodge = held
	up_button.set_pressed_no_signal(held < 0)
	down_button.set_pressed_no_signal(held > 0)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if is_node_ready() and OS.has_feature("aurora_phone"):
				_dodge_touches.clear()
				_pending_dodge = 0
				up_button.set_pressed_no_signal(false)
				down_button.set_pressed_no_signal(false)


func _physics_process(delta: float) -> void:
	var tap := _pending_dodge
	_pending_dodge = 0
	if player.petting_pair.visible:
		return
	var vertical_input := Input.get_axis("ui_up", "ui_down")
	if up_button.button_pressed or down_button.button_pressed:
		vertical_input = float(down_button.button_pressed) - float(up_button.button_pressed)
	elif tap != 0:
		vertical_input = tap

	var next_x := minf(player.position.x + PLAYER_SPEED * delta, start_x + ROUTE_LENGTH)
	var min_y := bridge.position.y + DIVIDER_BOTTOM_PX * bridge.scale.y + DIVIDER_CLEARANCE - PLAYER_FEET_Y
	var max_y := bridge.position.y + LOWER_CURB_PX * bridge.scale.y - PLAYER_FEET_Y
	# The fence meets the divider. Its lower edge is the route around it.
	var blocked := barrier.transform * barrier.get_rect().grow(-1.0)
	var feet_x := player.position.x - 16.0
	var left_edge := blocked.position.x - 4.0
	var right_edge := blocked.end.x + 4.0
	if feet_x > left_edge and feet_x < right_edge:
		min_y = maxf(min_y, blocked.end.y - PLAYER_FEET_Y)
	player.position.y = clampf(player.position.y + vertical_input * DODGE_SPEED * delta, min_y, max_y)
	if feet_x <= left_edge and player.position.y + PLAYER_FEET_Y < blocked.end.y:
		next_x = minf(next_x, left_edge + 16.0)
	player.position.x = next_x
	player.z_index = floori(player.position.y + PLAYER_FEET_Y)
	camera.position.x = maxf(0.0, player.position.x - get_viewport_rect().size.x * 0.25)
	var percent := int((player.position.x - start_x) / ROUTE_LENGTH * 100.0)
	if percent != _displayed_percent:
		_displayed_percent = percent
		_progress_label.text = "ДО ФИНИША: %d%%" % (100 - percent)

	_spawn_timer -= delta
	if percent >= 90:
		_update_finale(delta)
	elif percent < 84 and _spawn_timer <= 0.0:
		_spawn_traffic_wave()
		_spawn_timer = GameState.DIFFICULTIES[GameState.difficulty].traffic_interval * randf_range(0.80, 1.0)

	_update_cars(delta)
	if _game_over:
		return
	_update_coins()
	if GameState.errands.needed("wheel") and not _wheel_caught:
		_update_wheel(delta, percent)
	if player.position.x >= start_x + ROUTE_LENGTH:
		_show_result(true)


func _spawn_traffic_wave() -> void:
	var speed: float = TRAFFIC_SPEED[GameState.difficulty]
	# Leave enough time after the car becomes visible to change lanes.
	var right_edge := camera.position.x + get_viewport_rect().size.x
	var time_to_approach := (right_edge - player.position.x - 67.0) / (speed + PLAYER_SPEED)
	if time_to_approach < MIN_REACTION_TIME:
		return
	_traffic_waves += 1
	var feet_y := player.position.y + PLAYER_FEET_Y
	var lane := CENTER_LANE
	for outer: float in OUTER_LANES:
		if absf(feet_y - outer) < absf(feet_y - lane):
			lane = outer
	var spawn_x := right_edge + CAR_MARGIN
	if _traffic_waves % 4 == 2 and time_to_approach >= 1.55:
		var taxi := _add_car(spawn_x, lane, speed, TAXI)
		var destination: float = OUTER_LANES.pick_random() if lane == CENTER_LANE else CENTER_LANE
		taxi.signal_turn(destination, CAR_MARGIN / speed + 0.8)
		return

	_add_car(spawn_x, lane, speed, CIVILIAN_TEXTURES.pick_random())
	if _traffic_waves % 3 == 1:
		# Reach the coin just after this car has passed its lane.
		var encounter_time := (spawn_x - player.position.x + 16.0) / (speed + PLAYER_SPEED)
		var coin_x := player.position.x - 16.0 + PLAYER_SPEED * (encounter_time + 0.65)
		_add_coin(coin_x, lane)

	# Paired cars occupy adjacent lanes so the opposite outer lane stays open.
	var pair_interval := 5 - GameState.difficulty
	if _traffic_waves % pair_interval == 0:
		var second_lane: float = OUTER_LANES.pick_random() if lane == CENTER_LANE else CENTER_LANE
		_add_car(spawn_x, second_lane, speed, CIVILIAN_TEXTURES.pick_random())


func _add_car(spawn_x: float, lane: float, speed: float, model: Texture2D) -> TrafficCar:
	var car := TrafficCar.new()
	car.speed = speed
	car.texture = model
	car.scale = Vector2.ONE * (CAR_WIDTH / car.texture.get_width())
	car.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	car.position = Vector2(spawn_x, lane)
	car.z_index = floori(lane)
	add_child(car)
	_cars.append(car)
	return car


func _update_cars(delta: float) -> void:
	# Match each car against the player's body near the character's feet.
	var player_center := player.position + Vector2(-16.0, PLAYER_FEET_Y)
	for index in range(_cars.size() - 1, -1, -1):
		var car := _cars[index]
		car.advance(delta)
		if car.touches_feet(player_center):
			_show_result(false)
			return

		if car.texture == PATROL and car.position.x < player_center.x - CAR_MARGIN:
			_hint.hide()
		if car.position.x < camera.position.x - CAR_MARGIN:
			car.queue_free()
			_cars.remove_at(index)


func _add_coin(x: float, lane: float) -> void:
	var coin := Sprite2D.new()
	coin.texture = COIN
	coin.scale = Vector2.ONE * (22.0 / COIN.get_width())
	coin.position = Vector2(x, lane)
	coin.z_index = 1
	add_child(coin)
	_coins.append(coin)


func _update_wheel(delta: float, percent: int) -> void:
	if not _wheel:
		if percent < _wheel_at or _wheel_at > 80: return
		_wheel = Sprite2D.new()
		_wheel.texture = preload("res://quests/errand_art.gd").symbol("wheel")
		var lane: float = {18: OUTER_LANES[1], 48: CENTER_LANE, 78: OUTER_LANES[0]}[_wheel_at]
		_wheel.position = Vector2(player.position.x + 390, lane)
		_wheel.scale = Vector2.ONE * 0.45
		_wheel.z_index = 600
		add_child(_wheel)
		_wheel_notice.text = "Колесо на %s полосе!" % {18: "нижней", 48: "средней", 78: "верхней"}[_wheel_at]
		_wheel_at += 30
	_wheel.position.x -= 90.0 * delta
	_wheel.rotation -= delta * 4.2
	var feet := player.position + Vector2(-16, PLAYER_FEET_Y)
	if feet.distance_to(_wheel.position) <= 29:
		_wheel_caught = true
		_wheel_notice.text = "Колесо у тебя! Донеси его до финиша."
	elif _wheel.position.x < feet.x - 32:
		_wheel_notice.text = "Впереди ещё одна попытка" if _wheel_at <= 80 else "Колесо укатилось. Вернись на мост ещё раз."
	else:
		return
	_wheel.queue_free()
	_wheel = null

func _update_coins() -> void:
	var feet := player.position + Vector2(-16.0, PLAYER_FEET_Y)
	for i in range(_coins.size() - 1, -1, -1):
		var coin := _coins[i]
		if feet.distance_squared_to(coin.position) <= 16.0 * 16.0:
			_collected += 1
			_coin_label.text = "Монеты: %d" % _collected
		elif coin.position.x >= feet.x - 18.0:
			continue
		coin.queue_free()
		_coins.remove_at(i)


func _update_finale(delta: float) -> void:
	var right_edge := camera.position.x + get_viewport_rect().size.x
	if not _finale_started:
		_finale_started = true
		_hint.text = "Сирена! Освободи среднюю полосу!"
		_siren.play()
		var speed: float = TRAFFIC_SPEED[GameState.difficulty]
		var lead := _add_car(right_edge + CAR_MARGIN, CENTER_LANE, speed, CIVILIAN_TEXTURES.pick_random())
		lead.signal_turn(OUTER_LANES.pick_random(), CAR_MARGIN / speed + 0.8)
		_patrol_delay = 1.5
	elif _patrol_delay >= 0.0:
		_patrol_delay -= delta
		if _patrol_delay <= 0.0:
			_add_car(right_edge + CAR_MARGIN, CENTER_LANE, 560.0, PATROL)
			_patrol_delay = -1.0


func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	var hud := Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(hud)

	_progress_label = Label.new()
	_progress_label.position = Vector2(180, 18)
	_progress_label.add_theme_font_size_override("font_size", 24)
	_progress_label.add_theme_color_override("font_color", Color.WHITE)
	_progress_label.text = "ДО ФИНИША: 100%"
	hud.add_child(_with_shadow(_progress_label))

	_coin_label.position = Vector2(24, 79)
	_coin_label.text = "Монеты: 0"
	hud.add_child(_with_shadow(_coin_label))
	if GameState.errands.needed("wheel"):
		_wheel_notice = Label.new()
		_wheel_notice.position = Vector2(24, 108)
		_wheel_notice.text = "Поймай колесо и дойди до финиша"
		_wheel_notice.add_theme_color_override("font_color", Color("#ffd15f"))
		hud.add_child(_with_shadow(_wheel_notice))
	_hint.position = Vector2(24, 52)
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", Color("fff0c5"))
	_hint.text = "Герой сам идёт вправо. Удерживай ↑ или ↓, чтобы уклониться."
	hud.add_child(_with_shadow(_hint))


func _with_shadow(label: Label) -> Label:
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label


func _show_result(won: bool) -> void:
	if _game_over or _finished:
		return
	_siren.stop()
	_game_over = not won
	_finished = won
	$DodgeControls.hide()
	$Player/CanvasLayer.hide()
	$Player/WalkingMenu.hide()
	set_physics_process(false)
	GameSettings.vibrate_result(won)
	player_sprite.stop()
	if won:
		if _wheel_caught:
			GameState.collect_errand("wheel")
		GameState.money += _collected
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
	subtitle.text = "Монеты за переход: +%d" % _collected if won else "Попробуй ещё раз и уворачивайся от машин."
	if won and _wheel_caught:
		subtitle.text += "\nКолесо получено · детали %d/3" % GameState.errands.parts.size()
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
