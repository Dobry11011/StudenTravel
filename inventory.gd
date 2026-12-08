extends CanvasLayer

const COIN := preload("res://textures/currency_coin.png")
# Области спрайтов без прозрачных полей.
const ICON_REGIONS := {
	"strength": Rect2(17, 4, 117, 354),
	"adrenaline": Rect2(9, 17, 135, 327),
}
const BATTLE_COMPONENT_SCENES := [
	"res://battle_cell.tscn",
	"res://battle_unit.tscn",
]

var open_button: Button
var root := Control.new()
var wallet: PanelContainer
var balance: Label
var overlay: ColorRect
var frame: TextureRect
var close_button: Button
var details: ScrollContainer
var description: Label
var slots: Array[Button] = []
var equipment_buttons: Dictionary[String, OptionButton] = {}
var character_stats: Label
var raccoon_portrait: TextureRect
var skin_slot: OptionButton
var displayed_counts: Dictionary[String, int] = {}
var quantity_font := SystemFont.new()
var paused_by_inventory := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(false)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.alignment = BoxContainer.ALIGNMENT_END
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	header.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	header.offset_left = -12
	header.offset_top = 12
	header.offset_right = -12
	header.offset_bottom = 56

	open_button = Button.new()
	open_button.text = "Инвентарь"
	open_button.custom_minimum_size.x = 180
	open_button.hide()
	header.add_child(open_button)
	open_button.pressed.connect(_open)

	wallet = PanelContainer.new()
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.09, 0.085, 0.105, 0.9)
	background.set_corner_radius_all(6)
	background.content_margin_left = 8
	background.content_margin_right = 10
	wallet.add_theme_stylebox_override("panel", background)
	header.add_child(wallet)

	var funds := HBoxContainer.new()
	funds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	funds.add_theme_constant_override("separation", 6)
	wallet.add_child(funds)

	var coin := TextureRect.new()
	coin.texture = COIN
	coin.custom_minimum_size = Vector2(32, 32)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	funds.add_child(coin)

	balance = Label.new()
	balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	funds.add_child(balance)
	GameState.money_changed.connect(_update_balance)
	_update_balance(GameState.money)

	get_tree().scene_changed.connect(_on_scene_changed)
	_on_scene_changed()


func _build_overlay() -> void:
	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.7)
	overlay.hide()
	root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var aspect := AspectRatioContainer.new()
	aspect.ratio = 1.78
	aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(aspect)
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aspect.offset_left = 12
	aspect.offset_top = 12
	aspect.offset_right = -12
	aspect.offset_bottom = -12

	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	aspect.add_child(layout)
	frame = TextureRect.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = 2.4
	frame.texture = load("res://textures/inventory.png")
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(frame)

	close_button = Button.new()
	close_button.flat = true
	close_button.tooltip_text = "Закрыть инвентарь"
	frame.add_child(close_button)
	_place(close_button, Rect2(1166, 53, 91, 79))
	close_button.pressed.connect(_close)

	details = ScrollContainer.new()
	details.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(details)
	_place(details, Rect2(75, 828, 1130, 122))

	description = Label.new()
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_override("font", ThemeDB.fallback_font)
	description.add_theme_font_size_override("font_size", 15)
	details.add_child(description)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	character_stats = Label.new()
	character_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	character_stats.add_theme_font_override("font", ThemeDB.fallback_font)
	character_stats.add_theme_font_size_override("font_size", 18)
	column.add_child(character_stats)
	var portraits := HBoxContainer.new()
	portraits.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(portraits)
	var portrait := TextureRect.new()
	portrait.texture = preload("res://textures/Player/Idle_Down/image-Photoroom (3)_57.png")
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait.size_flags_stretch_ratio = 1.4
	portraits.add_child(portrait)
	var gear := preload("res://equipment_visual.gd")
	portrait.add_child(gear.new(gear.View.PORTRAIT))
	raccoon_portrait = TextureRect.new()
	raccoon_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	raccoon_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	raccoon_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	raccoon_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portraits.add_child(raccoon_portrait)
	_add_equipment_slot("armor", column)
	_add_equipment_slot("weapon", column)
	var skin_label := Label.new()
	skin_label.text = "Скин енота"
	skin_label.add_theme_font_override("font", ThemeDB.fallback_font)
	column.add_child(skin_label)
	skin_slot = OptionButton.new()
	skin_slot.add_theme_font_override("font", ThemeDB.fallback_font)
	for id in GameState.RACCOON_SKINS:
		skin_slot.add_item(GameState.RACCOON_SKINS[id])
		skin_slot.set_item_metadata(skin_slot.item_count - 1, id)
	column.add_child(skin_slot)
	skin_slot.item_selected.connect(func(index: int) -> void:
		GameState.raccoon_skin = skin_slot.get_item_metadata(index)
		_refresh_skin()
		GameState.save_game()
	)

