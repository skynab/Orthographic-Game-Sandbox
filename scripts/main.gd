extends Node
## Root of the game: owns the pixel viewport (world + camera) and the UI layer.
## Starts on the title screen; levels are swapped inside the viewport by
## SceneLoader. Closing the window saves first. F2 cycles test levels.

## Where a new game starts.
@export var start_level: PackedScene
## Skip the title screen and start a new game straight away (handy for tests).
@export var show_title := true
## Levels F2 cycles through (debug).
@export var debug_levels: Array[PackedScene] = []

@onready var title_menu: Control = $UI/TitleMenu
@onready var pause_menu: Control = $UI/PauseMenu
@onready var options_menu: Control = $UI/OptionsMenu

var _level_index := 0


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	title_menu.continue_requested.connect(continue_game)
	title_menu.new_game_requested.connect(new_game)
	title_menu.quit_requested.connect(quit_game)
	pause_menu.title_requested.connect(return_to_title)
	pause_menu.quit_requested.connect(quit_game)
	title_menu.options_requested.connect(_open_options.bind(title_menu))
	pause_menu.options_requested.connect(_open_options.bind(pause_menu))
	if show_title:
		_show_title()
	else:
		new_game()


func new_game() -> void:
	_hide_title()
	GameState.new_game()
	SceneLoader.change_level(start_level)
	_level_index = maxi(debug_levels.find(start_level), 0)


func continue_game() -> void:
	_hide_title()
	if SaveManager.load_game() != OK:
		new_game()


func return_to_title() -> void:
	SaveManager.save_game()
	SceneLoader.unload_level()
	_show_title()


func quit_game() -> void:
	SaveManager.save_game()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("debug_next_level") and not debug_levels.is_empty():
		if title_menu.visible:
			_hide_title()
			GameState.new_game()
		_level_index = (_level_index + 1) % debug_levels.size()
		SceneLoader.change_level.call_deferred(debug_levels[_level_index])


func _open_options(from: Control) -> void:
	from.set_active(false)
	options_menu.open()
	await options_menu.closed
	from.set_active(true)


func _show_title() -> void:
	get_tree().paused = false
	AudioManager.play_music(&"hub")
	pause_menu.enabled = false
	title_menu.open()


func _hide_title() -> void:
	title_menu.close()
	pause_menu.enabled = true
