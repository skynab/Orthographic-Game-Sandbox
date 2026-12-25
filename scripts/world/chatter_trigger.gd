class_name ChatterTrigger
extends Area3D
## Plays an ambient conversation (radio now, crew chatter later) the first time
## the player or the Crawler drives into this area. If something else is already
## playing, it waits its turn.

@export_file("*.dlg") var dialogue_file := ""
@export var section := ""
## Set once it has played, so it never repeats (defaults to "heard_<section>").
@export var once_flag := &""
## Only while this flag is set (a job under way), if given.
@export var require_flag := &""

var _pending := false


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = Layers.PLAYER
	if once_flag == &"":
		once_flag = StringName("heard_" + section)
	body_entered.connect(_on_body_entered)


func _on_body_entered(_body: Node3D) -> void:
	if not GameState.is_flag_set(once_flag) and (require_flag == &"" or GameState.is_flag_set(require_flag)):
		_pending = true


func _process(_delta: float) -> void:
	if _pending and not Dialogue.is_ambient_playing() and not Dialogue.is_active:
		_pending = false
		GameState.set_flag(once_flag)
		Dialogue.play_ambient(dialogue_file, section)