func _input(event: InputEvent) -> void:
	if overlay.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _on_scene_changed() -> void:
	_close()
	var tree := get_tree()
	var scene := tree.current_scene
	wallet.visible = (
		scene != null
		and scene.scene_file_path not in ["res://main_menu.tscn", "res://level 6 (bridge).tscn"]
		and not tree.has_group("battle_arena")
		and scene.scene_file_path not in BATTLE_COMPONENT_SCENES
	)
	open_button.visible = wallet.visible


func _update_balance(amount: int) -> void:
	balance.text = str(amount)


func _open() -> void:
	if overlay == null:
		_build_overlay()
	_refresh_skin()
	_update_character_stats()
	for slot in equipment_buttons:
		var ids: Array = GameState.EQUIPMENT[slot].keys()
		equipment_buttons[slot].select(ids.find(GameState.equipped.get(slot, "")) + 1)
	if displayed_counts != GameState.item_counts:
		for slot in slots:
			slot.hide()
			slot.queue_free()
		slots.clear()
		displayed_counts.assign(GameState.item_counts)
		for item_id in GameState.BATTLE_ITEMS:
			var count: int = displayed_counts[item_id]
			if count > 0:
				_add_slot(item_id, count, slots.size())
	description.text = "Выберите предмет или экипировку"
	details.scroll_vertical = 0

	open_button.hide()
	overlay.show()
	set_process_input(true)
	paused_by_inventory = not get_tree().paused
	get_tree().paused = true
	close_button.grab_focus()


func _close() -> void:
	if overlay == null or not overlay.visible:
		return
	overlay.hide()
	set_process_input(false)
	if paused_by_inventory:
		get_tree().paused = false
		paused_by_inventory = false
	open_button.show()
	open_button.grab_focus()


func _add_slot(item_id: String, count: int, index: int) -> void:
	var item: Dictionary = GameState.BATTLE_ITEMS[item_id]
	var slot := Button.new()
	slot.flat = true
	slot.icon = item.icon
	if ICON_REGIONS.has(item_id):
		var cropped_icon := AtlasTexture.new()
		cropped_icon.atlas = item.icon
		cropped_icon.region = ICON_REGIONS[item_id]
		cropped_icon.filter_clip = true
		slot.icon = cropped_icon
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.expand_icon = true
	slot.tooltip_text = item.name
	frame.add_child(slot)
	var columns := [75, 243, 412, 580, 750, 920]
	var rows := [162, 322, 483, 643]
	var row := floori(float(index) / columns.size())
	_place(slot, Rect2(columns[index % columns.size()], rows[row], 156, 151))
	slot.pressed.connect(func() -> void:
		description.text = "%s ×%d\n%s" % [item.name, count, item.description]
		details.scroll_vertical = 0
	)
	slots.append(slot)

	var quantity := Label.new()
	quantity.text = "×%d" % count
	quantity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quantity.add_theme_font_override("font", quantity_font)
	quantity.add_theme_font_size_override("font_size", 16)
	quantity.add_theme_color_override("font_outline_color", Color.BLACK)
	quantity.add_theme_constant_override("outline_size", 5)
	slot.add_child(quantity)
	quantity.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 5)


