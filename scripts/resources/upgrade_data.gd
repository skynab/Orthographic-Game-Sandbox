class_name UpgradeData
extends Resource
## A Crawler upgrade Juno can fit in her garage at Marrow Gate. Upgrades form a
## tree: four branches (drive, hull, fuel, workshop), three tiers each. Each
## level bought adds `stats` (stat -> amount per level) to
## GameState.upgrade_bonus(stat), which the Crawler and GameState read.
##
## Stats in use:
##   top_speed, accel, offroad     fractions (+0.1 = 10% more)
##   max_fuel, max_hull            flat amounts
##   crash_damage, terrain_damage  fractions of damage taken away
##   fuel_use                      fraction of fuel burn taken away
##   storm_filter                  fraction of a storm's extra burn taken away
##   reserve_fuel                  fuel a reserve can gives once per fill-up
##   field_repair                  extra fraction of the hull Juno patches to
##   scrap_bonus                   fraction more scrap from caches and stashes
##   ram_free                      1 = ramming an ambush costs no hull
## Put the .tres files in res://data/vehicle_parts/.

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
## Scrap cost of each level, in order. Its size is the number of levels.
@export var costs: PackedInt32Array = []
@export var stats: Dictionary = {}
## What Juno says once it's fitted.
@export var fitted_line := ""

@export_group("Tree")
@export_enum("drive", "hull", "fuel", "workshop") var branch := "drive"
## Row in the garage, 0 at the top.
@export var tier := 0
## Upgrade id -> level needed first.
@export var requires: Dictionary = {}
## A salvage item used up when this is fitted (first level only).
@export var part: StringName
## A crew member who has to be aboard.
@export var crew: StringName


func max_level() -> int:
	return costs.size()
