class_name ToonMaterials
## Shared toon-shaded materials by colour, so procedurally built models don't
## make a new material per mesh.

const TOON := preload("res://shaders/toon.gdshader")

static var _cache: Dictionary = {}


static func get_material(color: Color) -> ShaderMaterial:
	var key := color.to_html()
	if not _cache.has(key):
		var material := ShaderMaterial.new()
		material.shader = TOON
		material.set_shader_parameter(&"albedo", color)
		_cache[key] = material
	return _cache[key]


## A box mesh instance in `color`, added under `parent`.
static func box(parent: Node3D, size: Vector3, position: Vector3, color: Color, rotation_degrees: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = get_material(color)
	instance.position = position
	instance.rotation_degrees = rotation_degrees
	parent.add_child(instance)
	return instance


static func cylinder(parent: Node3D, radius: float, height: float, position: Vector3, color: Color, sides: int = 8, top_radius: float = -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = get_material(color)
	instance.position = position
	parent.add_child(instance)
	return instance


## A tiny, all but invisible transparent mesh to carry around (the Crawler and
## the player each have one). Without it, the first transparent thing on screen
## after none (a dust puff off the road, a mortar's ring) costs a ~20 ms frame
## while the renderer sets its transparent pass up again.
static func add_keep_warm(parent: Node3D) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1, 1, 1, 0.004)
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.05
	var keep := MeshInstance3D.new()
	keep.name = "KeepWarm"
	keep.mesh = mesh
	keep.material_override = material
	keep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	keep.position = Vector3(0, 0.6, 0)
	parent.add_child(keep)
	return keep


static func pivot(parent: Node3D, position: Vector3, node_name: String = "") -> Node3D:
	var node := Node3D.new()
	node.position = position
	if not node_name.is_empty():
		node.name = node_name
	parent.add_child(node)
	return node
