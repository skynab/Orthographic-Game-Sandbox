class_name SelfBakingNavigation
extends NavigationRegion3D
## A navigation region that bakes itself when the level loads, from the
## collision faces of the CSG shapes under it (CPU-side data). The built-in
## parser reads CSG render meshes back from the GPU, which is slow and warns.
## Hand-built levels with real meshes should bake in the editor instead.

signal baked


func _ready() -> void:
	_bake.call_deferred()


func _bake() -> void:
	# CSG shapes build their geometry deferred; give them a frame first.
	await get_tree().process_frame
	if not is_inside_tree():
		return  # The level was swapped out during that frame.
	var source := NavigationMeshSourceGeometryData3D.new()
	_collect(self, source)
	var mesh := navigation_mesh.duplicate() as NavigationMesh
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	navigation_mesh = mesh
	baked.emit()


func _collect(node: Node, source: NavigationMeshSourceGeometryData3D) -> void:
	for child in node.get_children():
		var csg := child as CSGShape3D
		if csg and csg.is_root_shape() and csg.use_collision:
			var shape := csg.bake_collision_shape()
			if shape:
				source.add_faces(shape.get_faces(), csg.global_transform)
		_collect(child, source)
