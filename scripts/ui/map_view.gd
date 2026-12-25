class_name MapView
extends Control
## The pause menu's Map page: the current region drawn from its overworld scene.
## Roads, ground patches and water (thin boxes under Ground, Roads and
## Landmarks, in their own colours), solid rocks, towers and walls in dark,
## then the stops (filled once visited) and you: an arrow for the Crawler on the
## map, or a ring at the stop whose zone you're in on foot.

const HUD_FREIGHT := Color(0.98, 0.62, 0.28)
const LABEL_COLOR := Color(1.0, 0.95, 0.8)
const DIM_LABEL := Color(0.75, 0.72, 0.66)
const SOLID := Color(0.12, 0.11, 0.13)
const YOU := Color(1.0, 0.86, 0.4)

## overworld scene path -> extracted map data (static, the scenes don't change)
static var _cache: Dictionary = {}

var _data: Dictionary = {}
var _you := Vector2.INF
var _you_heading := NAN
var _message := ""
var _font: Font
var _time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


## Work out which region to draw for `level` and where you are on it.
func show_level(level: Node) -> void:
	_data = {}
	_you = Vector2.INF
	_you_heading = NAN
	_message = ""
	if level == null:
		_message = "No map here."
	elif level.has_node("Stops") and level.has_node("Roads"):
		_data = extract(level)
		var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
		if crawler:
			_you = Vector2(crawler.global_position.x, crawler.global_position.z)
			_you_heading = crawler.heading
	else:
		var parked := level.get_node_or_null("ParkedCrawler")
		var map_path: String = parked.overworld_scene if parked else ""
		if map_path.is_empty() or not ResourceLoader.exists(map_path):
			_message = "No map here."
		else:
			_data = cached(map_path)
			for stop: Dictionary in _data.stops:
				if stop.zone_scene == level.scene_file_path:
					_you = stop.pos
	queue_redraw()


## Map data for an overworld scene file (instantiated once, read, freed).
static func cached(path: String) -> Dictionary:
	if not _cache.has(path):
		var scene := load(path) as PackedScene
		var instance := scene.instantiate()
		_cache[path] = extract(instance)
		instance.free()
	return _cache[path]


## Read an overworld's layout. Works on a live level or a fresh instance (its
## groups sit at the scene root, so local positions are map positions).
static func extract(level: Node) -> Dictionary:
	var data := {"bounds": Rect2(), "background": Color(0.4, 0.34, 0.28), "patches": [], "solids": [], "stops": [], "winches": [], "name": ""}
	var region: Variant = level.get(&"region_name")
	if region is String:
		data.name = region
	var ground := level.get_node_or_null("Ground")
	var biggest := 0.0
	if ground:
		for child in ground.get_children():
			var box := child as CSGBox3D
			if box and box.size.x * box.size.z > biggest:
				biggest = box.size.x * box.size.z
				data.bounds = Rect2(Vector2(box.position.x, box.position.z) - Vector2(box.size.x, box.size.z) / 2.0, Vector2(box.size.x, box.size.z))
				data.background = _albedo(box, data.background)
	for group in ["Ground", "Roads", "Landmarks", "Rocks", "Towers"]:
		var parent := level.get_node_or_null(group)
		if parent == null:
			continue
		for child in parent.get_children():
			if child is CSGBox3D:
				var box := child as CSGBox3D
				var area := Vector2(box.size.x, box.size.z)
				if is_equal_approx(area.x * area.y, biggest) and group == "Ground":
					continue
				var shape := {"pos": Vector2(box.position.x, box.position.z), "size": area, "yaw": box.rotation.y}
				if box.use_collision and box.size.y > 0.5:
					if area.x < 300.0 and area.y < 300.0:  # not the map's edge walls
						data.solids.append(shape)
				elif box.size.y <= 0.2:
					shape.color = _albedo(box, Color(0.5, 0.5, 0.5))
					data.patches.append(shape)
			elif child is CSGCylinder3D:
				var cylinder := child as CSGCylinder3D
				if cylinder.use_collision:
					data.solids.append({"pos": Vector2(cylinder.position.x, cylinder.position.z), "radius": cylinder.radius})
	var stops := level.get_node_or_null("Stops")
	if stops:
		for child in stops.get_children():
			var stop := child as PointOfInterest
			if stop:
				data.stops.append({"name": stop.display_name, "pos": Vector2(stop.position.x, stop.position.z),
						"appear_flag": stop.appear_flag, "gone_flag": stop.gone_flag, "exit_spawn": stop.exit_spawn, "zone_scene": stop.zone_scene})
	var winches := level.get_node_or_null("WinchCrossings")
	if winches:
		for child in winches.get_children():
			var crossing := child as WinchCrossing
			if crossing:
				var a := crossing.transform * Vector3(-crossing.half_span, 0, 0)
				var b := crossing.transform * Vector3(crossing.half_span, 0, 0)
				data.winches.append([Vector2(a.x, a.z), Vector2(b.x, b.z)])
	return data


