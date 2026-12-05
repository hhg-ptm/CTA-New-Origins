class_name RoomGrid
extends RefCounted
## Flood-fills a 2D grid to assign room_id and building_id to each cell.
##
## Input: a 2D array of booleans (true = wall/blocked, false = walkable).
## Cells reachable from the border are "exterior" (room_id = -1).
## Other walkable cells get positive room_ids (connected components).

var width: int = 0
var height: int = 0
var world_bounds: Rect2i = Rect2i()
var floor_index: int = 0
var room_id: Array = []       # 2D array of ints (-1 exterior, 0+ interior room)
var building_id: Array = []   # 2D array of ints (-1 exterior, 0+ building)
var is_interior: Array = []   # 2D array of bools
## EdgeGrid reference for queries (blocked light, vision, etc.)
var edge_grid: EdgeGrid = null


func _init(w: int = 0, h: int = 0) -> void:
	setup(w, h)


func setup(w: int, h: int) -> void:
	width = w
	height = h
	room_id.clear()
	building_id.clear()
	is_interior.clear()
	for y in range(h):
		var row_r: Array[int] = []
		var row_b: Array[int] = []
		var row_i: Array[bool] = []
		for x in range(w):
			row_r.append(-2)  # unvisited
			row_b.append(-1)
			row_i.append(false)
		room_id.append(row_r)
		building_id.append(row_b)
		is_interior.append(row_i)


## Flood-fills from `walls` (2D bool array). True = blocked cell.
func compute(walls: Array) -> void:
	if walls.is_empty():
		return
	height = walls.size()
	width = (walls[0] as Array).size() if walls[0] is Array else 0
	setup(width, height)

	# 1) Mark all walkable cells reachable from border as exterior (-1).
	var visited: Array = []
	for y in range(height):
		var row: Array[bool] = []
		for x in range(width):
			row.append(false)
		visited.append(row)

	var queue: Array[Vector2i] = []
	# Seed border walkable cells.
	for x in range(width):
		if not bool(walls[0][x]):
			queue.append(Vector2i(x, 0))
			visited[0][x] = true
		if not bool(walls[height - 1][x]):
			queue.append(Vector2i(x, height - 1))
			visited[height - 1][x] = true
	for y in range(height):
		if not bool(walls[y][0]):
			if not visited[y][0]:
				queue.append(Vector2i(0, y))
				visited[y][0] = true
		if not bool(walls[y][width - 1]):
			if not visited[y][width - 1]:
				queue.append(Vector2i(width - 1, y))
				visited[y][width - 1] = true

	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		room_id[cell.y][cell.x] = -1  # exterior
		is_interior[cell.y][cell.x] = false
		for d: Vector2i in dirs:
			var nx: int = cell.x + d.x
			var ny: int = cell.y + d.y
			if nx < 0 or ny < 0 or nx >= width or ny >= height:
				continue
			if visited[ny][nx]:
				continue
			if bool(walls[ny][nx]):
				continue
			visited[ny][nx] = true
			queue.append(Vector2i(nx, ny))

	# 2) Remaining unvisited walkable cells are interior -> assign room ids.
	var next_room: int = 0
	for y in range(height):
		for x in range(width):
			if bool(walls[y][x]):
				room_id[y][x] = -3  # wall
				continue
			if visited[y][x]:
				continue
			# Flood fill this interior component.
			var comp_queue: Array[Vector2i] = [Vector2i(x, y)]
			visited[y][x] = true
			while not comp_queue.is_empty():
				var c: Vector2i = comp_queue.pop_front()
				room_id[c.y][c.x] = next_room
				is_interior[c.y][c.x] = true
				for d: Vector2i in dirs:
					var nx: int = c.x + d.x
					var ny: int = c.y + d.y
					if nx < 0 or ny < 0 or nx >= width or ny >= height:
						continue
					if visited[ny][nx]:
						continue
					if bool(walls[ny][nx]):
						continue
					visited[ny][nx] = true
					comp_queue.append(Vector2i(nx, ny))
			next_room += 1

	# building_id: for now, each room is its own building (simplify).
	for y in range(height):
		for x in range(width):
			if is_interior[y][x]:
				building_id[y][x] = room_id[y][x]


