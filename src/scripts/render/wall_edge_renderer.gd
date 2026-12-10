class_name WallEdgeRenderer
extends RefCounted
## Creates independently sorted Sprite2D wall faces while keeping their data per edge.

const WallTextureFactory = preload("res://scripts/render/wall_texture_factory.gd")

var _grid: EdgeGrid
var _reference_layer: TileMapLayer
var _floor_index: int = 0
var _sort_parent: Node2D
var _walls_n: Node2D
var _walls_w: Node2D
var _pieces_n: Array[Polygon2D] = []
var _pieces_w: Array[Polygon2D] = []
var _cutaway_material: Material


func configure(grid: EdgeGrid, reference_layer: TileMapLayer, floor_index: int, sort_parent: Node2D) -> void:
	_grid = grid
	_reference_layer = reference_layer
	_floor_index = floor_index
	_sort_parent = sort_parent
	_walls_n = _ensure_layer("WallsN")
	_walls_w = _ensure_layer("WallsW")
	# YSortRoot already carries the floor's Z-band (floor_index * FLOOR_Z_STRIDE).
	# Keeping WallsN/W at z_index = 0 lets Godot merge their Y-sort with Player
	# and furniture on every floor, including Floor 1+.
	_walls_n.z_index = 0
	_walls_w.z_index = 0
	_rebuild()
	if not _grid.edge_changed.is_connected(_on_grid_edge_changed):
		_grid.edge_changed.connect(_on_grid_edge_changed)
	if sort_parent.get_parent() is FloorLevel:
		var level: FloorLevel = sort_parent.get_parent() as FloorLevel
		set_cutaway_material(level.get_wall_cutaway_material())


func dispose() -> void:
	if _grid != null and _grid.edge_changed.is_connected(_on_grid_edge_changed):
		_grid.edge_changed.disconnect(_on_grid_edge_changed)
	_grid = null


func set_edge_walls_visible(enabled: bool) -> void:
	_walls_n.visible = enabled
	_walls_w.visible = enabled


func set_cutaway_material(material: Material) -> void:
	_cutaway_material = material
	_walls_n.material = material
	_walls_w.material = material
	for piece: Polygon2D in _pieces_n + _pieces_w:
		piece.material = material


func get_edge_piece_count() -> int:
	return _pieces_n.size() + _pieces_w.size()


func _ensure_layer(layer_name: String) -> Node2D:
	var existing: Node = _sort_parent.get_node_or_null(layer_name)
	if existing is Node2D:
		return existing as Node2D
	var layer: Node2D = Node2D.new()
	layer.name = layer_name
	layer.y_sort_enabled = true
	_sort_parent.add_child(layer)
	return layer


func _rebuild() -> void:
	for piece: Polygon2D in _pieces_n + _pieces_w:
		if is_instance_valid(piece):
			piece.queue_free()
	_pieces_n.clear()
	_pieces_w.clear()
	if _grid == null or _reference_layer == null or _sort_parent == null:
		return
	var used: Rect2i = _reference_layer.get_used_rect().grow(1)
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var cell: Vector2i = Vector2i(x, y)
			var mask: int = _grid.get_edges(x, y, _floor_index)
			_add_edge_if_present(cell, mask, WallTextureFactory.Side.NORTH)
			_add_edge_if_present(cell, mask, WallTextureFactory.Side.WEST)


func _add_edge_if_present(cell: Vector2i, mask: int, side: int) -> void:
	var wall_flag: int = EdgeGrid.WALL_N if side == WallTextureFactory.Side.NORTH else EdgeGrid.WALL_W
	var door_flag: int = EdgeGrid.DOOR_N if side == WallTextureFactory.Side.NORTH else EdgeGrid.DOOR_W
	var window_flag: int = EdgeGrid.WINDOW_N if side == WallTextureFactory.Side.NORTH else EdgeGrid.WINDOW_W
	if (mask & (wall_flag | door_flag | window_flag)) == 0:
		return
	var kind: int = WallTextureFactory.PieceKind.STRAIGHT
	if (mask & door_flag) != 0:
		var open_flag: int = EdgeGrid.DOOR_OPEN_N if side == WallTextureFactory.Side.NORTH else EdgeGrid.DOOR_OPEN_W
		kind = WallTextureFactory.PieceKind.DOOR_OPEN if (mask & (EdgeGrid.DOOR_OPEN | open_flag)) != 0 else WallTextureFactory.PieceKind.DOOR_CLOSED
	elif (mask & window_flag) != 0:
		kind = WallTextureFactory.PieceKind.WINDOW
	_add_piece(cell, side, kind)


