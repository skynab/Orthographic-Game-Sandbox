class_name PipePuzzle
extends Node3D
## A grid of pipe junctions on the floor. Use one to turn it 90 degrees
## clockwise; water runs from the inlet through every connected pipe (lit up),
## and when it reaches the outlet the puzzle is solved: `solved_flag` is set
## (opening a FlagDoor, say) and the junctions lock. The solved layout is
## remembered in GameState, so it's still solved after loading a save.
##
## Tiles: C corner, S straight, T tee, X cracked (can't turn, carries nothing).
## Directions: 0 north (-Z), 1 east (+X), 2 south (+Z), 3 west (-X).

signal solved

const BASE_OPENINGS := {"C": [0, 1], "S": [0, 2], "T": [0, 1, 2], "X": []}
const STEP := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const PIPE_COLOR := Color(0.42, 0.4, 0.44)
const FLOW_COLOR := Color(0.35, 0.85, 0.95)

## One string per row, tiles separated by spaces, e.g. ["C S C", "C X C", "C T C"].
@export var layout: PackedStringArray = ["C S C", "C X C", "C T C"]
## Starting turns per tile (0-3), same shape as `layout`.
@export var start_turns: PackedStringArray = ["0 0 1", "0 0 3", "2 0 1"]
@export var spacing := 2.2
@export var inlet := Vector2i(0, 1)
@export var inlet_side := 3
@export var outlet := Vector2i(2, 1)
@export var outlet_side := 1
@export var solved_flag := &"pipes_solved"

var is_solved := false

## Vector2i -> {type, turns, node, pivot, interactable}
var _tiles: Dictionary = {}


func _ready() -> void:
	var saved: Variant = GameState.get_flag(StringName(String(solved_flag) + "_layout"), "")
	var turns := _parse_turns(String(saved)) if saved is String and not String(saved).is_empty() else _parse_turns("")
	for y in layout.size():
		var row := layout[y].split(" ", false)
		for x in row.size():
			_build_tile(Vector2i(x, y), row[x], turns.get(Vector2i(x, y), 0))
	is_solved = GameState.is_flag_set(solved_flag)
	_update_flow()


func turn(cell: Vector2i) -> void:
	var tile: Dictionary = _tiles.get(cell, {})
	if tile.is_empty() or is_solved or tile.type == "X":
		return
	tile.turns = (int(tile.turns) + 1) % 4
	(tile.pivot as Node3D).rotation_degrees.y = -90.0 * tile.turns
	AudioManager.play_sfx_at(&"valve", (tile.pivot as Node3D).global_position)
	_update_flow()


## Openings of a tile after its turns.
func openings(cell: Vector2i) -> Array[int]:
	var tile: Dictionary = _tiles.get(cell, {})
	var out: Array[int] = []
	if tile.is_empty():
		return out
	for d: int in BASE_OPENINGS[tile.type]:
		out.append((d + int(tile.turns)) % 4)
	return out


## Cells water currently reaches from the inlet.
func flowing_cells() -> Array[Vector2i]:
	var reached: Array[Vector2i] = []
	if not openings(inlet).has(inlet_side):
		return reached
	var queue: Array[Vector2i] = [inlet]
	reached.append(inlet)
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for d in openings(cell):
			var next: Vector2i = cell + STEP[d]
			if _tiles.has(next) and not reached.has(next) and openings(next).has((d + 2) % 4):
				reached.append(next)
				queue.append(next)
	return reached


func _update_flow() -> void:
	var flowing := flowing_cells()
	for cell in _tiles:
		var tile: Dictionary = _tiles[cell]
		var lit := flowing.has(cell)
		GameFeel.set_tint(tile.pivot, Color(FLOW_COLOR.r, FLOW_COLOR.g, FLOW_COLOR.b, 0.55) if lit else Color(0, 0, 0, 0))
	var done := flowing.has(outlet) and openings(outlet).has(outlet_side)
	if done and not is_solved:
		is_solved = true
		GameState.set_flag(StringName(String(solved_flag) + "_layout"), _turns_string())
		GameState.set_flag(solved_flag)
		AudioManager.play_sfx_at(&"solved", global_position, 0.0, 1.0, 0.0)
		EventBus.toast.emit("Pressure restored")
		solved.emit()
	for cell in _tiles:
		var interactable: Interactable = _tiles[cell].interactable
		if interactable:
			interactable.enabled = not is_solved


func _build_tile(cell: Vector2i, type: String, turns: int) -> void:
	var tile := Node3D.new()
	tile.name = "Tile%d%d" % [cell.x, cell.y]
	tile.position = Vector3(cell.x * spacing, 0.0, cell.y * spacing)
	add_child(tile)
	ToonMaterials.box(tile, Vector3(spacing - 0.2, 0.1, spacing - 0.2), Vector3(0, 0.05, 0), Color(0.3, 0.29, 0.32))
	var pivot := ToonMaterials.pivot(tile, Vector3(0, 0.25, 0), "Pipes")
	pivot.rotation_degrees.y = -90.0 * turns
	var interactable: Interactable = null
	if type == "X":
		# A cracked junction: rubble, no pipes.
		ToonMaterials.box(pivot, Vector3(0.6, 0.3, 0.5), Vector3(0.1, 0.0, -0.1), Color(0.4, 0.37, 0.35), Vector3(0, 30, 8))
		ToonMaterials.box(pivot, Vector3(0.4, 0.22, 0.4), Vector3(-0.3, -0.05, 0.3), Color(0.36, 0.33, 0.31), Vector3(0, -20, -6))
	else:
		ToonMaterials.cylinder(pivot, 0.28, 0.34, Vector3.ZERO, PIPE_COLOR, 10)
		for d: int in BASE_OPENINGS[type]:
			var dir := Vector3(STEP[d].x, 0, STEP[d].y)
			var size := Vector3(0.32, 0.26, spacing / 2.0) if d % 2 == 0 else Vector3(spacing / 2.0, 0.26, 0.32)
			ToonMaterials.box(pivot, size, dir * spacing / 4.0, PIPE_COLOR)
		var wheel := ToonMaterials.cylinder(pivot, 0.32, 0.06, Vector3(0, 0.3, 0), Color(0.7, 0.3, 0.24), 8)
		wheel.name = "Wheel"
		interactable = Interactable.new()
		interactable.prompt = "Turn valve"
		interactable.prompt_height = 1.4
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.7
		shape.shape = sphere
		shape.position = Vector3(0, 0.6, 0)
		interactable.add_child(shape)
		tile.add_child(interactable)
		interactable.interacted.connect(func(_by: Node) -> void: turn(cell))
	_tiles[cell] = {"type": type, "turns": turns, "node": tile, "pivot": pivot, "interactable": interactable}


func _parse_turns(saved: String) -> Dictionary:
	var out := {}
	var rows := saved.split("/", false) if not saved.is_empty() else start_turns
	for y in rows.size():
		var values := String(rows[y]).split(" ", false)
		for x in values.size():
			out[Vector2i(x, y)] = int(values[x])
	return out


func _turns_string() -> String:
	var rows := PackedStringArray()
	for y in layout.size():
		var values := PackedStringArray()
		for x in layout[y].split(" ", false).size():
			values.append(str(_tiles[Vector2i(x, y)].turns))
		rows.append(" ".join(values))
	return "/".join(rows)