## Flood-fills across open cell boundaries in EdgeGrid. Door/window state is
## ignored so opening a door does not make the room classification flicker.
func compute_from_edge_grid(edge_grid: EdgeGrid, bounds: Rect2i, z: int = 0) -> void:
	world_bounds = bounds
	floor_index = z
	self.edge_grid = edge_grid
	setup(bounds.size.x, bounds.size.y)
	if edge_grid == null or width <= 0 or height <= 0:
		return
	var visited: Array = []
	for y in range(height):
		var row: Array[bool] = []
		for x in range(width):
			row.append(false)
		visited.append(row)
	var queue: Array[Vector2i] = []
	for x in range(width):
		_enqueue_exterior(Vector2i(x, 0), visited, queue)
		_enqueue_exterior(Vector2i(x, height - 1), visited, queue)
	for y in range(height):
		_enqueue_exterior(Vector2i(0, y), visited, queue)
		_enqueue_exterior(Vector2i(width - 1, y), visited, queue)
	_flood_edge_component(edge_grid, visited, queue, -1)
	var next_room: int = 0
	for y in range(height):
		for x in range(width):
			if visited[y][x]:
				continue
			queue.append(Vector2i(x, y))
			visited[y][x] = true
			_flood_edge_component(edge_grid, visited, queue, next_room)
			next_room += 1


func _enqueue_exterior(cell: Vector2i, visited: Array, queue: Array[Vector2i]) -> void:
	if visited[cell.y][cell.x]:
		return
	visited[cell.y][cell.x] = true
	queue.append(cell)


func _flood_edge_component(edge_grid: EdgeGrid, visited: Array, queue: Array[Vector2i], component_id: int) -> void:
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var cursor: int = 0
	while cursor < queue.size():
		var cell: Vector2i = queue[cursor]
		cursor += 1
		room_id[cell.y][cell.x] = component_id
		is_interior[cell.y][cell.x] = component_id >= 0
		building_id[cell.y][cell.x] = component_id
		for direction: Vector2i in dirs:
			var neighbor: Vector2i = cell + direction
			if neighbor.x < 0 or neighbor.y < 0 or neighbor.x >= width or neighbor.y >= height:
				continue
			if visited[neighbor.y][neighbor.x] or _has_room_boundary(edge_grid, cell, direction):
				continue
			visited[neighbor.y][neighbor.x] = true
			queue.append(neighbor)
	queue.clear()


func _has_room_boundary(edge_grid: EdgeGrid, local_cell: Vector2i, direction: Vector2i) -> bool:
	var cell: Vector2i = world_bounds.position + local_cell
	var edge_cell: Vector2i = cell
	var flags: int
	if direction == Vector2i(0, -1):
		flags = EdgeGrid.WALL_N | EdgeGrid.DOOR_N | EdgeGrid.WINDOW_N
	elif direction == Vector2i(0, 1):
		edge_cell.y += 1
		flags = EdgeGrid.WALL_N | EdgeGrid.DOOR_N | EdgeGrid.WINDOW_N
	elif direction == Vector2i(-1, 0):
		flags = EdgeGrid.WALL_W | EdgeGrid.DOOR_W | EdgeGrid.WINDOW_W
	else:
		edge_cell.x += 1
		flags = EdgeGrid.WALL_W | EdgeGrid.DOOR_W | EdgeGrid.WINDOW_W
	return (edge_grid.get_edges(edge_cell.x, edge_cell.y, floor_index) & flags) != 0


func get_room(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= width or y >= height:
		return -3
	return room_id[y][x]


func is_interior_cell(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= width or y >= height:
		return false
	return is_interior[y][x]


func get_room_at_world_cell(cell: Vector2i) -> int:
	return get_room(cell.x - world_bounds.position.x, cell.y - world_bounds.position.y)


func is_interior_world_cell(cell: Vector2i) -> bool:
	return is_interior_cell(cell.x - world_bounds.position.x, cell.y - world_bounds.position.y)
