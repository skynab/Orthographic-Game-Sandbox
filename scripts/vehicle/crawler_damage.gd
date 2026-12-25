class_name CrawlerDamage
extends Node3D
## The Crawler's hull shown on the model, so you can see its state without the
## gauge. As the hull drops it goes through stages:
##   0 sound     (over 75%)
##   1 scuffed   (75% and under): a few dents and a scratch
##   2 battered  (50% and under): more dents, the bumper knocked crooked, a skirt
##                panel hanging off, light smoke from the engine
##   3 wrecked   (25% and under): holes, a cracked windscreen, dark smoke
##   4 limping   (empty): thick black smoke
## Dents are a darker shade of the paint (CrawlerPaint), so they follow a
## repaint. Add one under a Crawler model (crawler_model.tscn); the Crawler
## adds the rattles, the headlight flicker and the sparks itself.

const SCUFFED := 1
const BATTERED := 2
const WRECKED := 3
const LIMPING := 4
## The hull fraction at or under which each stage starts (index = stage).
const THRESHOLDS := [INF, 0.75, 0.5, 0.25, 0.0]
## What the Status page calls each stage.
const STAGE_NAMES := ["sound", "scuffed", "battered", "wrecked", "limping"]

## Smoke puffs: [seconds between, colour, size] by stage (none below BATTERED).
const SMOKE := {
	BATTERED: [0.42, Color(0.86, 0.85, 0.82, 0.6), 0.6],
	WRECKED: [0.2, Color(0.36, 0.35, 0.36, 0.75), 0.8],
	LIMPING: [0.1, Color(0.13, 0.13, 0.14, 0.85), 0.95],
}
## Where the engine smokes from (model space): under the cab, at the front.
const SMOKE_FROM := Vector3(-0.35, 1.45, -1.55)

## How much darker than the paint a dent is.
const DENT_SHADE := 0.42

## [stage it appears at, kind, size, position, rotation degrees]. Kinds:
## dent (darker paint), scratch (bare metal), hole (near black), crack (glass),
## scorch (soot). Most sit on the cab roof and the uncovered hull top, which
## is what the road camera sees.
const MARKS := [
	[SCUFFED, "dent", Vector3(0.5, 0.02, 0.35), Vector3(0.35, 2.21, -1.1), Vector3.ZERO],
	[SCUFFED, "dent", Vector3(0.6, 0.02, 0.25), Vector3(-0.3, 1.41, 1.65), Vector3.ZERO],
	[SCUFFED, "dent", Vector3(0.02, 0.3, 0.5), Vector3(-1.01, 1.0, -1.2), Vector3.ZERO],
	[SCUFFED, "scratch", Vector3(0.06, 0.02, 0.9), Vector3(-0.55, 1.41, 0.05), Vector3(0, 15, 0)],
	[BATTERED, "dent", Vector3(0.4, 0.02, 0.3), Vector3(-0.4, 2.21, -0.55), Vector3.ZERO],
	[BATTERED, "dent", Vector3(0.7, 0.02, 0.22), Vector3(0.4, 1.41, -1.65), Vector3.ZERO],
	[BATTERED, "scratch", Vector3(0.7, 0.02, 0.05), Vector3(0.0, 2.212, -0.9), Vector3(0, -25, 0)],
	[BATTERED, "scratch", Vector3(0.02, 0.06, 1.2), Vector3(1.01, 1.2, 0.3), Vector3(6, 0, 0)],
	[WRECKED, "hole", Vector3(0.5, 0.02, 0.4), Vector3(0.45, 1.415, 0.15), Vector3.ZERO],
	[WRECKED, "hole", Vector3(0.35, 0.02, 0.3), Vector3(0.45, 2.215, -0.45), Vector3.ZERO],
	[WRECKED, "hole", Vector3(0.02, 0.3, 0.45), Vector3(1.01, 1.0, -0.6), Vector3.ZERO],
	[WRECKED, "scorch", Vector3(0.8, 0.015, 0.6), Vector3(-0.2, 2.211, -1.05), Vector3(0, 10, 0)],
	[WRECKED, "crack", Vector3(0.62, 0.025, 0.01), Vector3(0.15, 1.95, -1.556), Vector3(0, 0, 24)],
	[WRECKED, "crack", Vector3(0.36, 0.025, 0.01), Vector3(-0.22, 1.88, -1.556), Vector3(0, 0, -32)],
	[WRECKED, "crack", Vector3(0.3, 0.025, 0.01), Vector3(0.42, 1.86, -1.556), Vector3(0, 0, -60)],
]

## The stage shown now (-1 before the first update).
var stage := -1

var _smoke_timer := 0.0


## The stage for a hull at `fraction` of full (0..1).
static func stage_for(fraction: float) -> int:
	for s in range(THRESHOLDS.size() - 1, 0, -1):
		if fraction <= THRESHOLDS[s]:
			return s
	return 0


