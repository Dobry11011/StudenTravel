extends MenuButton

signal main_menu_requested

@export var include_main_menu := false
@export var playlists_only := false

func _ready() -> void:
	var menu := get_popup()
	if not playlists_only:
		var submenu := PopupMenu.new()
		menu.add_submenu_node_item("Плейлисты", submenu)
		if include_main_menu:
			menu.add_item("В главное меню", 1)
			menu.id_pressed.connect(_on_menu_pressed)
		menu = submenu
	menu.about_to_popup.connect(_populate.bind(menu))
	menu.id_pressed.connect(MusicPlayer.select_playlist)

func _on_menu_pressed(id: int) -> void:
	if id == 1:
		main_menu_requested.emit()

func _populate(menu: PopupMenu) -> void:
	menu.clear()
	for i in MusicPlayer.playlists.size():
		var playlist := MusicPlayer.playlists[i]
		if playlist == null:
			continue
		var title := playlist.resource_name
		if title.is_empty():
			title = "Плейлист %d" % (i + 1)
		menu.add_radio_check_item(title, i + 1)
		menu.set_item_checked(menu.item_count - 1, MusicPlayer.stream == playlist)
	if menu.item_count == 0:
		menu.add_item("Плейлистов пока нет")
		menu.set_item_disabled(0, true)
	else:
		menu.add_radio_check_item("Без музыки", 0)
		menu.set_item_checked(menu.item_count - 1, MusicPlayer.stream == null)
