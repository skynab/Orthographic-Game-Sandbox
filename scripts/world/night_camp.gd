class_name NightCamp
extends Zone
## A night camp off the road. After dark, stop the Crawler anywhere and it
## offers "Make camp for the night" (Crawler.can_make_camp()); begin() brings
## you here, and the parked Crawler drives you back to the same spot.
##
## The crew stand round the fire and talk from camp.dlg ("camp_<id>"): each
## has fireside stories they don't tell by day, one new one per night you
## camp (the flag "camps_made" counts the nights). The bedroll sleeps you
## until dawn: full health, and with Juno aboard she patches the hull by
## firelight. Then it's back on the road at sunrise.
## The way back is kept in the flag "camp_return" too, so a save made here
## still drives back to the right place.

const SCENE := "res://scenes/world/zones/night_camp.tscn"
const NPC_SCENE := preload("res://scenes/npcs/npc.tscn")
const DIALOGUE := "res://data/dialogue/camp.dlg"
## Where the crew stand round the fire.
const SEATS := [Vector3(-2.2, 0, 0.5), Vector3(2.2, 0, 0.6), Vector3(0.5, 0, -2.3), Vector3(-1.6, 0, -1.8)]
const BARKS := {
	&"juno": ["Pass the kettle.", "Hear that? Just the engine cooling.", "Warm hands, cold feet."],
	&"sable": ["I'll keep an eye out.", "Fire's too bright. Fine. Leave it.", "Something's moving out there. Probably nothing."],
	&"marten": ["Better than sleeping in the truck.", "Ilse'd tell me to go to bed.", "Stars are out."],
}
## Sleeping wakes you at this hour.
const DAWN := 6.5
## With Juno in the crew, she works on the hull overnight: this share of a full hull.
const NIGHT_REPAIR := 0.25
const GRASS := Color(0.32, 0.54, 0.27)
const MUD := Color(0.4, 0.34, 0.26)

@onready var fire_light: OmniLight3D = $Fire/Light
@onready var flames: Node3D = $Fire/Flames
@onready var ground: CSGBox3D = $NavigationRegion3D/Ground

## crew id -> their Npc by the fire
var crew_npcs: Dictionary = {}

var _clock := 0.0


## Make camp where `crawler` stands: remember the way back, count the night, go.
static func begin(crawler: Crawler) -> void:
	var map := SceneLoader.current_level.scene_file_path
	var at := crawler.global_position
	SceneLoader.return_point = Transform3D(Basis(Vector3.UP, crawler.heading), at)
	SceneLoader.return_scene = map
	GameState.set_flag(&"camp_return", [map, at.x, at.y, at.z, crawler.heading])
	GameState.set_flag(&"camps_made", int(GameState.get_flag(&"camps_made", 0)) + 1)
	SceneLoader.travel(SCENE, "arrival")


func _ready() -> void:
	super._ready()
	_restore_way_back()
	(ground.material as ShaderMaterial).set_shader_parameter(&"albedo", MUD if "reach" in SceneLoader.return_scene else GRASS)
	_seat_crew()
	EventBus.dialog_ended.connect(_on_dialog_ended)
	get_tree().create_timer(1.0).timeout.connect(_arrival_line)


func _process(delta: float) -> void:
	# The fire flickers.
	_clock += delta
	var flicker := 0.85 + sin(_clock * 11.0) * 0.08 + sin(_clock * 23.0 + 1.3) * 0.05 + randf_range(-0.04, 0.04)
	fire_light.light_energy = 2.2 * flicker
	for i in flames.get_child_count():
		var flame := flames.get_child(i) as Node3D
		flame.scale.y = 0.8 + 0.35 * absf(sin(_clock * (7.0 + i * 2.3) + i))
		flame.rotation.y += delta * (0.6 + i * 0.2)


## Who's sitting at the fire now (for tests).
func crew_at_fire() -> Array:
	return crew_npcs.keys()


func _restore_way_back() -> void:
	if SceneLoader.return_point != null:
		return
	var saved: Variant = GameState.get_flag(&"camp_return", null)
	if saved is Array and (saved as Array).size() == 5:
		SceneLoader.return_scene = str(saved[0])
		SceneLoader.return_point = Transform3D(Basis(Vector3.UP, float(saved[4])), Vector3(float(saved[1]), float(saved[2]), float(saved[3])))


func _seat_crew() -> void:
	var fire := ($Fire as Node3D).global_position
	var seat := 0
	for id: StringName in GameState.crew:
		var data := Dialogue.character(String(id))
		if data == null or seat >= SEATS.size():
			continue
		var npc := NPC_SCENE.instantiate() as Npc
		npc.name = "Camp_" + String(id)
		npc.character = data
		npc.dialogue_file = DIALOGUE
		npc.start_title = "camp_" + String(id)
		npc.barks = PackedStringArray(BARKS.get(id, []))
		npc.position = SEATS[seat]
		var to_fire: Vector3 = fire - npc.position
		to_fire.y = 0.0
		npc.facing_degrees = rad_to_deg(Player.yaw_of(to_fire.normalized()))
		add_child(npc)
		crew_npcs[id] = npc
		seat += 1


func _arrival_line() -> void:
	if is_inside_tree() and not Dialogue.is_active:
		Dialogue.play_ambient(DIALOGUE, "camp_arrive")


func _on_dialog_ended(_id: StringName) -> void:
	if GameState.is_flag_set(&"sleep_pending"):
		GameState.set_flag(&"sleep_pending", false)
		sleep()


## Sleep until dawn, then drive on from where you stopped.
func sleep() -> void:
	if GameState.clock_hours >= DAWN:
		GameState.day += 1
	GameState.clock_hours = DAWN
	# Rested: full health (the courier writes theirs back every frame).
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.health.heal(player.health.max_health)
	GameState.player_health = player.health.health if player else -1
	if GameState.in_crew(&"juno"):
		GameState.repair_crawler(GameState.crawler_max_hull * NIGHT_REPAIR)
	GameState.set_flag(&"camp_slept", int(GameState.get_flag(&"camp_slept", 0)) + 1)
	EventBus.toast.emit("Dawn, day %d" % GameState.day)
	get_tree().create_timer(2.5).timeout.connect(Dialogue.play_ambient.bind(DIALOGUE, "camp_morning"))
	$ParkedCrawler._on_interacted(null)
