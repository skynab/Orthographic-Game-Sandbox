extends Zone
## The Wrecker camp (Tobin's job, "Fresh Tracks"): Kettle's crew guard Tobin's
## stolen crates. Beat them all and the camp stays cleared; then Tobin's crates
## and the spotlight on its mast can be taken (side.dlg: camp_stash,
## camp_spotlight). Kettle's health bar shows once he's noticed you.

@onready var crew: Node3D = $Enemies
@onready var kettle: Enemy = $Enemies/Kettle


func _ready() -> void:
	super._ready()
	if GameState.is_flag_set(&"camp_cleared"):
		for member in crew.get_children():
			member.queue_free()
		return
	for member in crew.get_children():
		var enemy := member as Enemy
		if enemy:
			enemy.defeated.connect(_on_defeated)


func _process(_delta: float) -> void:
	if is_instance_valid(kettle) and not kettle.is_in_group("boss") and kettle.state_machine.current_name() != &"Idle":
		kettle.add_to_group("boss")


## Members still standing.
func standing() -> int:
	var count := 0
	for member in crew.get_children():
		var enemy := member as Enemy
		if enemy and not enemy.health.is_dead():
			count += 1
	return count


func _on_defeated(_enemy: Enemy) -> void:
	if standing() > 0 or GameState.is_flag_set(&"camp_cleared"):
		return
	GameState.set_flag(&"camp_cleared")
	AudioManager.play_music(music_track, 2.0)
	get_tree().create_timer(1.5).timeout.connect(Dialogue.play_ambient.bind(dialogue_file, "camp_cleared"))
