extends Node3D
## The Pump Station (job two). Restore pressure with the pipe puzzle to open
## the sump, beat the Sump Engine to open the control room, and deliver the
## medical crate to Marten. Dying restarts the zone at its entrance (solved
## puzzles and a beaten boss stay that way); a fight in progress starts over.

## Read by AudioManager on level load.
@export var music_track := &"station"
## Read by AudioManager on level load: the region's ambient bed.
@export var ambience := &"wind"
@export_file("*.dlg") var dialogue_file := "res://data/dialogue/station.dlg"

@onready var boss: Enemy = get_node_or_null("Enemies/SumpEngine")
@onready var boss_trigger: Area3D = $BossTrigger


func _ready() -> void:
	if GameState.is_flag_set(&"sump_fight") and not GameState.is_flag_set(&"sump_cleared"):
		GameState.set_flag(&"sump_fight", false)
	if GameState.is_flag_set(&"sump_cleared") and is_instance_valid(boss):
		boss.queue_free()
	if GameState.quest_stage(&"pressure_drop") == 1:
		GameState.set_quest_stage(&"pressure_drop", 2)
	if not GameState.is_flag_set(&"heard_station_arrive"):
		GameState.set_flag(&"heard_station_arrive")
		get_tree().create_timer(1.0).timeout.connect(Dialogue.play_ambient.bind(dialogue_file, "arrive"))
	boss_trigger.body_entered.connect(_on_boss_trigger)
	EventBus.flag_changed.connect(_on_flag_changed)
	EventBus.player_died.connect(_on_player_died)
	if is_instance_valid(boss):
		boss.defeated.connect(_on_boss_defeated)


func _on_flag_changed(flag: StringName, _value: Variant) -> void:
	if flag == &"station_pressure" and GameState.is_flag_set(flag):
		if GameState.quest_stage(&"pressure_drop") == 2:
			GameState.set_quest_stage(&"pressure_drop", 3)
		Dialogue.play_ambient(dialogue_file, "pressure")


func _on_boss_trigger(body: Node3D) -> void:
	if not body is Player or not is_instance_valid(boss) or boss.is_awake():
		return
	if not GameState.is_flag_set(&"station_pressure") or GameState.is_flag_set(&"sump_cleared"):
		return
	GameState.set_flag(&"sump_fight")
	AudioManager.play_music(&"boss", 0.6)
	boss.wake()


func _on_boss_defeated(_enemy: Enemy) -> void:
	GameState.set_flag(&"sump_cleared")
	AudioManager.play_music(&"station", 2.0)
	if GameState.quest_stage(&"pressure_drop") == 3:
		GameState.set_quest_stage(&"pressure_drop", 4)
	get_tree().create_timer(2.5).timeout.connect(Dialogue.play_ambient.bind(dialogue_file, "after_boss"))


func _on_player_died() -> void:
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		SceneLoader.change_level_to_file.call_deferred(scene_file_path, "arrival"))
