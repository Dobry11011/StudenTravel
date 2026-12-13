extends MenuButton

signal main_menu_requested

const MUSIC_LIBRARY_DIALOG := preload("res://music_library_dialog.gd")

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
	menu.id_pressed.connect(_on_playlist_pressed.bind(menu))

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
	var library_id: int = MusicPlayer.playlists.size() + 1
	var soundtrack: Dictionary[String, String] = MusicPlayer.soundtrack_tracks()
	if not soundtrack.is_empty():
		menu.add_item("Вся музыка игры…", library_id)
	var genre_id := library_id + 2
	for genre in MusicPlayer.SOUNDTRACK_PLAYLISTS:
		var titles: Array = MusicPlayer.SOUNDTRACK_PLAYLISTS[genre]
		if not titles.any(func(title: String) -> bool: return soundtrack.has(title)):
			continue
		menu.add_radio_check_item(genre + "…", genre_id)
		menu.set_item_metadata(menu.item_count - 1, genre)
		menu.set_item_checked(menu.item_count - 1, soundtrack.find_key(MusicPlayer.current_music_file) in titles)
		genre_id += 1
	menu.add_radio_check_item("Моя музыка…", library_id + 1)
	menu.set_item_checked(menu.item_count - 1, MusicPlayer.current_music_file in MusicPlayer.personal_tracks())
	menu.add_radio_check_item("Без музыки", 0)
	menu.set_item_checked(menu.item_count - 1, MusicPlayer.stream == null)


func _on_playlist_pressed(id: int, menu: PopupMenu) -> void:
	if id <= MusicPlayer.playlists.size():
		MusicPlayer.select_playlist(id)
		return
	var library := MUSIC_LIBRARY_DIALOG.new()
	var library_id: int = MusicPlayer.playlists.size() + 1
	library.show_soundtrack = id != library_id + 1
	if id > library_id + 1:
		library.soundtrack_playlist = menu.get_item_metadata(menu.get_item_index(id))
	add_child(library)
	library.popup_centered.call_deferred(MUSIC_LIBRARY_DIALOG.LIBRARY_SIZE)
