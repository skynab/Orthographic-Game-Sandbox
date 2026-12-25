class_name CrawlerPaint
extends Node
## The Crawler's paint jobs, picked on the Paint page of Juno's garage. Each
## scheme colours the hull, the cab and the trim (skirt, bumper, exhaust), and
## may add a stripe or the tern Juno paints for her mum. The first coat of a
## scheme costs scrap; switching back to one you've had is free. Two are
## rewards: the Tern's colours (Juno's job) and Wrecker rust (Tobin's job).
## The tread marks stay red whatever the paint.
##
## The scheme in use is the flag "paint" (saved with the game); owned schemes
## are "paint_owned_<id>" flags. Add one of these nodes under a Crawler model
## (crawler_model.tscn) and it keeps the model painted.

const DEFAULT := &"courier"
const NO_STRIPE := Color(0, 0, 0, 0)
## The tern Juno paints on the cab: dark slate on the Tern's cream.
const TERN_INK := Color(0.16, 0.24, 0.28)

## In garage order.
const SCHEMES := [
	{"id": &"courier", "name": "Courier Ochre", "cost": 0,
		"body": Color(0.66, 0.56, 0.3), "cab": Color(0.66, 0.56, 0.3), "trim": Color(0.3, 0.27, 0.25),
		"blurb": "Depot ochre, the colour she came in.",
		"line": "Back to Depot ochre. Like the day you rolled in."},
	{"id": &"salt", "name": "Salt Flat", "cost": 20,
		"body": Color(0.86, 0.84, 0.78), "cab": Color(0.86, 0.84, 0.78), "trim": Color(0.36, 0.4, 0.44),
		"stripe": Color(0.3, 0.5, 0.62),
		"blurb": "Salt white with a blue stripe. It won't stay white.",
		"line": "White as the salt flats. Give it a week."},
	{"id": &"river", "name": "River Blue", "cost": 20,
		"body": Color(0.3, 0.46, 0.62), "cab": Color(0.84, 0.8, 0.7), "trim": Color(0.2, 0.24, 0.3),
		"blurb": "River blue with a cream cab, like a barge.",
		"line": "Blue and cream. She looks like a river barge now."},
	{"id": &"sunset", "name": "Dusk Orange", "cost": 25,
		"body": Color(0.82, 0.42, 0.22), "cab": Color(0.92, 0.7, 0.36), "trim": Color(0.28, 0.2, 0.18),
		"blurb": "Orange and gold, like dusk on the Dustway.",
		"line": "Orange like dusk out on the road. I like it."},
	{"id": &"night", "name": "Night Run", "cost": 30,
		"body": Color(0.17, 0.17, 0.21), "cab": Color(0.17, 0.17, 0.21), "trim": Color(0.08, 0.08, 0.1),
		"stripe": Color(0.78, 0.13, 0.11),
		"blurb": "Black, with a red stripe to match the tracks.",
		"line": "Black with a red stripe. Very sinister. Very you."},
	{"id": &"tern", "name": "The Tern", "cost": 0, "unlock": &"juno_tern",
		"body": Color(0.32, 0.56, 0.58), "cab": Color(0.9, 0.88, 0.82), "trim": Color(0.22, 0.28, 0.3),
		"bird": true,
		"blurb": "Her mum's colours, and a tern on the cab. Juno won't take scrap for it.",
		"locked": "Help Juno find the Tern first.",
		"line": "Teal and white, and a tern on the cab. For Mum."},
	{"id": &"wrecker", "name": "Wrecker Rust", "cost": 15, "unlock": &"fresh_tracks",
		"body": Color(0.6, 0.3, 0.18), "cab": Color(0.5, 0.25, 0.16), "trim": Color(0.13, 0.12, 0.13),
		"stripe": Color(0.8, 0.2, 0.16),
		"blurb": "Wrecker rust and a rag-red stripe. Let them wonder whose side you're on.",
		"locked": "Clear out the Wrecker camp first.",
		"line": "Rust and a rag stripe. Kettle would be furious."},
]

## Parts of crawler_model.tscn under "Body", by what paints them.
const BODY_PARTS := ["Hull"]
const CAB_PARTS := ["Cab"]
const TRIM_PARTS := ["Bumper", "Skirt", "Exhaust"]