static func _albedo(box: CSGBox3D, fallback: Color) -> Color:
	var material := box.material as ShaderMaterial
	if material:
		var value: Variant = material.get_shader_parameter(&"albedo")
		if value is Color:
			return value
	return fallback


func _process(delta: float) -> void:
	if visible and _you != Vector2.INF:
		_time += delta
		queue_redraw()


func _draw() -> void:
	if _data.is_empty():
		if _message != "":
			draw_string(_font, Vector2(4, 16), _message, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DIM_LABEL)
		return
	var bounds: Rect2 = _data.bounds
	var scale := minf(size.x / bounds.size.x, size.y / bounds.size.y)
	var offset := (size - bounds.size * scale) / 2.0 - bounds.position * scale
	var to_screen := func(p: Vector2) -> Vector2: return p * scale + offset
	draw_rect(Rect2(to_screen.call(bounds.position), bounds.size * scale), Color(_data.background).darkened(0.35))
	for patch: Dictionary in _data.patches:
		_draw_box(patch, scale, offset, Color(patch.color).darkened(0.15))
	for solid: Dictionary in _data.solids:
		if solid.has("radius"):
			draw_circle(to_screen.call(solid.pos), maxf(float(solid.radius) * scale, 1.5), SOLID)
		else:
			_draw_box(solid, scale, offset, SOLID)
	# Winch crossings: a dashed cable, solid once the Crawler has a winch.
	var winch := GameState.upgrade_level(&"winch") > 0
	for ends: Array in _data.get("winches", []):
		var a: Vector2 = to_screen.call(ends[0])
		var b: Vector2 = to_screen.call(ends[1])
		if winch:
			draw_line(a, b, HUD_FREIGHT, 2.0)
		else:
			draw_dashed_line(a, b, DIM_LABEL, 1.0, 3.0)
		draw_circle(a, 1.5, HUD_FREIGHT if winch else DIM_LABEL)
		draw_circle(b, 1.5, HUD_FREIGHT if winch else DIM_LABEL)
	for stop: Dictionary in _data.stops:
		if not PointOfInterest.is_present_for(stop.appear_flag, stop.get("gone_flag", &"")):
			continue
		var at: Vector2 = to_screen.call(stop.pos)
		var visited: bool = stop.exit_spawn != "" and GameState.is_flag_set(StringName("visited_" + String(stop.exit_spawn)))
		if visited:
			draw_circle(at, 3.0, LABEL_COLOR)
		else:
			draw_arc(at, 3.0, 0.0, TAU, 12, DIM_LABEL, 1.0)
		var label: String = stop.name
		var width := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var text_at := at + Vector2(-width / 2.0, -6.0)
		text_at.x = clampf(text_at.x, 2.0, size.x - width - 2.0)
		draw_string(_font, text_at + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0, 0, 0, 0.7))
		draw_string(_font, text_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, LABEL_COLOR if visited else DIM_LABEL)
		# Freight bound here: a crate beside the dot.
		for crate in GameState.cargo:
			if str(crate.to) == String(stop.exit_spawn):
				draw_rect(Rect2(at + Vector2(5, -2), Vector2(6, 6)), Color(0, 0, 0, 0.7))
				draw_rect(Rect2(at + Vector2(4, -3), Vector2(6, 6)), HUD_FREIGHT)
				break
	if _you != Vector2.INF:
		var at: Vector2 = to_screen.call(_you)
		if is_nan(_you_heading):
			var pulse := 5.0 + 2.0 * sin(_time * 5.0)
			draw_arc(at, pulse, 0.0, TAU, 16, YOU, 1.5)
		else:
			var forward := Vector2(-sin(_you_heading), -cos(_you_heading))
			var side := Vector2(-forward.y, forward.x)
			draw_colored_polygon(PackedVector2Array([at + forward * 6.0, at - forward * 4.0 + side * 4.0, at - forward * 4.0 - side * 4.0]), YOU)
	if String(_data.name) != "":
		var title := String(_data.name).to_upper()
		var title_size := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		draw_rect(Rect2(Vector2(4, 4), title_size + Vector2(8, 4)), Color(0.05, 0.04, 0.07, 0.75))
		draw_string(_font, Vector2(8, 4 + title_size.y - 1), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, DialogStyle.HIGHLIGHT)
	draw_rect(Rect2(Vector2.ZERO, size), DialogStyle.BORDER.darkened(0.3), false, 1.0)


func _draw_box(box: Dictionary, scale: float, offset: Vector2, color: Color) -> void:
	var half: Vector2 = box.size / 2.0
	var corners := PackedVector2Array()
	for corner in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		# A yaw turns the box's local (x, z) clockwise on the map (top-down, north up).
		var turned := (corner as Vector2).rotated(-float(box.yaw))
		corners.append((Vector2(box.pos) + turned) * scale + offset)
	draw_colored_polygon(corners, color)
