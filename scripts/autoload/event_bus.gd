extends Node
## Global signal hub. Systems emit here instead of holding references to each other.

@warning_ignore_start("unused_signal")

signal flag_changed(flag: StringName, value: Variant)
signal level_changed(level: Node)

signal player_died
signal player_respawned

signal dialog_started(dialogue_id: StringName)
signal dialog_ended(dialogue_id: StringName)

signal vehicle_entered
signal vehicle_exited

@warning_ignore_restore("unused_signal")
