extends ColorRect

const FRAME := Vector2(1152, 648)
const ROUTE_SPEED := 230.0
const DESTINATION_HOLD := 2.4
const ROUTE := [
	Vector2(950, 202), Vector2(930, 202), Vector2(930, 234), Vector2(879, 234),
	Vector2(879, 308), Vector2(823, 308), Vector2(823, 316), Vector2(750, 316),
	Vector2(750, 366), Vector2(580, 368), Vector2(476, 374), Vector2(476, 399),
	Vector2(460, 401), Vector2(453, 373), Vector2(385, 373), Vector2(382, 341),
	Vector2(318, 341), Vector2(318, 411), Vector2(232, 411), Vector2(232, 456),
	Vector2(77, 456), Vector2(77, 420),
]

enum Beat { ARRIVAL, KEY, REPLY, SILENCE, REALIZATION, RETURN, NEIGHBOR, BED }
var beat := Beat.ARRIVAL
var timeline: Tween
var paused_music := false
var with_pet := false
var gear := preload("res://equipment_visual.gd").new()

@onready var stage: Node2D = $Stage
@onready var hall: Node2D = $Stage/Hall
@onready var pair: Node2D = $Stage/Hall/Set/Pair
@onready var hero: AnimatedSprite2D = $Stage/Hall/Set/Pair/Hero
@onready var companion: Sprite2D = $Stage/Hall/Set/Pair/Companion
@onready var opening: Node2D = $Stage/Hall/Set/Opening
@onready var map: Sprite2D = $Stage/Map
@onready var route: Line2D = $Stage/Map/Route
@onready var dialogue: Panel = $Stage/Dialogue
@onready var arrow: Label = $Stage/Dialogue/Arrow
@onready var credits: TextureRect = $Stage/Credits
@onready var fade: ColorRect = $Stage/Fade
@onready var sound: AudioStreamPlayer = $Sound

func _ready() -> void:
	resized.connect(_fit)
	_fit()
	paused_music = MusicPlayer.playing and not MusicPlayer.stream_paused
	if paused_music:
		MusicPlayer.stream_paused = true
	$Stage/Skip.pressed.connect(_finish)
	$Stage/Credits/Actions/Replay.pressed.connect(func(): get_tree().reload_current_scene())
	$Stage/Credits/Actions/Map.pressed.connect(func(): get_tree().change_scene_to_file(GameState.MAP_SCENE))

	hero.add_child(gear)
	with_pet = GameState.has_raccoon_companion()
	if with_pet:
		companion.texture = GameState.raccoon_texture("walk")
		companion.self_modulate = GameState.raccoon_tint()
		companion.scale = Vector2.ONE * GameState.raccoon_size_factor(1)
	else:
		# Creator slots can reach the hostel without recruiting the raccoon.
		companion.texture = preload("res://textures/BattleArena/enemies/students.png")
		companion.hframes = 14
		companion.vframes = 1
		companion.frame = 2
		companion.scale = Vector2.ONE * 1.6
		companion.position.y = -114
	hall.scale = Vector2.ONE * 1.12
	hero.play("walk_side", 1.8)
	timeline = create_tween().set_parallel()
	timeline.tween_property(fade, "modulate:a", 0.0, 0.55)
	timeline.tween_method(_walk, 70.0, 626.0, 2.1)
	timeline.chain().tween_callback(_arrive)

func _exit_tree() -> void:
	if paused_music and is_instance_valid(MusicPlayer):
		MusicPlayer.stream_paused = false

func _fit() -> void:
	stage.scale = Vector2.ONE * minf(size.x / FRAME.x, size.y / FRAME.y)
	stage.position = (size - FRAME * stage.scale) / 2.0

func _walk(x: float) -> void:
	pair.position.x = x
	if with_pet:
		companion.frame = 4 + int(x / 28.0) % 4
	else:
		companion.position.y = -114 - absf(sin(x / 21.0)) * 6

func _arrive() -> void:
	hero.play("idle_side")
	if with_pet:
		companion.frame = 4
	_say("Ты", "Ну наконец-то…")

func _say(speaker: String, line: String) -> void:
	$Stage/Dialogue/Speaker.text = speaker
	$Stage/Dialogue/Speech.text = line
	dialogue.show()

func _input(event: InputEvent) -> void:
	if beat == Beat.BED or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()
		return
	if not dialogue.visible or not arrow.visible:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if not event.pressed or event.canceled or $Stage/Skip.get_global_rect().has_point(event.position):
			return
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
			return
	elif not event.is_action_pressed("ui_accept"):
		return
	get_viewport().set_input_as_handled()
	_advance()

