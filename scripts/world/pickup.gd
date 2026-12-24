class_name Pickup
extends Node3D
## Something worth searching: scrap, a med-kit, ammo or an item. Used once
## (remembered by `id` in GameState, so it stays empty after reloading),
## then it dims and its prompt goes away.

enum Reward { SCRAP, MEDKIT, AMMO, ITEM }

## Unique per pickup in the game, e.g. "station_locker_1".
@export var id := ""
@export var reward := Reward.SCRAP
@export var amount := 10
## For Reward.ITEM.
@export var item := &""
@export var prompt := "Search"

@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	interactable.prompt = prompt
	interactable.interacted.connect(_on_interacted)
	if GameState.is_flag_set(_flag()):
		_empty()


func _on_interacted(by: Node) -> void:
	var player := by as Player
	match reward:
		Reward.SCRAP:
			GameState.give_found_scrap(amount)
		Reward.MEDKIT:
			if player:
				player.add_medkit(amount)
			EventBus.toast.emit("+%d med-kit" % amount)
		Reward.AMMO:
			if player:
				player.add_ammo(float(amount))
			EventBus.toast.emit("Ammo refilled")
		Reward.ITEM:
			GameState.give_item(item, amount)
	GameState.set_flag(_flag())
	_empty()


func _empty() -> void:
	interactable.enabled = false
	GameFeel.set_tint(self, Color(0.05, 0.04, 0.06, 0.45))


func _flag() -> StringName:
	return StringName("picked_" + id)
