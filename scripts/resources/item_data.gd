class_name ItemData
extends Resource
## Something the player can carry. GameState.items counts them by `id`.
## Put the .tres files in res://data/items/.

enum Kind { KEY, CONSUMABLE, PART }

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var kind := Kind.KEY
## Icon colour in the inventory, until there's art.
@export var color := Color(0.8, 0.7, 0.5)
