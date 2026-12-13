extends RefCounted

const Art := preload("res://quests/errand_art.gd")
const Gear := preload("res://equipment_visual.gd")
const COIN := preload("res://textures/currency_coin.png")
var panel
var q := GameState.errands

func _init(host: CanvasLayer) -> void:
	panel = host

func vendor() -> void:
	panel.page("Газета завтрашнего дня", "Продавец: «Слушай, а это случайно не ты? Газета вообще-то завтрашняя…»\n\nНа первой полосе твоё фото. Под ним крупно написано «Студент, который так и не дошёл до общаги».\n\n«В смысле не дошёл?! Я ещё иду!»")
	if q.paper == "":
		panel.choice("Взять газету", begin_paper)
	elif q.paper in q.PRESS:
		panel.speech.text = "Продавец: «Держи свежий выпуск! Сегодня в нём только вчерашние новости. Так спокойнее»."
	elif q.paper == "read":
		panel.speech.text += "\nПродавец: «Газетчик обычно сидит у фонтана в сквере»."
	else:
		panel.speech.text = "Продавец: «Ты уже снял все три газеты у универа? Отнеси их Газетчику в сквер»."
	panel.back("Уйти")

func begin_paper() -> void:
	if q.paper != "": return
	q.paper = "read"
	GameState.save_game()
	panel.page("Газета получена", "Найди Газетчика на скамейке справа от фонтана в сквере.")
	panel.back()

func editor() -> void:
	if q.ready_for_reward(true):
		rewards(true)
		return
	panel.page("Газета завтрашнего дня", "Газетчик: «Ой. Я перепутал подписи. Тут должен быть парень, который поступил в другой город! Три копии уже висят у универа. Снимешь их, пока никто не прочитал?»", "Газетчик")
	if q.paper == "read":
		panel.choice("Где искать?", begin_posters)
	else:
		poster_hint()
	panel.back()

func begin_posters() -> void:
	if q.paper != "read": return
	q.paper = "collect"
	GameState.save_game()
	poster_hint()

func poster_hint() -> void:
	panel.page("Улица · снято %d/3" % q.posters.size(), "Проверь обе доски объявлений и стену у лестницы университета. Потом принеси все три листа Газетчику в сквер.")
	panel.back()

func garage(replay: Callable) -> void:
	panel.page("Гаражи · мастерская № 28", "Механик: «Знаешь, чем отличается мой велосипед от обычного? Обычный может ездить».\n\n«А твой?»\n\n«Мой пока создаёт атмосферу. Пока я искал насос, пропали звонок и колесо!»")
	if q.bike == "":
		panel.choice("Помочь Механику", begin_bike)
	elif q.ready_for_reward(false):
		panel.speech.text = "Механик: «Насос, звонок, колесо… Всё на месте! Выбирай, чем отблагодарить»."
		panel.choice("Отдать детали", rewards.bind(false))
	elif q.bike == "collect":
		panel.speech.text = "Механик: «Уже %d из 3! Остальное ищи в любом порядке. Я записал места в твой журнал»." % q.parts.size()
	else:
		panel.speech.text = "Механик: «Ну как, велик ещё на ходу?»" if q.bike == "bike" else "Механик: «Вчера доехал до магазина. Понял, что забыл купить замок. Теперь иду туда пешком»."
	panel.choice("Повторить бой", replay)
	panel.back("На карту")

func begin_bike() -> void:
	if q.bike != "" or GameState.GARAGES_LEVEL not in GameState.completed_levels: return
	q.bike = "collect"
	GameState.save_game()
	panel.page("Легендарный велосипед", "Насос ищи под скамейкой у фонтана в сквере. Звонок у студента на улице справа от входа в университет. Колесо укатилось на мост — поймай его и доберись до финиша.\n\nВозвращайся в Гаражи, когда соберёшь всё.")
	panel.back("На карту")

func rewards(press: bool) -> void:
	if press:
		panel.page("Газета завтрашнего дня", "Газетчик: «Я могу всё перепечатать, выплатить компенсацию… Или оставим заголовок? Тебя уже весь курс знает!»\n\nЖилетка даёт +18 HP, +3 к защите и +10% монет из урн. Выбери одну награду.")
		panel.choice("Исправить · жилетка и 50 монет", claim.bind(true, "vest"))
		panel.choice("Компенсация · 120 монет", claim.bind(true, "cash"))
		panel.choice("Стать легендой · скин енота", claim.bind(true, "reporter"))
	else:
		panel.page("Легендарный велосипед", "Механик: «Велосипед снова на ходу! Забирай его, куртку или деньги».\n\nВелосипед ускоряет ходьбу на 25%. Куртка даёт +25 HP и +4 к защите. Выбери одну награду.")
		panel.choice("Велосипед", claim.bind(false, "bike"))
		panel.choice("Куртка механика", claim.bind(false, "coat"))
		panel.choice("150 монет", claim.bind(false, "cash"))
	panel.back("Решу позже")

func claim(press: bool, key: String) -> void:
	if not GameState.claim_errand(press, key): return
	var title: String = q.PRESS[key] if press else q.GARAGE[key]
	var icon: Texture2D = COIN
	var details := "Монеты зачислены"
	var line := "Газетчик: «Договорились. И давай без интервью до следующего выпуска!»" if press else "Механик: «Спасибо! Я уж думал, он так навсегда и останется велотренажёром»."
	match key:
		"vest", "coat":
			icon = Gear.item_icon("armor", GameState.EQUIPMENT.armor[key].sprite)
			details = "+18 HP · +3 к защите · +10% монет из урн" if press else "+25 HP · +4 к защите"
			if press: title += " и 50 монет"
		"reporter":
			icon = Art.pet_icon(key)
			details = "Выбери скин в инвентаре"
			line = "Заголовок остаётся. Теперь у местной легенды есть личный фотограф!"
		"bike":
			icon = Art.symbol("bike")
			details = "+25% к скорости на прогулках · уже действует"
	panel.reward_card(title, details, icon, line)
	if not press and q.with_pet:
		panel.choice("А еноту?", helmet)
	else:
		panel.back("Спасибо!")

func helmet() -> void:
	panel.reward_card("Енот-велосипедист", "Выбери скин в инвентаре", Art.pet_icon("cyclist"), "Механик: «А этому мелкому каску надень. Я видел, как он дорогу переходит»", "Секретная награда!")
	panel.back("Спасибо!")

const HANDS := ["Камень", "Ножницы", "Бумага"]

func play(result := "") -> void:
	panel.page("Камень, ножницы, бумага", result + "Студент: «Звонок отдам, если обыграешь меня. До первой победы!»")
	for i in HANDS.size():
		panel.choice(HANDS[i], round_result.bind(i))
	panel.back("Позже")

func round_result(hand: int) -> void:
	var opponent := randi_range(0, 2)
	var outcome := "Ты — %s. Студент — %s. " % [HANDS[hand].to_lower(), HANDS[opponent].to_lower()]
	if (hand + 1) % 3 == opponent:
		if GameState.collect_errand("bell"):
			panel.reward_card("Звонок", "Детали · %d/3" % q.parts.size(), Art.symbol("bell"), outcome + "Победа! Студент отдаёт звонок.", "Легендарный велосипед")
			panel.back()
	else:
		play(outcome + ("Ничья!\n" if hand == opponent else "Ты проиграл. Ещё раз?\n"))
