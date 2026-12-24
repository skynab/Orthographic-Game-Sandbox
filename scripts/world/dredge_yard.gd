extends Zone
## The Dredge Yard (Nell's second job in the Reach): a Wrecker camp, then a
## drained dock basin where the Dredger works. Walking into the basin wakes it
## and shuts the gate behind you; beating it opens the gate again for good.
## Dying restarts the zone (and the fight).

@onready var boss: Enemy = get_node_or_null("Enemies/Dredger")
@onready var boss_trigger: Area3D = $BossTrigger


func _ready() -> void:
	super._ready()
	if GameState.is_flag_set(&"dredger_fight") and not GameState.is_flag_set(&"dredger_cleared"):
		GameState.set_flag(&"dredger_fight", false)
	if GameState.is_flag_set(&"dredger_cleared") and is_instance_valid(boss):
		boss.queue_free()
	if GameState.quest_stage(&"dredger") == 0:
		GameState.set_quest_stage(&"dredger", 1)
	boss_trigger.body_entered.connect(_on_boss_trigger)
	if is_instance_valid(boss):
		boss.defeated.connect(_on_boss_defeated)


func _on_boss_trigger(body: Node3D) -> void:
	if not body is Player or not is_instance_valid(boss) or boss.is_awake():
		return
	if GameState.is_flag_set(&"dredger_cleared"):
		return
	GameState.set_flag(&"dredger_fight")
	AudioManager.play_music(&"boss", 0.6)
	boss.wake()
	get_tree().create_timer(1.6).timeout.connect(Dialogue.play_ambient.bind(dialogue_file, "dredger_wakes"))


func _on_boss_defeated(_enemy: Enemy) -> void:
	GameState.set_flag(&"dredger_cleared")
	AudioManager.play_music(music_track, 2.0)
	var stage := GameState.quest_stage(&"dredger")
	if stage >= 0 and stage < 2:
		GameState.set_quest_stage(&"dredger", 2)
	get_tree().create_timer(2.5).timeout.connect(Dialogue.play_ambient.bind(dialogue_file, "dredger_down"))
