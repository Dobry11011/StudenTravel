extends CanvasLayer

const ErrandDialogue := preload("res://quests/errand_dialogue.gd")
const Dance := preload("res://quests/dance_game.gd")
const Dialogue := preload("res://dialogues/campus_dialogues.gd")

@onready var errand_dialogue := ErrandDialogue.new(self)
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
	if person == "Газетчик" and GameState.errands.paper in ["read", "collect"]:
		choice("О завтрашней газете", errand_dialogue.editor)
	if question == "" and GameState.errands.paper == "reporter" and person in ["Первокурсник", "Даня", "Исаев", "Лена со скамейки"]:
		speech.text = "«О, это же тот самый парень из газеты! Ты всё-таки живой?»\n" + speech.text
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
		"vendor": errand_dialogue.vendor()
		"bell": errand_dialogue.play()
		"student": lab_student()
		"isaev": dance_offer()
		"freshman": talk("Первокурсник")

func lab_student() -> void:
	page("Лаба за прошлый год", "", "Даня")
	match GameState.lab_stage:
		"":
			speech.text = "Студент рвётся на пару. «У кого есть лабы за прошлый год? Тетрадь с лиловой обложкой. Последний раз видел её в сквере»."
			choice("Поищу", advance_lab.bind("asked"))
		"asked":
			speech.text = "«В сквере, у южной лестницы. Если найдёшь тетрадь, я буду на улице у универа»."
		"found":
			speech.text = "«Лиловая обложка! Это та самая лаба?»" + lab_hint()
			choice("Отдать тетрадь", advance_lab.bind("returned"))
			choice("Оставить шпаргалку", keep_notebook)
		"returned":
			speech.text = "«Спасибо за тетрадь! Теперь я точно успею на пару»."
		"kept":
			speech.text = "Студент листает пустую тетрадь. «Ладно, попробую сам»."
	choice("Спросить о лабе", talk.bind("Даня", lab_student))
	back()

const Gear := preload("res://equipment_visual.gd")
const Art := preload("res://quests/reward_art.gd")
const COIN := preload("res://textures/currency_coin.png")

func reward_card(name_text: String, details: String, icon: Texture2D, message: String, heading := "Квест выполнен!") -> void:
	page(heading, message)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	activity.add_child(row)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(88, 88)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.texture = icon
	row.add_child(picture)
	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	var caption := Label.new()
	caption.text = name_text
	caption.add_theme_font_size_override("font_size", 20)
	caption.add_theme_color_override("font_color", Color("#7debd1"))
	info.add_child(caption)
	var stats := Label.new()
	stats.text = details
	stats.add_theme_font_size_override("font_size", 15)
	info.add_child(stats)
	row.modulate.a = 0
	create_tween().tween_property(row, "modulate:a", 1.0, 0.22)

func advance_lab(stage: String) -> void:
	var new_hoodie := not GameState.is_equipment_unlocked("armor", GameState.LAB_REWARD)
	if not GameState.set_lab_stage(stage):
		return
	if stage == "returned":
		if new_hoodie:
			reward_card("Худи ОмГТУ  ·  +30 монет", "+16 HP   ·   +2 к защите", Gear.item_icon("armor", 3),
				"Даня: «Брат, ты мне сессию спас! Забирай худи, мне на посвящении два выдали. И вот, на обед держи!»")
		else:
			reward_card("+30 монет", "Худи ОмГТУ уже в инвентаре", COIN, "Даня: «Брат, ты мне сессию спас! Вот, на обед держи!»")
		back("Спасибо!")
	else:
		lab_student()

func lab_notebook(guided: bool) -> void:
	if not GameState.set_lab_stage("found", guided):
		return
	if guided and GameState.has_raccoon_companion():
		reward_card("+15 монет", "За помощь енота", COIN,
			"Енот вытащил тетрадь, а заодно каким-то образом нашёл мелочь. Вот это деловой подход!", "Лиловая тетрадь")
	else:
		page("Лиловая тетрадь", "Под краем урны ты находишь тетрадь. Между страницами — решения и замечания препода красной ручкой.")
	speech.text += lab_hint()
	choice("Отнести студенту", queue_free)
	choice("Оставить шпаргалку", keep_notebook)