## The stage the Crawler's hull is at now.
static func current_stage() -> int:
	return stage_for(GameState.crawler_hull / maxf(GameState.crawler_max_hull, 1.0))


func _ready() -> void:
	name = "Damage"
	EventBus.flag_changed.connect(_on_flag_changed)


## A repaint recolours the dents.
func _on_flag_changed(flag: StringName, _value: Variant) -> void:
	if flag == &"paint" and stage >= 0:
		_rebuild.call_deferred()


func _process(delta: float) -> void:
	var now := current_stage()
	if now != stage:
		stage = now
		_rebuild()
	var smoke: Array = SMOKE.get(stage, [])
	if smoke.is_empty():
		return
	_smoke_timer -= delta
	if _smoke_timer <= 0.0:
		_smoke_timer = float(smoke[0]) * randf_range(0.8, 1.25)
		_puff(smoke[1], smoke[2])


## Smoke puffs drifting up from the engine now (for tests).
func smoke_count() -> int:
	var count := 0
	for child in get_children():
		if child.name.begins_with("Smoke") and not child.is_queued_for_deletion():
			count += 1
	return count


## Damage marks on the model now (for tests): `kind` "" for all.
func mark_count(kind: String = "") -> int:
	var marks := _marks_node()
	var count := 0
	if marks:
		for child in marks.get_children():
			if (kind == "" or child.name.begins_with(kind.capitalize())) and not child.is_queued_for_deletion():
				count += 1
	return count


func _model() -> Node3D:
	return get_parent() as Node3D


func _marks_node() -> Node3D:
	var model := _model()
	return model.get_node_or_null("Body/DamageMarks") as Node3D if model else null


func _rebuild() -> void:
	var model := _model()
	var body := model.get_node_or_null("Body") as Node3D if model else null
	if body == null:
		return
	var old := body.get_node_or_null("DamageMarks")
	if old:
		body.remove_child(old)
		old.queue_free()
	var marks := Node3D.new()
	marks.name = "DamageMarks"
	body.add_child(marks)
	var paint := CrawlerPaint.scheme(CrawlerPaint.current())
	var colors := {
		"dent": (paint.body as Color).darkened(DENT_SHADE),
		"scratch": Color(0.86, 0.85, 0.8),
		"hole": Color(0.06, 0.05, 0.06),
		"crack": Color(0.86, 0.9, 0.92),
		"scorch": Color(0.2, 0.18, 0.17),
	}
	for mark: Array in MARKS:
		if stage >= int(mark[0]):
			var kind: String = mark[1]
			var color: Color = colors[kind]
			if kind == "dent" and float((mark[3] as Vector3).y) > 1.6:
				color = (paint.cab as Color).darkened(DENT_SHADE)  # on the cab
			ToonMaterials.box(marks, mark[2], mark[3], color, mark[4]).name = kind.capitalize()
	# Knocked about: the bumper sits crooked and a skirt panel hangs loose.
	var bumper := body.get_node_or_null("Bumper") as Node3D
	if bumper:
		bumper.rotation_degrees = Vector3(0, 0, 9) if stage >= BATTERED else Vector3.ZERO
		bumper.position.y = 0.66 if stage >= BATTERED else 0.7
	if stage >= BATTERED:
		var panel := ToonMaterials.box(marks, Vector3(0.04, 0.22, 0.7), Vector3(1.06, 0.42, 0.9), paint.trim, Vector3(0, 0, 18))
		panel.name = "LoosePanel"


func _puff(color: Color, size: float) -> void:
	var model := _model()
	if model == null or not model.is_visible_in_tree():
		return
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color.darkened(0.6 * DayCycle.darkness()), color.a)  # unshaded, so dim it at night
	var puff := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size * randf_range(0.8, 1.2)
	puff.mesh = mesh
	puff.material_override = material
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.top_level = true  # left behind as the Crawler drives on
	puff.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(puff)
	puff.name = "Smoke"  # after adding: a clash gets a number on the end, so it still reads "Smoke…"
	puff.global_position = model.global_transform * SMOKE_FROM + Vector3(randf_range(-0.15, 0.15), 0.0, randf_range(-0.15, 0.15))
	var drift := Vector3(randf_range(-0.4, 0.4), randf_range(1.6, 2.2), randf_range(-0.4, 0.4))
	var tween := puff.create_tween().set_parallel()
	tween.tween_property(puff, "global_position", puff.global_position + drift, 1.4)
	tween.tween_property(puff, "scale", Vector3.ONE * 2.2, 1.4)
	tween.tween_property(material, "albedo_color:a", 0.0, 1.4)
	tween.chain().tween_callback(puff.queue_free)
