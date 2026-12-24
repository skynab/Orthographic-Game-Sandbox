class_name FreightCrates
extends Node3D
## Freight crates lashed to the Crawler's deck, one per contract carried
## (GameState.cargo). Orange courier crates; fragile ones carry a red band.
## Goes under the Crawler model's Body, driven or parked.

const COURIER := Color(0.9, 0.55, 0.2)
const FRAGILE := Color(0.85, 0.22, 0.18)
const SPOTS := [Vector3(-0.45, 1.73, 1.52), Vector3(0.5, 2.24, 1.15)]

var _crates: Array[Node3D] = []
var _bands: Array[MeshInstance3D] = []
var _shown := ""


func _ready() -> void:
	name = "FreightCrates"
	for spot: Vector3 in SPOTS:
		var crate := ToonMaterials.pivot(self, spot)
		ToonMaterials.box(crate, Vector3(0.56, 0.56, 0.56), Vector3.ZERO, COURIER)
		ToonMaterials.box(crate, Vector3(0.6, 0.08, 0.6), Vector3(0, 0.12, 0), COURIER.darkened(0.35))
		_bands.append(ToonMaterials.box(crate, Vector3(0.6, 0.12, 0.6), Vector3(0, -0.1, 0), FRAGILE))
		crate.visible = false
		_crates.append(crate)
	_refresh()


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	var key := ""
	for crate in GameState.cargo:
		key += "f" if crate.get("fragile", false) else "n"
	if key == _shown:
		return
	_shown = key
	for i in _crates.size():
		_crates[i].visible = i < key.length()
		_bands[i].visible = i < key.length() and key[i] == "f"
