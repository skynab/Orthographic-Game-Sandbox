class_name TalkSpot
extends Node3D
## A thing (not a person) that starts a conversation when used: a roadside
## wreck, a sign, a radio. Narration lines (no speaker) suit these.

@export_file("*.dlg") var dialogue_file := ""
@export var section := ""
@export var prompt := "Look"

@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	interactable.prompt = prompt
	interactable.interacted.connect(_on_interacted)


func _on_interacted(_by: Node) -> void:
	Dialogue.start(dialogue_file, section, self)
