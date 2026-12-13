extends VBoxContainer

signal rewarded(id: String)

const MOVES := ["Влево", "Прыжок", "Вправо"]
const BEAT_SECONDS := 0.62
const STUDENTS := preload("res://textures/campus_npcs.png")
const HERO := preload("res://textures/Player/Idle_Down/image-Photoroom (3)_57.png")

var floor_space := Control.new()
var prompt := Label.new()
var buttons := HBoxContainer.new()
var timer := Timer.new()
var speaker := AudioStreamPlayer.new()
var pattern: Array[int] = [0, 1, 2]
var entered: Array[int] = []
var beat := 0
var move := -1
var demonstrating := true
var motion_time := BEAT_SECONDS

func begin() -> void:
	add_theme_constant_override("separation", 10)
	floor_space.custom_minimum_size.y = 150
	add_child(floor_space)
	floor_space.draw.connect(_draw_floor)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.custom_minimum_size.y = 48
	add_child(prompt)
	add_child(buttons)
	buttons.add_theme_constant_override("separation", 10)
	for i in MOVES.size():
		var button := Button.new()
		button.text = MOVES[i]
		button.custom_minimum_size = Vector2(130, 50)
		buttons.add_child(button)
		button.pressed.connect(_step.bind(i))
	for button in buttons.get_children():
		button.disabled = true
	timer.wait_time = BEAT_SECONDS
	timer.timeout.connect(_next_beat)
	add_child(timer)
	speaker.stream = _beat_sound()
	speaker.volume_db = -16
	add_child(speaker)
	pattern.shuffle()
	_next_beat()
	timer.start()

func _next_beat() -> void:
	if beat < pattern.size():
		move = pattern[beat]
		beat += 1
		prompt.text = "Запоминай · %d/3 · %s" % [beat, MOVES[move]]
		_sound(move)
	else:
		timer.stop()
		move = -1
		demonstrating = false
		prompt.text = "Теперь ты. Повтори три движения по порядку."
		for button in buttons.get_children():
			button.disabled = false
	floor_space.queue_redraw()

func _step(index: int) -> void:
	if demonstrating or entered.size() >= 3:
		return
	move = index
	entered.append(index)
	_sound(move)
	floor_space.queue_redraw()
	var names := PackedStringArray()
	for step in entered:
		names.append(MOVES[step])
	prompt.text = "Твой номер · " + " / ".join(names)
	if entered.size() == 3:
		for button in buttons.get_children():
			button.disabled = true
		var matched := entered == pattern
		var reward := GameState.record_dance(matched)
		if matched:
			prompt.text = "Исаев: «Один в один!» · Успехи %d/%d" % [GameState.dance_wins, GameState.DANCE_GOAL]
		elif GameState.has_raccoon_companion():
			prompt.text = "Енот повторяет твой шаг. Исаев: «Так даже лучше!»"
		else:
			prompt.text = "Исаев: «У тебя своя версия! Попробуем ещё раз?»"
		if reward != "":
			rewarded.emit(reward)

func _draw_floor() -> void:
	var rect := Rect2(Vector2.ZERO, floor_space.size)
	var middle := rect.size.x / 2
	floor_space.draw_rect(rect, Color("#253447"))
	floor_space.draw_rect(Rect2(0, 116, rect.size.x, 34), Color("#344856"))
	floor_space.draw_line(Vector2(0, 116), Vector2(rect.size.x, 116), Color("#e8bb71"), 2)
	_pose(STUDENTS, Rect2(0,0,40,64), middle - 85, demonstrating, false)
	_pose(HERO, Rect2(Vector2.ZERO, HERO.get_size()), middle + 10, not demonstrating, false)

func _pose(texture: Texture2D, region: Rect2, x: float, dancing: bool, small: bool) -> void:
	var height := 53.0 if small else 97.0
	var foot := Vector2(x, 130)
	var angle := 0.0
	if dancing:
		var pulse := sin(PI * minf(motion_time / 0.48, 1.0))
		match move:
			0:
				foot.x -= 16 * pulse
				angle = -0.18 * pulse
			1: foot.y -= 27 * pulse
			2:
				foot.x += 16 * pulse
				angle = 0.18 * pulse
	var extent := Vector2(region.size.aspect() * height, height)
	floor_space.draw_set_transform(foot, angle)
	var tint := GameState.raccoon_tint() if small else Color.WHITE
	floor_space.draw_texture_rect_region(texture, Rect2(Vector2(-extent.x / 2, -height), extent), region, tint)
	floor_space.draw_set_transform(Vector2.ZERO, 0)

func _sound(index: int) -> void:
	motion_time = 0
	speaker.pitch_scale = 0.9 + 0.18 * index
	speaker.play()

func _process(delta: float) -> void:
	if motion_time < BEAT_SECONDS:
		motion_time += delta
		floor_space.queue_redraw()

func _beat_sound() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.mix_rate = 22050
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	var samples := 2300
	pcm.resize(samples * 2)
	for i in samples:
		var t := float(i) / sound.mix_rate
		var fade := exp(-t * 44) * minf(1, t * 900)
		pcm.encode_s16(i * 2, roundi(sin(TAU * (128 * t + 1.5 * (1 - exp(-32 * t)))) * 24500 * fade))
	sound.data = pcm
	return sound
