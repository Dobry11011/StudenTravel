extends CanvasLayer

const Dance := preload("res://quests/dance_game.gd")
const Dialogue := preload("res://dialogues/campus_dialogues.gd")

@onready var title: Label = $Shade/Card/Content/Title
@onready var speech: Label = $Shade/Card/Content/Speech
@onready var activity: VBoxContainer = $Shade/Card/Content/Activity
@onready var actions: HFlowContainer = $Shade/Card/Content/Actions
@onready var dialogue_frame: TextureRect = $Shade/Dialogue/Frame
var portraits: Dictionary[String, Texture2D] = {}
var portrait_flips: Dictionary[String, bool] = {}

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
		portrait.self_modulate = Color(1.6, 1.55, 1.5) if speaker in ["Лена со скамейки", "Газетчик", "Исаев", "Первокурсник"] else Color.WHITE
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
	var lines: Array = Dialogue.lines_for(person)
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
		"isaev", "stage": dance_offer()
		"freshman": talk("Первокурсник")
		"kitchen": kitchen()

func lab_student() -> void:
	page("Лаба за прошлый год", "", "Даня")
	match GameState.lab_stage:
		"":
			speech.text = "Студент рвётся на пару. «У кого есть лабы за прошлый год? Тетрадь с лиловой обложкой. Последний раз видел её в сквере»."
			choice("Поищу", advance_lab.bind("asked"))
		"asked":
			speech.text = "«В сквере, у южной лестницы. Если найдёшь тетрадь, я буду на улице у универа»."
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
	var found := "Енот вытянул тетрадь из-под края урны." if GameState.has_raccoon_companion() else "Под краем урны ты находишь тетрадь."
	page("Лиловая тетрадь", found + " Между страницами — решения и замечания препода красной ручкой.")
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

const ISAEV_GREETINGS := {
	"res://Level 0.tscn": "Исаев: «Привет! Я Исаев. После пар учу ребят танцевать тиктоник. Давай покажу три движения, а ты попробуешь повторить?»",
	"res://corridor 1.tscn": "Ты: «Исаев?! Как ты вышел раньше меня?»\nИсаев: «Ты шёл, а я танцевал. Попробуешь?»",
	"res://corridor 2.tscn": "Ты: «Опять ты?! Я же только что прошёл мимо тебя!»\nИсаев: «А я знаю короткий путь. Два шага вбок и прыжок. Показать?»",
	"res://level_1.tscn": "Ты: «Исаев, ты как в холле оказался? Я всю лестницу пробежал!»\nИсаев: «А я на лифте. Силы для танца берегу. Станцуем?»",
	"res://Level 2 (street).tscn": "Ты: «Исаев?! Ты как успел ещё и на скамейке устроиться?»\nИсаев: «Пока ты спускался, я уже передохнул. Давай разомнёмся!»",
	"res://level 4 (public_garden).tscn": "Ты: «Исаев, и ты здесь?! Как ты добрался до сквера раньше меня?»\nИсаев: «Срезал через двор. Мы тут к студвесне готовимся. Вставай рядом!»",
	"res://night_street.tscn": "Ты: «Исаев?! Ты как сюда ночью забрался?»\nИсаев: «За хлебом вышел. Смотри, сколько тут места для танцев!»",
	"res://level 9 (hostel).tscn": "Ты: «Исаев?! Как ты успел добраться до общаги раньше меня?»\nИсаев: «Подвезли ребята с репетиции. Давай покажем, что умеем!»",
}

func dance_offer() -> void:
	var location := get_tree().current_scene.scene_file_path
	page("Исаев", ISAEV_GREETINGS[location], "Исаев")
	choice("Станцевать", dance.bind(false))
	if location == "res://level 9 (hostel).tscn" and not GameState.dance_steps.is_empty():
		choice("Повторить прошлый танец", dance.bind(true))
	choice("Про тиктоник", talk.bind("Исаев", dance_offer))
	back("Попрощаться")

func dance(encore: bool) -> void:
	page("Танцпол общаги" if encore else "Репетиция Исаева", "")
	var game := Dance.new()
	activity.add_child(game)
	game.begin(encore)
	choice("Заново", dance.bind(false))
	back("Закончить")
