extends Node3D
## A roadside ambush (reached from a road event): one wave of scrappers. Clear
## it for their stash; the parked Crawler takes you back to the exact spot on
## the road. Dying starts the ambush over.

## Read by AudioManager on level load.
@export var music_track := &"combat"
## Read by AudioManager on level load: the region's ambient bed.
@export var ambience := &"wind"
@export var loot := 25

@onready var director: WaveDirector = $WaveDirector


func _ready() -> void:
	director.all_cleared.connect(_on_cleared)
	EventBus.player_died.connect(func() -> void:
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			SceneLoader.change_level_to_file.call_deferred(scene_file_path, "arrival")))


func _on_cleared() -> void:
	GameState.give_found_scrap(loot)
	EventBus.toast.emit("Scrappers' stash")
