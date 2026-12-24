extends Node
## The game's data resources, loaded once at startup and looked up by id:
## items (res://data/items), quests (res://data/quests) and Crawler upgrades
## (res://data/vehicle_parts). Characters are loaded by the Dialogue autoload.

var items: Dictionary = {}
var quests: Dictionary = {}
var upgrades: Dictionary = {}

## Upgrade branches, in garage order (UpgradeData.branch).
const BRANCHES := ["drive", "hull", "fuel", "workshop", "arms", "rig"]


func _ready() -> void:
	items = _load_dir("res://data/items")
	quests = _load_dir("res://data/quests")
	upgrades = _load_dir("res://data/vehicle_parts")


func item(id: StringName) -> ItemData:
	return items.get(id)


func quest(id: StringName) -> QuestData:
	return quests.get(id)


func upgrade(id: StringName) -> UpgradeData:
	return upgrades.get(id)


## All upgrades in menu order.
func upgrade_list() -> Array[UpgradeData]:
	var list: Array[UpgradeData] = []
	for value in upgrades.values():
		list.append(value)
	list.sort_custom(func(a: UpgradeData, b: UpgradeData) -> bool:
		var ba := BRANCHES.find(a.branch)
		var bb := BRANCHES.find(b.branch)
		return ba < bb or (ba == bb and a.tier < b.tier))
	return list


func _load_dir(path: String) -> Dictionary:
	var found := {}
	var dir := DirAccess.open(path)
	if dir == null:
		return found
	for file in dir.get_files():
		# Exported builds list resources as "name.tres.remap".
		var file_name := file.trim_suffix(".remap")
		if file_name.ends_with(".tres") or file_name.ends_with(".res"):
			var resource := load(path.path_join(file_name))
			var id: Variant = resource.get(&"id") if resource else null
			if id is StringName and id != &"":
				found[id] = resource
	return found
