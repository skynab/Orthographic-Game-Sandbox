extends Node
## Global signal hub. Systems emit here instead of holding references to each other.

@warning_ignore_start("unused_signal")

signal flag_changed(flag: StringName, value: Variant)
signal level_changed(level: Node)
## SceneLoader.travel() finished: faded back in at the new level.
signal arrived(level: Node)

## A short message for the HUD ("+25 scrap", "New job: ...").
signal toast(text: String)
signal quest_changed(quest: StringName, stage: int)
signal crew_changed
## Dialogue asked for the garage screen (see DialogueContext.open_garage).
signal garage_requested(return_section: String, page: String)
## The story's over (ending id: depot, towns, free_road); the epilogue follows.
signal game_ended(ending: StringName)

signal player_died
signal player_respawned

signal dialog_started(dialogue_id: StringName)
signal dialog_ended(dialogue_id: StringName)
## Floating text over `target` for `duration` seconds (shown by the BarkLayer).
signal bark_requested(target: Node3D, text: String, duration: float)

signal vehicle_entered
signal vehicle_exited

@warning_ignore_restore("unused_signal")
