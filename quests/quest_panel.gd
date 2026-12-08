extends CanvasLayer

const Picture := preload("res://quests/garden_picture.gd")
const Dance := preload("res://quests/dance_game.gd")
const Dialogue := preload("res://dialogues/campus_dialogues.gd")

@onready var title: Label = $Shade/Card/Content/Title
@onready var speech: Label = $Shade/Card/Content/Speech
@onready var activity: VBoxContainer = $Shade/Card/Content/Activity
@onready var actions: HFlowContainer = $Shade/Card/Content/Actions
@onready var dialogue_frame: TextureRect = $Shade/Dialogue/Frame
var portraits: Dictionary[String, Texture2D] = {}
var portrait_flips: Dictionary[String, bool] = {}
var picture: Picture

func set_portrait_region(speaker: String, sheet: Texture2D, region: Rect2) -> void:
	var portrait := AtlasTexture.new()
	portrait.atlas = sheet
	portrait.region = region
	portrait.filter_clip = true
	portraits[speaker] = portrait

func set_actor_portrait(speaker: String, actor: Sprite2D) -> void:
	var region := actor.region_rect if actor.region_enabled else Rect2(Vector2.ZERO, actor.texture.get_size())
	var cell := region.size / Vector2(actor.hframes, actor.vframes)
	set_portrait_region(speaker, actor.texture, Rect2(region.position + Vector2(actor.frame_coords) * cell, cell))
	portrait_flips[speaker] = actor.flip_h

func _ready() -> void:
	get_tree().paused = true

func _exit_tree() -> void:
	get_tree().paused = false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()

func page(heading: String, body: String, speaker := "") -> void:
	for box in [activity, actions]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()

	var is_dialogue := speaker != ""
	$Shade/Card.visible = not is_dialogue
	$Shade/Dialogue.visible = is_dialogue
	$Shade.color.a = 0.35 if is_dialogue else 0.8
	if is_dialogue:
		title = dialogue_frame.get_node("Title")
		speech = dialogue_frame.get_node("Scroll/Content/Speech")
		actions = dialogue_frame.get_node("Scroll/Content/Actions")
		dialogue_frame.get_node("Scroll").scroll_vertical = 0
		var portrait: TextureRect = dialogue_frame.get_node("Portrait")
		portrait.texture = portraits.get(speaker)
		portrait.flip_h = portrait_flips.get(speaker, false)
	else:
		title = $Shade/Card/Content/Title
		speech = $Shade/Card/Content/Speech
		actions = $Shade/Card/Content/Actions
	title.text = heading
	speech.text = body

