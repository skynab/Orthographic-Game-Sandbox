extends Zone
## The Drowned Light: the lighthouse island in the Reach (Nell's job). Wreckers
## hold it: a gun at the door, a mortar behind the ruins. Turn both tide
## valves to drain the island and open the lighthouse door, then light the lamp
## (which also lights it on the Reach's map). Then tell Nell.


func _ready() -> void:
	super._ready()
	if GameState.quest_stage(&"drowned_light") == 0:
		GameState.set_quest_stage(&"drowned_light", 1)
	_update_stage()
	EventBus.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(flag: StringName, value: Variant) -> void:
	if not value:
		return
	if flag in [&"light_valve_w", &"light_valve_e"] and _valves_open():
		Dialogue.play_ambient(dialogue_file, "door_open")
	_update_stage()


func _valves_open() -> bool:
	return GameState.is_flag_set(&"light_valve_w") and GameState.is_flag_set(&"light_valve_e")


## Move the job along with what's been done here, even if it was done before
## Nell asked (the valves and the lamp work either way).
func _update_stage() -> void:
	var stage := GameState.quest_stage(&"drowned_light")
	if stage < 0 or GameState.is_quest_done(&"drowned_light"):
		return
	if GameState.is_flag_set(&"lamp_lit"):
		if stage < 3:
			GameState.set_quest_stage(&"drowned_light", 3)
	elif _valves_open() and stage < 2:
		GameState.set_quest_stage(&"drowned_light", 2)
