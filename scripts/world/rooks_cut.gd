extends Zone
## The Cut: Rook's toll gate (Sable's side job). Talk to Rook: pay the toll,
## let Sable talk him down (if she trusts you enough), or refuse. Refusing, or
## hitting one of his crew, starts the fight: Rook takes up his shield and his
## crew stop loitering. Beat them, or talk him down, and the ambushes stop.

const BRUTE := preload("res://scenes/enemies/brute.tscn")

@export var rook_health := 14
@export var strongbox := 40

@onready var rook_npc: Npc = $Rook
@onready var gang: Node3D = $Enemies

var _fighting := false
var _rook: Enemy


func _ready() -> void:
	super._ready()
	EventBus.flag_changed.connect(_on_flag_changed)
	EventBus.dialog_ended.connect(_on_dialog_ended)
	if GameState.is_flag_set(&"rook_gone"):
		_clear_gang()
		return
	for member in gang.get_children():
		var enemy := member as Enemy
		if enemy:
			enemy.passive = true
			enemy.hurtbox.hit.connect(func(_info: DamageInfo) -> void: _provoke())
	if GameState.is_flag_set(&"rook_fight"):
		_start_fight.call_deferred()


func _provoke() -> void:
	if not _fighting:
		GameState.set_flag(&"rook_fight")
		_start_fight()


func _on_dialog_ended(_id: StringName) -> void:
	if GameState.is_flag_set(&"rook_fight") and not _fighting and not GameState.is_flag_set(&"rook_gone"):
		_start_fight()


func _on_flag_changed(flag: StringName, value: Variant) -> void:
	# Talked down: the crew pack up and go.
	if flag == &"rook_gone" and value and not _fighting:
		_clear_gang()


func _start_fight() -> void:
	if _fighting:
		return
	_fighting = true
	AudioManager.play_music(&"boss", 0.6)
	_rook = BRUTE.instantiate() as Enemy
	_rook.name = "RookFighter"
	_rook.display_name = "Rook"
	_rook.get_node("HealthComponent").max_health = rook_health
	var model := _rook.get_node("Visual/Model")
	model.coat_color = rook_npc.character.color
	model.accent_color = rook_npc.character.accent
	model.hat_color = rook_npc.character.hat_color
	gang.add_child(_rook)
	_rook.add_to_group("boss")  # his health bar along the bottom
	_rook.global_position = rook_npc.global_position
	_rook.reset_physics_interpolation()
	_rook.face(Vector3.BACK, 0.0, true)
	for member in gang.get_children():
		var enemy := member as Enemy
		if enemy:
			enemy.passive = false
			enemy.defeated.connect(_on_defeated)
			if enemy.state_machine.current_name() == &"Idle":
				enemy.state_machine.transition_to(&"Chase")


func _on_defeated(_enemy: Enemy) -> void:
	for member in gang.get_children():
		var enemy := member as Enemy
		if enemy and not enemy.health.is_dead():
			return
	_fighting = false
	AudioManager.play_music(music_track, 2.0)
	GameState.set_flag(&"rook_gone")
	GameState.give_found_scrap(strongbox)
	EventBus.toast.emit("Rook's strongbox")
	GameState.complete_quest(&"sable_rook")
	GameState.grant_perk(&"open_road")
	get_tree().create_timer(2.0).timeout.connect(Dialogue.play_ambient.bind(dialogue_file, "rook_beaten"))


func _clear_gang() -> void:
	for member in gang.get_children():
		member.queue_free()