func _advance() -> void:
	beat += 1
	match beat:
		Beat.KEY:
			hero.flip_h = true
			gear.queue_redraw()
			_say("Ты", "Открывай. Ключи же у тебя?" if with_pet else "Открывай.")
		Beat.REPLY:
			if with_pet:
				companion.frame = 12
				companion.scale = Vector2.ONE * GameState.raccoon_size_factor(3)
				_say("Енот", "…")
			else:
				_say("Напарник", "В смысле я? Ключи же у тебя.")
		Beat.SILENCE:
			_check_keys()
		Beat.REALIZATION:
			_say("Ты", "…Нам что, теперь весь путь обратно?")
		Beat.RETURN:
			_show_route()
		Beat.BED:
			_finish(true)

func _check_keys() -> void:
	hero.flip_h = false
	hero.play("idle_down")
	_say("Ты", "Погоди. Они же были в кармане…")
	arrow.hide()
	timeline = create_tween()
	timeline.tween_interval(1.6)
	timeline.tween_callback(_say.bind("Староста · сообщение", "Ты ключи не забрал."))
	timeline.tween_interval(2.0)
	timeline.tween_callback(_say.bind("Староста · сообщение", "Ты ключи не забрал.\nТак и лежат на парте в 12-м корпусе."))
	timeline.tween_interval(2.0)
	timeline.tween_callback(arrow.show)

func _show_route() -> void:
	dialogue.hide()
	timeline = create_tween()
	timeline.tween_property(hall, "scale", Vector2.ONE, 1.15).set_trans(Tween.TRANS_SINE)
	timeline.parallel().tween_property(fade, "modulate:a", 1.0, 0.35).set_delay(0.8)
	timeline.tween_callback(func():
		map.show()
		route.add_point(ROUTE[0])
		route.add_point(ROUTE[0])
		$Stage/Map/Marker.position = ROUTE[0]
	)
	timeline.tween_property(fade, "modulate:a", 0.0, 0.25)
	timeline.tween_interval(1.1)
	timeline.tween_callback(_play.bind(preload("res://ending/return.wav"), 0.78))
	for i in range(1, ROUTE.size()):
		var distance: float = ROUTE[i - 1].distance_to(ROUTE[i])
		timeline.tween_method(_extend_route, ROUTE[i - 1], ROUTE[i], distance / ROUTE_SPEED)
		timeline.tween_callback(route.add_point.bind(ROUTE[i]))
	for pulse in 3:
		timeline.tween_property($Stage/Map/Marker, "scale", Vector2.ONE * 1.45, DESTINATION_HOLD / 6.0).set_trans(Tween.TRANS_SINE)
		timeline.tween_property($Stage/Map/Marker, "scale", Vector2.ONE, DESTINATION_HOLD / 6.0).set_trans(Tween.TRANS_SINE)
	timeline.tween_callback(_unlock)
	timeline.tween_property($Stage/Hall/Set/Opening/Door, "scale:x", 0.1, 0.55).set_trans(Tween.TRANS_SINE)
	timeline.parallel().tween_property($Stage/Hall/Set/Opening/Neighbor, "modulate:a", 1.0, 0.25).set_delay(0.29)
	timeline.tween_callback(func():
		beat = Beat.NEIGHBOR
		_say("Сосед", "Вы чего стоите? Я вообще-то весь день дома.")
	)

func _extend_route(point: Vector2) -> void:
	route.set_point_position(route.get_point_count() - 1, point)
	$Stage/Map/Marker.position = point

func _unlock() -> void:
	_play(preload("res://ending/lock.wav"))
	map.hide()
	hero.play("idle_side")
	if with_pet:
		companion.frame = 4
		companion.scale = Vector2.ONE * GameState.raccoon_size_factor(1)
	$Stage/Hall/Set/Opening/Neighbor.modulate.a = 0
	opening.show()

func _play(stream: AudioStream, pitch := 1.0) -> void:
	sound.stream = stream
	sound.pitch_scale = pitch
	sound.play()

func _finish(entering := false) -> void:
	beat = Beat.BED
	timeline.kill()
	$Stage/Skip.hide()
	dialogue.hide()
	sound.stop()
	timeline = create_tween()
	if entering:
		hero.play("walk_side", 1.8)
		timeline.tween_method(_walk, pair.position.x, 778.0, 0.65)
		timeline.parallel().tween_property(pair, "position:y", 460.0, 0.65)
		timeline.parallel().tween_property($Stage/Hall/Set/Opening/Neighbor, "modulate:a", 0.0, 0.25)
		timeline.parallel().tween_property(companion, "position:x", -58.0, 0.65)
		timeline.parallel().tween_property(fade, "modulate:a", 1.0, 0.4).set_delay(0.25)
	else:
		timeline.tween_property(fade, "modulate:a", 1.0, 0.45)
	timeline.tween_callback(func():
		credits.show()
		credits.get_node("Actions").hide()
		_play(preload("res://ending/rest.wav"))
	)
	timeline.tween_property(fade, "modulate:a", 0.0, 1.0)
	timeline.tween_callback(func():
		$Stage/Credits/Actions.show()
		$Stage/Credits/Actions/Map.grab_focus()
	)
