class_name Npc
extends StaticBody3D
## A character you can talk to. Turns toward you when you're close, barks a
## random line now and then, and starts its conversation when you interact.
## Body and head are tinted from `character`.

@export var character: CharacterData
@export_file("*.dlg") var dialogue_file := ""
## Section of the .dlg file to start from.
@export var start_title := "start"
@export var barks: PackedStringArray = []
@export var bark_range := 4.5
## Random wait between barks (seconds, min..max).
@export var bark_interval := Vector2(5.0, 9.0)
@export var turn_speed := 8.0
## Which way the NPC faces when nobody's around (0 = north / away from the camera,
## 180 = south / toward it).
@export var facing_degrees := 180.0
## Only present once this flag is set (empty = always)...
@export var appear_flag := &""
## ...and gone once this one is.
@export var leave_flag := &""

@onready var visual: Node3D = $Visual
@onready var interactable: Interactable = $Interactable

var _bark_timer := 0.0
var _home_yaw := 0.0


func _ready() -> void:
	add_to_group("npc")
	EventBus.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: _update_presence())
	_update_presence()
	interactable.interacted.connect(_on_interacted)
	interactable.enabled = not dialogue_file.is_empty()
	_home_yaw = deg_to_rad(facing_degrees)
	visual.rotation.y = _home_yaw
	_bark_timer = randf_range(1.0, 2.5)
	if character:
		var model := $Visual/Model as Humanoid
		model.coat_color = character.color
		model.skin_color = character.skin
		model.accent_color = character.accent.lightened(0.4)
		model.hat = character.hat
		model.hat_color = character.hat_color
		model.scarf = character.scarf
		model.backpack = character.backpack
		model.rebuild()


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var talking := Dialogue.is_active and Dialogue.partner == self
	var near := player != null and global_position.distance_to(player.global_position) < bark_range
	var yaw := _home_yaw
	if player and (talking or near):
		var to_player := player.global_position - global_position
		to_player.y = 0.0
		if to_player.length() > 0.1:
			yaw = Player.yaw_of(to_player.normalized())
	visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-turn_speed * delta))

	if barks.is_empty() or Dialogue.is_active:
		return
	_bark_timer -= delta
	if _bark_timer <= 0.0 and near:
		bark(barks[randi() % barks.size()])


func _update_presence() -> void:
	var present := (appear_flag == &"" or GameState.is_flag_set(appear_flag)) \
			and (leave_flag == &"" or not GameState.is_flag_set(leave_flag))
	visible = present
	process_mode = Node.PROCESS_MODE_INHERIT if present else Node.PROCESS_MODE_DISABLED
	# Deferred: this can run inside a physics callback (a trigger setting a flag).
	set_deferred(&"collision_layer", 1 if present else 0)
	$Interactable.set_deferred(&"monitorable", present)


func bark(text: String, duration: float = 2.6) -> void:
	EventBus.bark_requested.emit(self, text, duration)
	_bark_timer = randf_range(bark_interval.x, bark_interval.y)


func _on_interacted(_by: Node) -> void:
	Dialogue.start(dialogue_file, start_title, self)

