extends Node3D
## Rust Pit (combat arena): bakes its navmesh at load, runs the WaveDirector,
## gives a med-kit per cleared wave, and restarts after death or (once every wave
## is cleared) when the player presses interact. Clearing it the first time
## delivers the Depot's package.

## Read by AudioManager on level load.
@export var music_track := &"combat"
@export var restart_delay := 1.5

@onready var nav_region: NavigationRegion3D = $NavigationRegion3D
@onready var director: WaveDirector = $WaveDirector


func _ready() -> void:
	EventBus.player_died.connect(_on_player_died)
	director.wave_cleared.connect(_on_wave_cleared)
	director.all_cleared.connect(_on_all_cleared)
	if GameState.quest_stage(&"north_road") == 1:
		GameState.set_quest_stage(&"north_road", 2)
	_bake_navigation.call_deferred()


## Bake from the CSG shapes' collision faces (CPU-side data). The built-in
## parser reads their render meshes back from the GPU, which is slow and warns.
## Hand-built levels should bake their navmesh in the editor instead.
func _bake_navigation() -> void:
	# CSG shapes build their geometry deferred; give them a frame first.
	await get_tree().process_frame
	if not is_inside_tree():
		return  # The level was swapped out during that frame.
	var source := NavigationMeshSourceGeometryData3D.new()
	_collect_csg_faces(nav_region, source)
	var baked := nav_region.navigation_mesh.duplicate() as NavigationMesh
	NavigationServer3D.bake_from_source_geometry_data(baked, source)
	nav_region.navigation_mesh = baked


func _collect_csg_faces(node: Node, source: NavigationMeshSourceGeometryData3D) -> void:
	for child in node.get_children():
		var csg := child as CSGShape3D
		if csg and csg.is_root_shape() and csg.use_collision:
			var shape := csg.bake_collision_shape()
			if shape:
				source.add_faces(shape.get_faces(), csg.global_transform)
		_collect_csg_faces(child, source)


func _process(_delta: float) -> void:
	if director.is_finished() and Input.is_action_just_pressed("interact") and not _player_has_focus():
		restart()


func _player_has_focus() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	return player != null and player.focused_interactable != null


func restart() -> void:
	SceneLoader.change_level_to_file.call_deferred(scene_file_path)


func _on_wave_cleared(_number: int) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.add_medkit(1)


## First clear: the package is delivered and the Depot pays.
func _on_all_cleared() -> void:
	if GameState.is_flag_set(&"pit_cleared"):
		return
	GameState.set_flag(&"pit_cleared")
	GameState.take_item(&"depot_package")
	GameState.give_scrap(60)
	GameState.complete_quest(&"north_road")
	Dialogue.play_ambient("res://data/dialogue/road.dlg", "delivered")


func _on_player_died() -> void:
	director.stop()
	get_tree().create_timer(restart_delay).timeout.connect(restart)
