extends Node
## Temporary: screenshots of the damage stages.

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
const OUT := "C:/Users/Candace/AppData/Local/Temp/claude/s/202674250808/scratchpad/"
@onready var main: Node = $Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _arrive(path: String) -> void:
	while SceneLoader.is_traveling or SceneLoader.current_level == null or SceneLoader.current_level.scene_file_path != path:
		await _frames(1)
	await _frames(10)
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events:
		events.distance_left = 1e9


func _shot(name: String) -> void:
	await _frames(70)
	get_viewport().get_texture().get_image().save_png(OUT + name + ".png")


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel", "heard_low_hull"]:
		GameState.set_flag(StringName(flag))
	SceneLoader.current_level.get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(OVERWORLD)
	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	crawler.arrive_at(Transform3D(Basis(Vector3.UP, deg_to_rad(215)), Vector3(-150, 0, 30)))
	for f in [[0.7, "damage_scuffed"], [0.45, "damage_battered"], [0.2, "damage_wrecked"]]:
		GameState.crawler_hull = GameState.crawler_max_hull * f[0]
		await _shot(f[1])
	get_tree().quit()