static func scheme(id: StringName) -> Dictionary:
	for entry: Dictionary in SCHEMES:
		if entry.id == id:
			return entry
	return SCHEMES[0]


## The scheme the Crawler wears now.
static func current() -> StringName:
	var id := StringName(str(GameState.get_flag(&"paint", DEFAULT)))
	return id if scheme(id).id == id else DEFAULT


static func is_unlocked(id: StringName) -> bool:
	var quest: StringName = scheme(id).get("unlock", &"")
	return quest == &"" or GameState.is_quest_done(quest)


static func is_owned(id: StringName) -> bool:
	return id == DEFAULT or int(scheme(id).cost) == 0 or GameState.is_flag_set(StringName("paint_owned_" + id))


## Scrap to paint it now (0 if it's been bought before).
static func cost(id: StringName) -> int:
	return 0 if is_owned(id) else int(scheme(id).cost)


## Why `id` can't be painted now ("" if it can).
static func refusal(id: StringName) -> String:
	if not is_unlocked(id):
		return scheme(id).get("locked", "Not yet.")
	if current() == id:
		return "She's already wearing it."
	if GameState.scrap < cost(id):
		return "Juno: That's %d scrap. You've got %d." % [cost(id), GameState.scrap]
	return ""


## Paint the Crawler `id`, paying for a first coat. True if it was painted.
static func buy(id: StringName) -> bool:
	if not refusal(id).is_empty():
		return false
	var price := cost(id)
	if price > 0 and not GameState.take_scrap(price):
		return false
	if id != DEFAULT:
		GameState.set_flag(StringName("paint_owned_" + id))
	GameState.set_flag(&"paint", String(id))
	return true


## Colour a Crawler model (crawler_model.tscn) in scheme `id`.
static func paint(model: Node3D, id: StringName) -> void:
	var entry := scheme(id)
	var body := model.get_node_or_null("Body") as Node3D
	if body == null:
		return
	for coat: Array in [[BODY_PARTS, entry.body], [CAB_PARTS, entry.cab], [TRIM_PARTS, entry.trim]]:
		for part: String in coat[0]:
			var mesh := body.get_node_or_null(part) as MeshInstance3D
			if mesh:
				mesh.material_override = ToonMaterials.get_material(coat[1])
	var old := body.get_node_or_null("Paint")
	if old:
		body.remove_child(old)
		old.queue_free()
	var decals := Node3D.new()
	decals.name = "Paint"
	body.add_child(decals)
	var stripe: Color = entry.get("stripe", NO_STRIPE)
	if stripe.a > 0.0:
		# Over the cab roof, along the hull top behind it, and down both flanks.
		ToonMaterials.box(decals, Vector3(0.32, 0.02, 1.3), Vector3(0, 2.21, -0.85), stripe).name = "StripeCab"
		ToonMaterials.box(decals, Vector3(0.32, 0.02, 2.0), Vector3(0, 1.41, 0.8), stripe).name = "StripeTop"
		for side in [-1.0, 1.0]:
			ToonMaterials.box(decals, Vector3(0.02, 0.14, 3.6), Vector3(1.005 * side, 1.05, 0), stripe).name = "StripeSide"
	if entry.get("bird", false):
		var ink := TERN_INK
		# A gull-winged tern on the cab roof and on both doors.
		for wing in [-1.0, 1.0]:
			ToonMaterials.box(decals, Vector3(0.42, 0.02, 0.09), Vector3(0.18 * wing, 2.215, -0.82), ink, Vector3(0, 28.0 * wing, 0)).name = "TernRoof"
			for side in [-1.0, 1.0]:
				ToonMaterials.box(decals, Vector3(0.02, 0.07, 0.32), Vector3(0.905 * side, 1.86 + 0.04, -0.85 + 0.14 * wing), ink, Vector3(28.0 * wing, 0, 0)).name = "TernDoor"


## The paint on this node's parent model follows the "paint" flag.
func _ready() -> void:
	EventBus.flag_changed.connect(_on_flag_changed)
	_repaint.call_deferred()


func _on_flag_changed(flag: StringName, _value: Variant) -> void:
	if flag == &"paint":
		_repaint()


func _repaint() -> void:
	var model := get_parent() as Node3D
	if model:
		paint(model, current())