func lab_hint() -> String:
	var reward := "30 монет" if GameState.is_equipment_unlocked("armor", GameState.LAB_REWARD) else "худи ОмГТУ и 30 монет"
	return "\nВернуть Дане — %s. Оставить себе — +10 п. п. к шансу крита. Выбор окончательный." % reward

func keep_notebook() -> void:
	if GameState.set_lab_stage("kept"):
		reward_card("Шпаргалка отличника", "+10 п. п. к шансу крита · действует постоянно", Art.notebook(),
			"Чужая лабораторная — собственные знания. Теперь ты знаешь слабые места противника.")
		back("В карман!")

const ISAEV_GREETINGS := {
	"res://Level 0.tscn": "Исаев: «Привет! Я Исаев. После пар учу ребят танцевать тиктоник. Давай покажу три движения, а ты попробуешь повторить?»",
	"res://corridor 1.tscn": "Ты: «Исаев?! Как ты вышел раньше меня?»\nИсаев: «Ты шёл, а я танцевал. Попробуешь?»",
	"res://corridor 2.tscn": "Ты: «Опять ты?! Я же только что прошёл мимо тебя!»\nИсаев: «А я знаю короткий путь. Два шага вбок и прыжок. Показать?»",
	"res://level_1.tscn": "Ты: «Исаев, ты как в холле оказался? Я всю лестницу пробежал!»\nИсаев: «А я на лифте. Силы для танца берегу. Станцуем?»",
	"res://Level 2 (street).tscn": "Ты: «Исаев?! Ты как успел ещё и на скамейке устроиться?»\nИсаев: «Пока ты спускался, я уже передохнул. Давай разомнёмся!»",
	"res://level 4 (public_garden).tscn": "Ты: «Исаев, и ты здесь?! Как ты добрался до сквера раньше меня?»\nИсаев: «Срезал через двор. Мы тут к студвесне готовимся. Вставай рядом!»",
	"res://night_street.tscn": "Ты: «Исаев?! Ты как сюда ночью забрался?»\nИсаев: «За хлебом вышел. Смотри, сколько тут места для танцев!»",
}

func dance_offer() -> void:
	var location := get_tree().current_scene.scene_file_path
	page("Исаев", ISAEV_GREETINGS[location], "Исаев")
	choice("Станцевать", dance)
	choice("Про тиктоник", talk.bind("Исаев", dance_offer))
	back("Попрощаться")

func dance() -> void:
	page("Репетиция Исаева", "Успешные танцы · %d/%d" % [GameState.dance_wins, GameState.DANCE_GOAL])
	var game := Dance.new()
	activity.add_child(game)
	game.rewarded.connect(dance_reward)
	game.begin()
	choice("Заново", dance)
	back("Закончить")

func dance_reward(id: String) -> void:
	match id:
		"coins":
			reward_card("+35 монет", "Первый успешный танец · 1/3", COIN,
				"Исаев: «Один в один! Ещё два таких танца, и олимпийка твоя!»")
		GameState.DANCE_REWARD:
			reward_card("Олимпийка Исаева", "+15 HP   ·   +3 к защите   ·   +5 п. п. к шансу крита", Gear.item_icon("armor", 9),
				"Исаев: «Всё, ты официально в составе сборной Политеха по тиктонику. Держи олимпийку, заслужил!»")
		"disco":
			reward_card("Дискотечный енот", "Новый скин доступен в инвентаре", Art.disco_portrait(),
				"Енот повторяет твой шаг. Исаев: «Так даже лучше!»", "Секретная награда!")
	choice("Ещё раз", dance)
	back("Закончить")
