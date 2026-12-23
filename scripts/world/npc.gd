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

@onready var visual: Node3D = $Visual
@onready var interactable: Interactable = $Interactable

var _bark_timer := 0.0
var _home_yaw := 0.0


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	interactable.enabled = not dialogue_file.is_empty()
	_home_yaw = deg_to_rad(facing_degrees)
	visual.rotation.y = _home_yaw
	_bark_timer = randf_range(1.0, 2.5)
	if character:
		_tint($Visual/Body, character.color)
		_tint($Visual/Head, character.skin)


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


func bark(text: String, duration: float = 2.6) -> void:
	EventBus.bark_requested.emit(self, text, duration)
	_bark_timer = randf_range(bark_interval.x, bark_interval.y)


func _on_interacted(_player: Player) -> void:
	Dialogue.start(dialogue_file, start_title, self)


## Give this mesh its own copy of its material with a new albedo colour.
func _tint(mesh: MeshInstance3D, color: Color) -> void:
	var source := mesh.get_active_material(0)
	if source is ShaderMaterial:
		var copy := source.duplicate() as ShaderMaterial
		copy.set_shader_parameter(&"albedo", color)
		mesh.material_override = copy
