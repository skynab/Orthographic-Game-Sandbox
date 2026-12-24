extends Node3D
## Rust Pit (combat arena): bakes its navmesh at load, runs the WaveDirector,
## gives a med-kit per cleared wave, and restarts after death or (once every wave
## is cleared) when the player presses interact. Clearing it the first time
## delivers the Depot's package; every clear after that pays a small purse.

## Read by AudioManager on level load.
@export var music_track := &"combat"
## Read by AudioManager on level load: the region's ambient bed.
@export var ambience := &"wind"
@export var restart_delay := 1.5
## Scrap for clearing the pit again (the first clear is the Depot's delivery).
## A steady, repeatable source once the one-off rewards run out.
@export var rematch_purse := 20

@onready var director: WaveDirector = $WaveDirector


func _ready() -> void:
	EventBus.player_died.connect(_on_player_died)
	director.wave_cleared.connect(_on_wave_cleared)
	director.all_cleared.connect(_on_all_cleared)
	if GameState.quest_stage(&"north_road") == 1:
		GameState.set_quest_stage(&"north_road", 2)


func _process(_delta: float) -> void:
	if director.is_finished() and Input.is_action_just_pressed("interact") and not _player_has_focus():
		restart()


func _player_has_focus() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	return player != null and player.focused_interactable != null


func restart() -> void:
	SceneLoader.change_level_to_file.call_deferred(scene_file_path)


func _on_wave_cleared(_number: int) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.add_medkit(1)


## First clear: the package is delivered and the Depot pays. After that, each
## clear pays the pit's purse.
func _on_all_cleared() -> void:
	if GameState.is_flag_set(&"pit_cleared"):
		GameState.give_found_scrap(rematch_purse)
		EventBus.toast.emit("The pit's purse")
		return
	GameState.set_flag(&"pit_cleared")
	GameState.take_item(&"depot_package")
	GameState.give_scrap(60)
	GameState.complete_quest(&"north_road")
	GameState.start_quest(&"pressure_drop")
	Dialogue.play_ambient("res://data/dialogue/road.dlg", "delivered")


func _on_player_died() -> void:
	director.stop()
	get_tree().create_timer(restart_delay).timeout.connect(restart)