func _add_equipment_slot(slot: String, column: VBoxContainer) -> void:
	var label := Label.new()
	label.text = "Броня" if slot == "armor" else "Оружие"
	label.add_theme_font_override("font", ThemeDB.fallback_font)
	label.add_theme_font_size_override("font_size", 16)
	column.add_child(label)
	var button := OptionButton.new()
	button.fit_to_longest_item = false
	button.add_theme_constant_override("icon_max_width", 26)
	button.add_theme_font_override("font", ThemeDB.fallback_font)
	button.add_theme_font_size_override("font_size", 16)
	button.add_item("Пусто")
	for id in GameState.EQUIPMENT[slot]:
		var item: Dictionary = GameState.EQUIPMENT[slot][id]
		var index := button.item_count
		var title: String = item.get("name", "%s №%02d" % [label.text, index])
		var stats: String
		if slot == "armor":
			stats = "+%d HP, +%d к защите" % [item.hp, item.defense]
		else:
			stats = "+%d к атаке, шанс крита %d%%, урон ×%s" % [item.attack, item.crit_percent, str(item.crit_multiplier).replace(".", ",")]
		if item.has("set"):
			title += " · комплект %d" % item.set
			stats += "\nБонус пары: " + _set_bonus_text(item.set)
		button.add_icon_item(preload("res://equipment_visual.gd").item_icon(slot, item.sprite), title)
		button.get_popup().set_item_icon_max_width(index, 28)
		button.set_item_metadata(index, id)
		button.get_popup().set_item_tooltip(index, stats)
	column.add_child(button)
	equipment_buttons[slot] = button
	button.item_selected.connect(func(index: int) -> void:
		if index > 0:
			GameState.equip(slot, button.get_item_metadata(index))
			description.text = "%s · %s" % [button.get_item_text(index), button.get_popup().get_item_tooltip(index)]
		else:
			GameState.equip(slot, "")
			description.text = "%s · пусто" % label.text
		_update_character_stats()
		GameState.save_game()
	)


func _refresh_skin() -> void:
	skin_slot.select(GameState.RACCOON_SKINS.keys().find(GameState.raccoon_skin))
	raccoon_portrait.texture = GameState.raccoon_portrait_texture()
	raccoon_portrait.self_modulate = GameState.raccoon_tint()


func _update_character_stats() -> void:
	character_stats.text = "Макс. здоровье: %d\nАтака: %d\nЗащита: %d" % [
		GameState.hero_max_hp(), GameState.hero_attack(), GameState.hero_defense()
	]
	character_stats.text += "\nШанс крита: %d%%\nКрит. урон: ×%s" % [
		GameState.hero_crit_percent(), str(GameState.hero_crit_multiplier()).replace(".", ",")
	]
	var active_set := GameState.active_equipment_set()
	if active_set > 0:
		character_stats.text += "\nКомплект %d\n%s" % [active_set, _set_bonus_text(active_set)]


func _set_bonus_text(set_id: int) -> String:
	var bonus: Dictionary = GameState.SET_BONUSES[set_id]
	if bonus.has("hp"):
		return "+%d HP" % bonus.hp
	if bonus.has("defense"):
		return "+%d к защите" % bonus.defense
	if bonus.has("attack"):
		return "+%d к атаке" % bonus.attack
	return "+%d п. п. к шансу крита" % bonus.crit_percent


func _place(control: Control, bounds: Rect2) -> void:
	var texture_size := frame.texture.get_size()
	control.anchor_left = bounds.position.x / texture_size.x
	control.anchor_top = bounds.position.y / texture_size.y
	control.anchor_right = bounds.end.x / texture_size.x
	control.anchor_bottom = bounds.end.y / texture_size.y
