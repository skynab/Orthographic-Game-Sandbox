extends Zone
## The Spillway (job three): the old dam that waters the pump towns. Fight
## through the scrappers in the yard, read the Depot's shipping board if you're
## curious, and meet Vell (the voice of Dispatch) on the dam. Hand over the
## sealed crate and the story ends there; refuse and the Depot's guards come
## for you. Beat them and the sluice console decides the ending. If you talked
## Rook down at the Cut, his crew turn up to help, and the guard waves are
## smaller.

@onready var guards: WaveDirector = $Guards
@onready var rook: Npc = get_node_or_null("Rook")

var _fighting := false


func _ready() -> void:
	super._ready()
	if GameState.quest_stage(&"spillway") == 1:
		GameState.set_quest_stage(&"spillway", 2)
	guards.all_cleared.connect(_on_guards_cleared)
	EventBus.dialog_ended.connect(func(_id: StringName) -> void: _maybe_start_fight())
	if GameState.is_flag_set(&"rook_talked"):
		# Rook's crew take some of the guards on.
		var waves: Array[Vector2i] = [Vector2i(2, 1), Vector2i(2, 2)]
		var extras: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0)]
		var guns: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 1)]
		guards.waves = waves  # new arrays, not edits to the scene's shared ones
		guards.extras = extras
		guards.heavy = guns
	_maybe_start_fight.call_deferred()


func _maybe_start_fight() -> void:
	if _fighting or Dialogue.is_active or not GameState.is_flag_set(&"vell_refused"):
		return
	if GameState.is_flag_set(&"guards_cleared") or GameState.ending() != &"":
		return
	_fighting = true
	AudioManager.play_music(&"boss", 0.6)
	guards.start()
	if GameState.is_flag_set(&"rook_talked"):
		GameState.set_flag(&"rook_helping")
		get_tree().create_timer(1.0).timeout.connect(Dialogue.play_ambient.bind(dialogue_file, "rook_arrives"))


func _on_guards_cleared() -> void:
	_fighting = false
	GameState.set_flag(&"guards_cleared")
	GameState.set_quest_stage(&"spillway", 4)
	AudioManager.play_music(music_track, 2.0)
	get_tree().create_timer(1.5).timeout.connect(Dialogue.play_ambient.bind(dialogue_file, "guards_cleared"))
