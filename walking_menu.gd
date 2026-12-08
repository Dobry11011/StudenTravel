extends CanvasLayer

const SETTINGS := preload("res://settings.tscn")

@onready var menu_button: Button = $MenuButton
@onready var backdrop: ColorRect = $Backdrop
@onready var menu_panel: CenterContainer = $Backdrop/Center
@onready var continue_button: Button = %ContinueButton


func _unhandled_input(event: InputEvent) -> void:
	if menu_panel.is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_resume()


func _exit_tree() -> void:
	if is_instance_valid(backdrop) and backdrop.visible:
		get_tree().paused = false


func _open() -> void:
	if get_tree().paused:
		return
	menu_button.hide()
	layer = 30
	backdrop.show()
	get_tree().paused = true
	continue_button.grab_focus()


func _resume() -> void:
	backdrop.hide()
	layer = 1
	get_tree().paused = false
	menu_button.show()
	menu_button.grab_focus()


func _open_settings() -> void:
	menu_panel.hide()
	var settings := SETTINGS.instantiate()
	settings.tree_exited.connect(_restore_panel, CONNECT_ONE_SHOT)
	backdrop.add_child(settings)


func _restore_panel() -> void:
	menu_panel.show()
	%SettingsButton.grab_focus()


func _exit_to_main_menu() -> void:
	GameState.save_game()
	_resume()
	get_tree().change_scene_to_file("res://main_menu.tscn")
