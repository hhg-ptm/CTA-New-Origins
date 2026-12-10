class_name VisionComponent
extends Node2D
## Computes 2D cone of vision and raycasted line-of-sight against Vision_Occluders (Layer 6).

@export var vision_range: float = 460.0
@export var fov_degrees: float = 105.0
@export var close_awareness_radius: float = 85.0
@export var ray_count: int = 28

var look_angle: float = 0.0
var _cone_points: PackedVector2Array = PackedVector2Array()
var _edge_grid: EdgeGrid
var _grid_layer: TileMapLayer
var _edge_floor_index: int = 0
var _field_of_view: FieldOfView = FieldOfView.new()
var _last_fov_cell: Vector2i = Vector2i(2147483647, 2147483647)


func configure_edge_grid(grid: EdgeGrid, reference_layer: TileMapLayer, floor_index: int) -> void:
	if _edge_grid != null and _edge_grid.edge_changed.is_connected(_on_edge_grid_changed):
		_edge_grid.edge_changed.disconnect(_on_edge_grid_changed)
	_edge_grid = grid
	_grid_layer = reference_layer
	_edge_floor_index = floor_index
	_last_fov_cell = Vector2i(2147483647, 2147483647)
	if _edge_grid != null:
		_edge_grid.edge_changed.connect(_on_edge_grid_changed)


func _exit_tree() -> void:
	if _edge_grid != null and _edge_grid.edge_changed.is_connected(_on_edge_grid_changed):
		_edge_grid.edge_changed.disconnect(_on_edge_grid_changed)


func _physics_process(_delta: float) -> void:
	if GameState.debug_mode:
		_update_cone_polygon()
		queue_redraw()
	elif not _cone_points.is_empty():
		_cone_points = PackedVector2Array()
		queue_redraw()


func set_look_direction(world_dir: Vector2) -> void:
	if not world_dir.is_zero_approx():
		look_angle = world_dir.angle()


func can_see_point(target_world_pos: Vector2, exclude_rids: Array[RID] = []) -> bool:
	var delta: Vector2 = target_world_pos - global_position
	var dist: float = delta.length()
	if dist > vision_range:
		return false

	if dist > close_awareness_radius:
		var angle_diff: float = absf(wrapf(delta.angle() - look_angle, -PI, PI))
		if angle_diff > deg_to_rad(fov_degrees * 0.5):
			return false
	if _edge_grid != null and _grid_layer != null:
		var from_cell: Vector2i = _grid_layer.local_to_map(_grid_layer.to_local(global_position))
		var to_cell: Vector2i = _grid_layer.local_to_map(_grid_layer.to_local(target_world_pos))
		_update_field_of_view(from_cell)
		if not _field_of_view.is_visible(to_cell.x, to_cell.y):
			return false
		if not has_edge_line_of_sight(from_cell, to_cell):
			return false

	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position,
		target_world_pos,
		32, # Layer 6: Vision_Occluders
		exclude_rids
	)
	var hit: Dictionary = space.intersect_ray(query)
	return hit.is_empty()


func is_cell_visible(cell: Vector2i) -> bool:
	if _edge_grid == null or _grid_layer == null:
		return false
	var origin: Vector2i = _grid_layer.local_to_map(_grid_layer.to_local(global_position))
	_update_field_of_view(origin)
	return _field_of_view.is_visible(cell.x, cell.y)


func _update_field_of_view(origin: Vector2i) -> void:
	if origin == _last_fov_cell or _edge_grid == null:
		return
	var radius: int = maxi(1, ceili(vision_range / IsoConfig.TILE_H))
	_field_of_view.compute(_edge_grid, origin.x, origin.y, radius, _edge_floor_index)
	_last_fov_cell = origin


func _on_edge_grid_changed(cell: Vector2i, changed_floor: int, _mask: int) -> void:
	if changed_floor == _edge_floor_index:
		_last_fov_cell = Vector2i(2147483647, 2147483647)


func has_edge_line_of_sight(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	return VisionComponent.line_of_sight(_edge_grid, from_cell, to_cell, _edge_floor_index)


## Bresenham de celdas contra los muros de EdgeGrid. Estático para reutilizarlo
## desde sistemas que no tienen un VisionComponent (p. ej., testigos de delito).
static func line_of_sight(
	grid: EdgeGrid,
	from_cell: Vector2i,
	to_cell: Vector2i,
	floor_index: int = 0
) -> bool:
	if grid == null:
		return true
	var x: int = from_cell.x
	var y: int = from_cell.y
	var dx: int = absi(to_cell.x - from_cell.x)
	var dy: int = absi(to_cell.y - from_cell.y)
	var sx: int = 1 if from_cell.x < to_cell.x else -1
	var sy: int = 1 if from_cell.y < to_cell.y else -1
	var error: int = dx - dy
	while x != to_cell.x or y != to_cell.y:
		var doubled_error: int = error * 2
		var next_x: int = x
		var next_y: int = y
		if doubled_error > -dy:
			error -= dy
			next_x += sx
		if doubled_error < dx:
			error += dx
			next_y += sy
		if grid.blocks_sight(x, y, next_x, next_y, floor_index):
			return false
		x = next_x
		y = next_y
	return true


func _update_cone_polygon() -> void:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var half_rad: float = deg_to_rad(fov_degrees * 0.5)
	var points: PackedVector2Array = PackedVector2Array([Vector2.ZERO])

	for i: int in range(ray_count + 1):
		var t: float = float(i) / float(ray_count)
		var ray_angle: float = look_angle - half_rad + (t * half_rad * 2.0)
		var ray_end: Vector2 = global_position + Vector2.from_angle(ray_angle) * vision_range
		var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			global_position,
			ray_end,
			32 # Layer 6: Vision_Occluders
		)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			points.append(to_local(ray_end))
		else:
			points.append(to_local(hit["position"]))

	_cone_points = points


func _draw() -> void:
	if GameState.debug_mode and _cone_points.size() >= 3:
		draw_colored_polygon(_cone_points, Color(0.3, 0.9, 0.45, 0.18))
		draw_arc(Vector2.ZERO, close_awareness_radius, 0.0, TAU, 24, Color(0.3, 0.9, 0.45, 0.35), 1.5)