func _add_piece(cell: Vector2i, side: int, kind: int) -> void:
	var texture: ImageTexture = WallTextureFactory.create_piece(kind, side)
	var center: Vector2 = _reference_layer.map_to_local(cell)
	var sort_anchor: Vector2
	var collection: Array[Polygon2D]
	var layer: Node2D
	var side_name: String
	if side == WallTextureFactory.Side.NORTH:
		sort_anchor = center + Vector2(IsoConfig.HALF_W * 0.5, -IsoConfig.HALF_H * 0.5)
		collection = _pieces_n
		side_name = "WallsN"
		layer = _walls_n
	else:
		sort_anchor = center + Vector2(-IsoConfig.HALF_W * 0.5, -IsoConfig.HALF_H * 0.5)
		collection = _pieces_w
		side_name = "WallsW"
		layer = _walls_w
	var piece: Polygon2D = Polygon2D.new()
	piece.name = "%s_%d_%d" % [side_name, cell.x, cell.y]
	piece.texture = texture
	piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	piece.material = _cutaway_material
	piece.position = sort_anchor
	# El z lo aporta la capa WallsN/W (floor_index * 10). Si la pieza repite
	# ese z, se acumula a 20 * floor_index y adelanta a los tejados.
	piece.z_index = 0
	piece.add_to_group(side_name)
	piece.set_meta("edge_cell", cell)
	piece.set_meta("tile_texture_origin", Vector2i(64, -96) if side == WallTextureFactory.Side.NORTH else Vector2i(0, -96))
	piece.set_meta("tile_y_sort_origin", -16)
	piece.set_meta("piece_kind", kind)
	if side == WallTextureFactory.Side.NORTH:
		piece.polygon = PackedVector2Array([Vector2(-32.0, -208.0), Vector2(32.0, -176.0), Vector2(32.0, 16.0), Vector2(-32.0, -16.0)])
	else:
		piece.polygon = PackedVector2Array([Vector2(-32.0, -176.0), Vector2(32.0, -208.0), Vector2(32.0, -16.0), Vector2(-32.0, 16.0)])
	piece.uv = PackedVector2Array([Vector2(0.0, 0.0), Vector2(128.0, 0.0), Vector2(128.0, 256.0), Vector2(0.0, 256.0)])
	layer.add_child(piece)
	collection.append(piece)


func _on_grid_edge_changed(cell: Vector2i, changed_floor: int, _mask: int) -> void:
	if changed_floor != _floor_index:
		return
	_refresh_edge_piece(cell, WallTextureFactory.Side.NORTH)
	_refresh_edge_piece(cell, WallTextureFactory.Side.WEST)


func _refresh_edge_piece(cell: Vector2i, side: int) -> void:
	var collection: Array[Polygon2D] = _pieces_n if side == WallTextureFactory.Side.NORTH else _pieces_w
	var prefix: String = "WallsN_" if side == WallTextureFactory.Side.NORTH else "WallsW_"
	var target_name: String = "%s%d_%d" % [prefix, cell.x, cell.y]
	for i in range(collection.size() - 1, -1, -1):
		var existing: Polygon2D = collection[i]
		if existing.name == target_name:
			existing.get_parent().remove_child(existing)
			existing.queue_free()
			collection.remove_at(i)
	var mask: int = _grid.get_edges(cell.x, cell.y, _floor_index)
	_add_edge_if_present(cell, mask, side)