func choice(label: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = label
	var dialogue := dialogue_frame.is_visible_in_tree()
	button.custom_minimum_size.y = 36 if dialogue else 46
	button.add_theme_font_size_override("font_size", 14 if dialogue else 15)
	button.pressed.connect(pressed)
	actions.add_child(button)
	if actions.get_child_count() == 1:
		button.grab_focus()
	return button

func back(label := "Вернуться") -> void:
	choice(label, queue_free)

func converse(names: PackedStringArray, place: String) -> void:
	if names.size() == 1:
		talk(names[0])
		return
	page(place, "С кем заговорить?", place if place != "" else "Группа")
	for person in names:
		choice(person, talk.bind(person, converse.bind(names, place)))
	back("Уйти")

func talk(person: String, previous := Callable(), question := "") -> void:
	var lines: Array = Dialogue.PEOPLE[person]
	var replies: Dictionary = lines[1]
	page(person, replies.get(question, lines[0]), person)
	for topic: String in replies:
		if topic != question:
			choice(topic, talk.bind(person, previous, topic))
	if person == "Даня":
		choice("О тетради", lab_student)
	if previous.is_valid():
		choice("Назад", previous)
	back("Попрощаться")

func start(role: String) -> void:
	match role:
		"student": lab_student()
		"notebook": lab_notebook()
		"monitor": photo_order()
		"garden": garden()
		"isaev": dance_offer()
		"kitchen": kitchen()
		"stage": dance(true)
		"board": board()

func lab_student() -> void:
	page("Лаба за прошлый год", "", "Даня")
	match GameState.lab_stage:
		"":
			speech.text = "Студент рвётся на пару. «У кого есть лабы за прошлый год? Тетрадь с лиловой обложкой. Последний раз видел её в сквере»."
			choice("Поищу", advance_lab.bind("asked"))
		"asked":
			speech.text = "«В сквере, у южной лестницы. Енот там всё вынюхивает. Если найдёшь тетрадь, я буду на улице у универа»."
		"found":
			speech.text = "«Лиловая обложка! Это та самая лаба?»"
			choice("Отдать тетрадь", advance_lab.bind("returned"))
			choice("Оставить шпаргалку", keep_notebook)
		"returned":
			speech.text = "«Спас! Заходи в общагу. На кухне оставлю тебе место»."
		"kept":
			speech.text = "Студент листает пустую тетрадь. «Ладно, попробую сам»."
	choice("Спросить о лабе", talk.bind("Даня", lab_student))
	back()

func advance_lab(stage: String) -> void:
	GameState.set_lab_stage(stage)
	lab_student()

func lab_notebook() -> void:
	GameState.set_lab_stage("found")
	page("Лиловая тетрадь", "Енот вытянул тетрадь из-под края урны. Между страницами — решения и замечания препода красной ручкой.")
	choice("Отнести студенту", queue_free)
	choice("Оставить шпаргалку", keep_notebook)

func keep_notebook() -> void:
	GameState.set_lab_stage("kept")
	page("Шпаргалка в кармане", "На последней странице записано «Пересдача в общаге». Пригодится.")
	back()

func kitchen() -> void:
	if GameState.lab_stage == "returned":
		page("Свои на кухне", "Студент освобождает тебе стул. На плите шипит сковородка. «За ту лабу — первая порция тебе. С луком будешь?»", "Даня")
		choice("С луком!", kitchen_reply.bind("«Тогда бери вот эту, с румяным краем. Я тебе специально оставил»."))
		choice("Мне без лука", kitchen_reply.bind("«Тут отдельно отложено. Я соседей на кухне знаю, всегда делаю две сковородки»."))
	else:
		page("Вечерняя пересдача", "Ты разворачиваешь шпаргалку. Препод поправляет очки. «Красивый почерк. Мой. А теперь объясни вторую строчку своими словами».", "Преподаватель на пересдаче")
		choice("Спросить преподавателя", talk.bind("Преподаватель на пересдаче", kitchen))
	back()

func kitchen_reply(reply: String) -> void:
	page("Даня", reply, "Даня")
	choice("Поговорить о тетради", talk.bind("Даня", kitchen))
	back("Спасибо!")

func photo_order() -> void:
	page("Фото для отчёта", "Староста протягивает камеру. «Для стенда в общаге нужен приличный кадр. Исаев репетирует с первокурсником в сквере».", "Староста")
	if not GameState.photo_requested:
		choice("Взять камеру", accept_camera)
	else:
		speech.text = "«Камера у тебя. Попроси Исаева в сквере встать в кадр. Снимок повесим в общаге»."
	choice("Про стенд", talk.bind("Староста", photo_order))
	back()

func accept_camera() -> void:
	GameState.photo_requested = true
	GameState.save_game()
	photo_order()

func garden() -> void:
	page("Репетиция в сквере", "Исаев поправляет лямку рюкзака. «Сначала танцуем или снимаем? Староста просила фото для стенда в общаге».", "Исаев")
	choice("Учить движения", dance.bind(false))
	choice("Ещё дубль" if not GameState.garden_photo.is_empty() else "Снять для стенда", camera)
	choice("Спросить Исаева", talk.bind("Исаев", garden))
	choice("Спросить первокурсника", talk.bind("Первокурсник", garden))
	back()

func dance_offer() -> void:
	page("Исаев ставит номер", "«Я мастер тиктоника. Смотри на ноги, запоминай три движения и повторяй. В общаге покажем номер вместе».", "Исаев")
	choice("Репетировать", dance.bind(false))
	choice("Про тиктоник", talk.bind("Исаев", dance_offer))
	back()

func dance(encore: bool) -> void:
	page("Танцпол общаги" if encore else "Репетиция Исаева", "")
	var game := Dance.new()
	activity.add_child(game)
	game.begin(encore)
	if encore:
		choice("Поговорить с Исаевым", talk.bind("Исаев", dance.bind(true)))
	back("Уйти с танцпола" if encore else "Закончить")

func show_picture(shot: Dictionary) -> void:
	var frame := AspectRatioContainer.new()
	frame.ratio = Picture.STAGE.aspect()
	frame.custom_minimum_size.y = 175
	activity.add_child(frame)
	var clip := Control.new()
	clip.clip_contents = true
	frame.add_child(clip)
	picture = Picture.new()
	clip.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not shot.is_empty():
		picture.set_shot(shot)

func slider_row(label: String, value: float, low: float, high: float, changed: Callable) -> HSlider:
	var row := HBoxContainer.new()
	activity.add_child(row)
	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size.x = 145
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.value = value
	slider.custom_minimum_size.y = 42
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	slider.value_changed.connect(changed)
	return slider

func camera() -> void:
	if not GameState.photo_requested:
		GameState.photo_requested = true
		GameState.save_game()
	page("Видоискатель", "Приблизь сцену, выбери кадр и поймай момент.")
	show_picture(GameState.garden_photo)
	if GameState.garden_photo.is_empty():
		picture.zoom = 1.35
	picture.live = true
	slider_row("Приблизить", picture.zoom, 1, 3, func(v: float): picture.zoom = v)
	var pan := slider_row("Навести", picture.center, 0, 1, func(v: float): picture.center = v)
	picture.gui_input.connect(_drag_camera.bind(pan))
	choice("Спуск", take_picture)
	back()

func _drag_camera(event: InputEvent, pan: HSlider) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and picture.zoom > 1:
		pan.value -= event.relative.x / (picture.size.x * (picture.zoom - 1))

func take_picture() -> void:
	GameState.garden_photo = picture.snapshot()
	GameState.save_game()
	page("Снимок для стенда", "В общаге появится этот кадр.")
	show_picture(GameState.garden_photo)
	choice("Ещё дубль", camera)
	back("Готово")

func board() -> void:
	var shot := GameState.garden_photo
	var heading := Picture.caption(shot)
	var remark := "Староста аккуратно приколола снимок к стенду."
	if Picture.framed(shot, 443, 8):
		remark = "Исаев щурится. «Я на этот танец два года убил. Приблизь, что там у него в лапах?»"
	page(heading, remark)
	show_picture(shot)
	back()
