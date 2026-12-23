class_name UpgradeData
extends Resource
## A Crawler upgrade Juno can fit. Each level bought adds `per_level` to
## GameState.upgrade_bonus(stat); the Crawler and GameState read those bonuses.
## Stats in use: top_speed (fraction), max_fuel, max_hull, offroad (fraction).
## Put the .tres files in res://data/vehicle_parts/.

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
## Scrap cost of each level, in order. Its size is the number of levels.
@export var costs: PackedInt32Array = []
@export var stat: StringName
@export var per_level := 0.0
## Order in menus.
@export var sort_order := 0


func max_level() -> int:
	return costs.size()
