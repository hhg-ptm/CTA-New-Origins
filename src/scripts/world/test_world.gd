extends Node2D
## Phase 3 multi-floor isometric test arena with building interior, roof hiding,
## wall cutaway shader, doors, windows, and stairs between Floor 0 and Floor 1.

const GRID_HALF_SIZE: int = 12

const DOOR_SCENE: PackedScene = preload("res://scenes/world/door.tscn")
const WINDOW_SCENE: PackedScene = preload("res://scenes/world/window.tscn")
const STAIRS_SCENE: PackedScene = preload("res://scenes/world/stairs.tscn")
const PLAYER_SCENE: PackedScene = preload("res://scenes/entities/player.tscn")
const WORLD_ITEM_SCENE: PackedScene = preload("res://scenes/world/world_item.tscn")
const CUTAWAY_SHADER: Shader = preload("res://shaders/wall_cutaway.gdshader")
const WALL_EDGE_RENDERER_SCRIPT: Script = preload("res://scripts/render/wall_edge_renderer.gd")
const EDGE_COLLISION_SCRIPT: Script = preload("res://scripts/systems/edge_collision_layer.gd")
const EDGE_PATHFINDER_SCRIPT: Script = preload("res://scripts/systems/edge_pathfinder.gd")
const LIGHT_RENDERER_SCRIPT: Script = preload("res://scripts/systems/light_renderer.gd")
const VIEWPORT_POOL_SCRIPT: Script = preload("res://scripts/render/character_viewport_pool.gd")
const POST_PROCESS_SCRIPT: Script = preload("res://scripts/systems/post_process.gd")
const HUD_SCRIPT: Script = preload("res://scripts/ui/hud.gd")

var _player: PlayerController
var _floor_0: FloorLevel
var _floor_1: FloorLevel
var _edge_grid: EdgeGrid = null
var _edge_overlay: DebugEdgeOverlay = null
var _wall_edge_renderers: Array[RefCounted] = []
var _edge_collision_layers: Array[RefCounted] = []
var _edge_pathfinders: Array[RefCounted] = []
var _edge_walls_enabled: bool = false
var _last_active_floor: int = -1
var _room_grid_refresh_queued: bool = false
var _viewport_pool: Node = null

@onready var _floor_manager: FloorManager = $FloorManager
@onready var _chunk_streamer: ChunkStreamer = $ChunkStreamer
@onready var _light_renderer: Node2D = $LightRenderer


func _exit_tree() -> void:
	for renderer: RefCounted in _wall_edge_renderers:
		renderer.call("dispose")
	for collision_layer: RefCounted in _edge_collision_layers:
		collision_layer.call("dispose")
	for pathfinder: RefCounted in _edge_pathfinders:
		pathfinder.call("dispose")


func _ready() -> void:
	StartupProfiler.mark("test_world_ready_start")
	# Loading label for first-run generation.
	var loading_layer: CanvasLayer = CanvasLayer.new()
	var loading_label: Label = Label.new()
	loading_label.text = "Generando texturas (solo la primera vez)…"
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loading_label.anchors_preset = Control.PRESET_FULL_RECT
	loading_layer.add_child(loading_label)
	add_child(loading_layer)
	await get_tree().process_frame
	var tileset: TileSet = await IsoTileSetFactory.create_textured_placeholder_tileset_async(get_tree())
	StartupProfiler.mark("tileset_created")
	await get_tree().process_frame
	loading_layer.queue_free()

	_floor_0 = FloorLevel.new(0)
	_floor_0.setup_layers(tileset, CUTAWAY_SHADER)
	StartupProfiler.mark("floor0_setup")
	_floor_manager.register_floor(_floor_0)

	_floor_1 = FloorLevel.new(1)
	_floor_1.setup_layers(tileset, CUTAWAY_SHADER)
	StartupProfiler.mark("floor1_setup")
	_floor_manager.register_floor(_floor_1)

	_edge_grid = EdgeGrid.new()
	_build_ground_and_plaza(_floor_0)
	_build_two_story_house()
	_build_fictional_bar()
	_spawn_street_lamps()

	# K1.6: CharacterViewport pool para jugador y NPCs.
	# Debe existir ANTES de instanciar al jugador para que su sprite use el pool.
	# En headless, no crear pool para evitar timeouts en tests.
	if DisplayServer.get_name() != "headless":
		_viewport_pool = VIEWPORT_POOL_SCRIPT.new()
		_viewport_pool.name = "ViewportPool"
		add_child(_viewport_pool)

	_player = PLAYER_SCENE.instantiate() as PlayerController
	_player.global_position = _floor_0.ground_layer.map_to_local(Vector2i(-1, 2))
	_floor_manager.bind_player(_player, 0)

	_chunk_streamer.setup(_floor_0.ground_layer, _floor_0.walls_layer, _edge_grid, 0)
	_chunk_streamer.update_around_world_pos(_player.global_position)
	_chunk_streamer.chunk_loaded.connect(_on_streamed_chunk_walls_changed)
	_chunk_streamer.chunk_unloaded.connect(_on_streamed_chunk_walls_changed)

	EventBus.item_drop_requested.connect(_on_item_drop_requested)
	_spawn_world_items()
	_spawn_survival_props()
	_spawn_vehicles()
	_spawn_npcs_and_shops()
	var perception: PerceptionSystem = get_node_or_null("Perception") as PerceptionSystem
	if perception != null:
		perception.setup(_player, _floor_manager)

	# K1.5: LightRenderer para iluminación global desde LightGrid
	# En headless, desactivar para evitar timeouts en tests.
	if DisplayServer.get_name() != "headless" and _light_renderer != null and _light_renderer.has_method("setup"):
		_light_renderer.call("setup", _floor_manager)

	# K1.7: PostProcess (viñeta, grano, color grading, bloom)
	# En headless, no crear para evitar problemas.
	if DisplayServer.get_name() != "headless":
		var post_process: Node = POST_PROCESS_SCRIPT.new()
		post_process.name = "PostProcess"
		add_child(post_process)

	# K1.8: HUD principal
	var hud: Node = HUD_SCRIPT.new()
	hud.name = "HUD"
	add_child(hud)
	hud.call("bind_player", _player)
	# Pasar HUD al jugador para acciones temporizadas.
	_player.set_hud(hud)

	StartupProfiler.mark("test_world_ready_done")

	# Convert remaining hand-authored/old wall tiles; generated interiors already
	# wrote their partition edges directly into EdgeGrid.
	LegacyWallAdapter.convert(
		_floor_0.walls_layer,
		_edge_grid,
		0,
		[_floor_0.roof_layer, _floor_1.roof_layer]
	)
	LegacyWallAdapter.convert_doors_and_windows(_floor_0.y_sort_root, _edge_grid, _floor_0, 0)
	LegacyWallAdapter.convert(_floor_1.walls_layer, _edge_grid, 1, [_floor_1.roof_layer])
	LegacyWallAdapter.convert_doors_and_windows(_floor_1.y_sort_root, _edge_grid, _floor_1, 1)
	_rebuild_room_grids()
	_edge_grid.edge_structure_changed.connect(_on_edge_grid_room_data_changed)
	for level: FloorLevel in [_floor_0, _floor_1]:
		var renderer: RefCounted = WALL_EDGE_RENDERER_SCRIPT.new() as RefCounted
		renderer.configure(_edge_grid, level.ground_layer, level.floor_index, level.y_sort_root)
		renderer.call("set_edge_walls_visible", false)
		_wall_edge_renderers.append(renderer)
		var edge_collision: RefCounted = EDGE_COLLISION_SCRIPT.new() as RefCounted
		edge_collision.configure(_edge_grid, level.ground_layer, level.floor_index, level)
		_edge_collision_layers.append(edge_collision)
		var pathfinder: RefCounted = EDGE_PATHFINDER_SCRIPT.new() as RefCounted
		pathfinder.configure(_edge_grid, level.floor_index, level.ground_layer.get_used_rect().grow(1))
		_edge_pathfinders.append(pathfinder)
	_player.get_node("VisionComponent").configure_edge_grid(_edge_grid, _floor_0.ground_layer, 0)
	# Los testigos de delito usan el mismo EdgeGrid: sin línea de visión (muro
	# de por medio) el NPC no ve el delito aunque esté cerca.
	CrimeManager.set_witness_line_of_sight(_witness_line_of_sight)
	_floor_0.set_edge_collision_mode(false)
	_floor_1.set_edge_collision_mode(false)
	_edge_overlay = DebugEdgeOverlay.new()
	_edge_overlay.edge_grid = _edge_grid
	_edge_overlay.reference_layer = _floor_0.ground_layer
	_edge_overlay.enabled = false
	_floor_0.y_sort_root.add_child(_edge_overlay)
	# El modo de aristas es el sistema visual nuevo (altura de planta 192 px y
	# muros finos); legacy queda detrás de la tecla 7 para comparar. Arrancar en
	# legacy dejaba el tejado a 192 px sobre muros de 128 px: flotaba.
	set_edge_walls_enabled(true)
	if OS.get_environment("CAPTURE_EDGE_MODE") == "1":
		GameState.debug_mode = true

	# Dump edges for diagnosis (K1.3a-bis).
	_dump_edges_v2(Rect2i(0, -6, 9, 7), "CASA")
	_dump_edges_v2(Rect2i(-13, -6, 7, 7), "BAR")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_6:
			if _edge_overlay != null:
				_edge_overlay.enabled = not _edge_overlay.enabled
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_7:
			set_edge_walls_enabled(not _edge_walls_enabled)
			get_viewport().set_input_as_handled()


func set_edge_walls_enabled(enabled: bool) -> void:
	_edge_walls_enabled = enabled
	var active_floor: int = _floor_manager.get_active_floor_index()
	for i in range(_wall_edge_renderers.size()):
		_wall_edge_renderers[i].call("set_edge_walls_visible", enabled)
		_edge_collision_layers[i].call("set_enabled", enabled and i == active_floor)
	for level: FloorLevel in [_floor_0, _floor_1]:
		level.walls_layer.visible = not enabled
		level.set_edge_collision_mode(enabled)
	print("[WallMode] ", "aristas" if enabled else "legacy", " pieces=", _get_wall_edge_piece_count())


func get_wall_rendering_mode() -> String:
	return "aristas" if _edge_walls_enabled else "legacy"


func _get_wall_edge_piece_count() -> int:
	var count: int = 0
	for renderer: RefCounted in _wall_edge_renderers:
		count += int(renderer.call("get_edge_piece_count"))
	return count


func _process(_delta: float) -> void:
	if _player != null:
		_chunk_streamer.update_around_world_pos(_player.global_position)
		var active_floor: int = _floor_manager.get_active_floor_index()
		if active_floor != _last_active_floor:
			_last_active_floor = active_floor
			for i in range(_edge_collision_layers.size()):
				_edge_collision_layers[i].call("set_enabled", _edge_walls_enabled and i == active_floor)
			if active_floor == 0 or active_floor == 1:
				var level: FloorLevel = _floor_0 if active_floor == 0 else _floor_1
				_player.get_node("VisionComponent").configure_edge_grid(_edge_grid, level.ground_layer, active_floor)


func _on_streamed_chunk_walls_changed(_chunk_coords: Vector2i) -> void:
	if _edge_grid == null or _floor_0 == null:
		return
	# Rebuild only the adapter-owned compatibility contribution. Direct generator
	# and streamed OSM edges remain independently owned in EdgeGrid.
	LegacyWallAdapter.convert(_floor_0.walls_layer, _edge_grid, 0, [_floor_0.roof_layer, _floor_1.roof_layer])
	_queue_room_grid_refresh()
	for i in range(_edge_pathfinders.size()):
		var level: FloorLevel = _floor_0 if i == 0 else _floor_1
		_edge_pathfinders[i].call("extend_bounds", level.ground_layer.get_used_rect().grow(1))


func _create_interior_zone(level: FloorLevel, footprint: Rect2i, roof_target: CanvasItem, zone_name: String) -> void:
	var zone: InteriorZone = InteriorZone.new()
	zone.name = zone_name
	zone.floor_index = level.floor_index
	zone.roof_target = roof_target
	zone.ground_layer = level.ground_layer
	zone.footprint = footprint
	var polygon: CollisionPolygon2D = CollisionPolygon2D.new()
	var max_x: int = footprint.end.x - 1
	var max_y: int = footprint.end.y - 1
	var tl: Vector2 = level.ground_layer.map_to_local(footprint.position) + Vector2(0.0, -IsoMath.HALF_HEIGHT)
	var tr: Vector2 = level.ground_layer.map_to_local(Vector2i(max_x, footprint.position.y)) + Vector2(IsoMath.HALF_WIDTH, 0.0)
	var br: Vector2 = level.ground_layer.map_to_local(Vector2i(max_x, max_y)) + Vector2(0.0, IsoMath.HALF_HEIGHT)
	var bl: Vector2 = level.ground_layer.map_to_local(Vector2i(footprint.position.x, max_y)) + Vector2(-IsoMath.HALF_WIDTH, 0.0)
	polygon.polygon = PackedVector2Array([tl, tr, br, bl])
	zone.add_child(polygon)
	level.add_child(zone)


func _queue_room_grid_refresh() -> void:
	if _room_grid_refresh_queued:
		return
	_room_grid_refresh_queued = true
	call_deferred("_rebuild_room_grids")


func _on_edge_grid_room_data_changed(_cell: Vector2i, _floor_index: int) -> void:
	_queue_room_grid_refresh()


func _rebuild_room_grids() -> void:
	_room_grid_refresh_queued = false
	if _edge_grid == null or _floor_0 == null or _floor_1 == null:
		return
	for level: FloorLevel in [_floor_0, _floor_1]:
		level.rebuild_room_grid(_edge_grid)
		for child: Node in level.get_children():
			if child is InteriorZone:
				(child as InteriorZone).room_grid = level.room_grid


func _spawn_street_lamps() -> void:
	var lamp_coords: Array[Vector2i] = [Vector2i(-3, -2), Vector2i(-3, 4), Vector2i(4, 3)]
	for coords: Vector2i in lamp_coords:
		var lamp: StreetLamp = StreetLamp.new()
		lamp.position = _floor_0.ground_layer.map_to_local(coords)
		_floor_0.y_sort_root.add_child(lamp)


func _build_ground_and_plaza(level: FloorLevel) -> void:
	for x: int in range(-GRID_HALF_SIZE, GRID_HALF_SIZE + 1):
		for y: int in range(-GRID_HALF_SIZE, GRID_HALF_SIZE + 1):
			var coords: Vector2i = Vector2i(x, y)
			var material: String = "sidewalk"
			if x >= -6 and x <= -4:
				material = "asphalt"
			elif x >= 5 and y >= -4 and y <= 4:
				material = "grass"
			GroundPainter.paint(level.ground_layer, coords, material)


func get_loaded_chunk_count() -> int:
	return _chunk_streamer.get_loaded_chunk_count()


func _build_two_story_house() -> void:
	# House footprint: x in [1..6], y in [-5..-1]
	var min_x: int = 1
	var max_x: int = 6
	var min_y: int = -5
	var max_y: int = -1

	# Floor 0 & Floor 1 interior wood flooring
	for x: int in range(min_x, max_x + 1):
		for y: int in range(min_y, max_y + 1):
			var coords: Vector2i = Vector2i(x, y)
			_floor_0.ground_layer.set_cell(coords, IsoTileSetFactory.SOURCE_ARCH, IsoTileSetFactory.TILE_WOOD_FLOOR)
			_floor_1.ground_layer.set_cell(coords, IsoTileSetFactory.SOURCE_ARCH, IsoTileSetFactory.TILE_WOOD_FLOOR)
			_floor_1.roof_layer.set_cell(coords, IsoTileSetFactory.SOURCE_ARCH, IsoTileSetFactory.TILE_ROOF)

	# Floor 0 perimeter walls (leaving door at (3, -1) and window at (5, -1))
	for x: int in range(min_x, max_x + 1):
		_floor_0.walls_layer.set_cell(Vector2i(x, min_y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)
		if x != 3 and x != 5:
			_floor_0.walls_layer.set_cell(Vector2i(x, max_y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)
	for y: int in range(min_y + 1, max_y):
		_floor_0.walls_layer.set_cell(Vector2i(min_x, y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)
		_floor_0.walls_layer.set_cell(Vector2i(max_x, y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)

	# Floor 1 perimeter walls
	for x: int in range(min_x, max_x + 1):
		_floor_1.walls_layer.set_cell(Vector2i(x, min_y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)
		if x != 4:
			_floor_1.walls_layer.set_cell(Vector2i(x, max_y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)
	for y: int in range(min_y + 1, max_y):
		_floor_1.walls_layer.set_cell(Vector2i(min_x, y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)
		_floor_1.walls_layer.set_cell(Vector2i(max_x, y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)

	# Door at Floor 0 (3, -1)
	var door: DoorInteractable = DOOR_SCENE.instantiate() as DoorInteractable
	door.floor_index = 0
	door.wall_side = Interactable.WallSide.SOUTH
	door.position = _floor_0.ground_layer.map_to_local(Vector2i(3, max_y))
	_floor_0.y_sort_root.add_child(door)

	# Window at Floor 0 (5, -1) and Floor 1 (4, -1)
	var win0: WindowInteractable = WINDOW_SCENE.instantiate() as WindowInteractable
	win0.floor_index = 0
	win0.wall_side = Interactable.WallSide.SOUTH
	win0.position = _floor_0.ground_layer.map_to_local(Vector2i(5, max_y))
	_floor_0.y_sort_root.add_child(win0)

	var win1: WindowInteractable = WINDOW_SCENE.instantiate() as WindowInteractable
	win1.floor_index = 1
	win1.wall_side = Interactable.WallSide.SOUTH
	win1.position = _floor_1.ground_layer.map_to_local(Vector2i(4, max_y))
	_floor_1.y_sort_root.add_child(win1)

	# Rampa física de tres celdas: (2,-2) entrada -> (2,-4) salida. Se recorre
	# caminando; al llegar al extremo cambia de planta sin pulsar [E]. Las
	# celdas ya tienen suelo de madera: la escalera real la dibuja el nodo
	# StairsInteractable con peldaños isométricos, no una baldosa plana.
	var ramp_cells: Array[Vector2i] = [Vector2i(2, -2), Vector2i(2, -3), Vector2i(2, -4)]
	for ramp_cell: Vector2i in ramp_cells:
		_floor_0.ground_layer.set_cell(ramp_cell, IsoTileSetFactory.SOURCE_ARCH, IsoTileSetFactory.TILE_WOOD_FLOOR)
	# En la planta superior dejamos un hueco de escalera sobre el tramo: si el
	# suelo tapara los peldaños, la escalera se vería como una cinta bajo una
	# baldosa. La celda de salida (2,-4) conserva suelo como rellano; las dos
	# celdas inferiores se vacían de verdad (el relleno inicial ya las pintó).
	_floor_1.ground_layer.erase_cell(Vector2i(2, -3))
	_floor_1.ground_layer.erase_cell(Vector2i(2, -2))

	var stairs_up: StairsInteractable = STAIRS_SCENE.instantiate() as StairsInteractable
	stairs_up.name = "StairsUp"
	stairs_up.floor_index = 0
	stairs_up.target_floor = 1
	stairs_up.position = _floor_0.ground_layer.map_to_local(Vector2i(2, -2))
	stairs_up.exit_offset = _floor_0.ground_layer.map_to_local(Vector2i(2, -4)) - stairs_up.position
	_floor_0.y_sort_root.add_child(stairs_up)

	var stairs_down: StairsInteractable = STAIRS_SCENE.instantiate() as StairsInteractable
	stairs_down.name = "StairsDown"
	stairs_down.floor_index = 1
	stairs_down.target_floor = 0
	stairs_down.position = _floor_1.ground_layer.map_to_local(Vector2i(2, -4))
	stairs_down.exit_offset = _floor_1.ground_layer.map_to_local(Vector2i(2, -2)) - stairs_down.position
	_floor_1.y_sort_root.add_child(stairs_down)

	# InteriorZone for Floor 1 roof hiding
	var house_rect := Rect2i(Vector2i(min_x, min_y), Vector2i(max_x - min_x + 1, max_y - min_y + 1))
	_create_interior_zone(_floor_1, house_rect, _floor_1.roof_layer, "HouseUpperZone")
	_create_interior_zone(_floor_0, house_rect, _floor_1.roof_layer, "HouseGroundZone")

	# Procedural interior partitioning and furniture for both floors
	var house_interior: Rect2i = Rect2i(min_x + 1, min_y + 1, (max_x - min_x) - 1, (max_y - min_y) - 1)
	var reserved: Array[Vector2i] = [Vector2i(2, -4), Vector2i(2, -3), Vector2i(2, -2), Vector2i(3, -2)]
	InteriorGenerator.populate_floor(_floor_0, house_interior, InteriorGenerator.BuildingType.RESIDENTIAL, reserved, -1, _edge_grid)
	InteriorGenerator.populate_floor(_floor_1, house_interior, InteriorGenerator.BuildingType.RESIDENTIAL, reserved, -1, _edge_grid)


func _build_fictional_bar() -> void:
	# Fictional neighborhood bar across the street: x in [-12..-7], y in [-5..0]
	var min_x: int = -12
	var max_x: int = -7
	var min_y: int = -5
	var max_y: int = 0

	for x: int in range(min_x, max_x + 1):
		for y: int in range(min_y, max_y + 1):
			var coords: Vector2i = Vector2i(x, y)
			_floor_0.ground_layer.set_cell(coords, IsoTileSetFactory.SOURCE_ARCH, IsoTileSetFactory.TILE_WOOD_FLOOR)
			_floor_0.roof_layer.set_cell(coords, IsoTileSetFactory.SOURCE_ARCH, IsoTileSetFactory.TILE_ROOF)

	for x: int in range(min_x, max_x + 1):
		_floor_0.walls_layer.set_cell(Vector2i(x, min_y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)
		_floor_0.walls_layer.set_cell(Vector2i(x, max_y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)
	for y: int in range(min_y + 1, max_y):
		_floor_0.walls_layer.set_cell(Vector2i(min_x, y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)
		if y != -2:
			_floor_0.walls_layer.set_cell(Vector2i(max_x, y), IsoTileSetFactory.SOURCE_EXTERIOR, IsoTileSetFactory.TILE_WALL)

	var bar_door: DoorInteractable = DOOR_SCENE.instantiate() as DoorInteractable
	bar_door.floor_index = 0
	bar_door.wall_side = Interactable.WallSide.EAST
	bar_door.position = _floor_0.ground_layer.map_to_local(Vector2i(max_x, -2))
	_floor_0.y_sort_root.add_child(bar_door)

	var bar_rect := Rect2i(Vector2i(min_x, min_y), Vector2i(max_x - min_x + 1, max_y - min_y + 1))
	_create_interior_zone(_floor_0, bar_rect, _floor_0.roof_layer, "BarInteriorZone")

	var bar_interior: Rect2i = Rect2i(min_x + 1, min_y + 1, (max_x - min_x) - 1, (max_y - min_y) - 1)
	InteriorGenerator.populate_floor(_floor_0, bar_interior, InteriorGenerator.BuildingType.BAR, [Vector2i(max_x - 1, -2)])


func get_player() -> PlayerController:
	return _player


func get_edge_grid() -> EdgeGrid:
	return _edge_grid


## Línea de visión para testigos: convierte el mundo a celdas de la planta y
## consulta los muros de EdgeGrid. La usan los delitos vistos por NPCs.
func _witness_line_of_sight(from_global: Vector2, to_global: Vector2, floor_index: int) -> bool:
	var level: FloorLevel = _floor_manager.get_floor(floor_index)
	if level == null or level.ground_layer == null or _edge_grid == null:
		return true
	var from_cell: Vector2i = level.ground_layer.local_to_map(
		level.ground_layer.to_local(from_global)
	)
	var to_cell: Vector2i = level.ground_layer.local_to_map(
		level.ground_layer.to_local(to_global)
	)
	return VisionComponent.line_of_sight(_edge_grid, from_cell, to_cell, floor_index)


func get_edge_pathfinder(floor_index: int = 0) -> RefCounted:
	if floor_index < 0 or floor_index >= _edge_pathfinders.size():
		return null
	return _edge_pathfinders[floor_index]


func get_edge_counts() -> Dictionary:
	if _edge_grid == null:
		return {}
	var counts: Dictionary = {"N": 0, "W": 0, "doorN": 0, "doorW": 0, "winN": 0, "winW": 0}
	# Count over a reasonable area.
	for y in range(-20, 21):
		for x in range(-20, 21):
			var m: int = _edge_grid.get_edges(x, y, 0)
			if m & EdgeGrid.WALL_N:
				counts["N"] += 1
			if m & EdgeGrid.WALL_W:
				counts["W"] += 1
			if m & EdgeGrid.DOOR_N:
				counts["doorN"] += 1
			if m & EdgeGrid.DOOR_W:
				counts["doorW"] += 1
			if m & EdgeGrid.WINDOW_N:
				counts["winN"] += 1
			if m & EdgeGrid.WINDOW_W:
				counts["winW"] += 1
	return counts


func get_player_tile_coords() -> Vector2i:
	return _floor_0.ground_layer.local_to_map(_floor_0.ground_layer.to_local(_player.global_position))


func _spawn_world_items() -> void:
	var now: int = GameTime.get_elapsed_minutes()
	_spawn_world_item("water_bottle", 2, Vector2i(-2, 3), now)
	_spawn_world_item("bread", 1, Vector2i(-1, 3), now)
	_spawn_world_item("hammer", 1, Vector2i(2, 2), now)
	_spawn_world_item("canned_beans", 3, Vector2i(3, 2), now)
	_spawn_world_item("battery", 2, Vector2i(0, 5), now)

	# A duffel bag with nested contents, to demonstrate container weight and
	# transferring items into/out of a container item.
	var duffel: ItemStack = ItemStack.create("duffel_bag", 1, now)
	duffel.ensure_container()
	if duffel.inventory != null:
		duffel.inventory.add_item("first_aid_kit", 1, now)
		duffel.inventory.add_item("rope", 1, now)
		duffel.inventory.add_item("canned_tuna", 2, now)
	_spawn_world_item("duffel_bag", 1, Vector2i(-2, 4), now, duffel.serialize())


func _spawn_world_item(
	id: String,
	amount: int,
	tile: Vector2i,
	now_minutes: int,
	serialized_stack: Dictionary = {}
) -> void:
	var world_item: WorldItem = WORLD_ITEM_SCENE.instantiate() as WorldItem
	world_item.item_id = id
	world_item.quantity = amount
	world_item.created_at_minutes = now_minutes
	world_item.stack_data = serialized_stack
	world_item.floor_index = 0
	world_item.position = _floor_0.ground_layer.map_to_local(tile)
	_floor_0.y_sort_root.add_child(world_item)


func _spawn_survival_props() -> void:
	# Garden plot
	var plot: GardenPlot = GardenPlot.new()
	plot.floor_index = 0
	plot.position = _floor_0.ground_layer.map_to_local(Vector2i(6, 2))
	_floor_0.y_sort_root.add_child(plot)

	# Fishing spot (on grass area)
	var fish_spot: FishingSpot = FishingSpot.new()
	fish_spot.floor_index = 0
	fish_spot.position = _floor_0.ground_layer.map_to_local(Vector2i(7, 3))
	_floor_0.y_sort_root.add_child(fish_spot)

	# Foraging spot
	var forage: ForagingSpot = ForagingSpot.new()
	forage.floor_index = 0
	forage.position = _floor_0.ground_layer.map_to_local(Vector2i(-4, 4))
	_floor_0.y_sort_root.add_child(forage)

	# Heat source (stove) inside the house area
	var stove: HeatSource = HeatSource.new()
	stove.floor_index = 0
	stove.position = _floor_0.ground_layer.map_to_local(Vector2i(4, -3))
	_floor_0.y_sort_root.add_child(stove)


func _spawn_vehicles() -> void:
	# A parked player-drivable vehicle.
	var car: Vehicle = Vehicle.new()
	car.position = _floor_0.ground_layer.map_to_local(Vector2i(-6, 6))
	_floor_0.y_sort_root.add_child(car)

	# An AI vehicle patrolling a simple route.
	var ai: AIVehicle = AIVehicle.new()
	ai.waypoints = [
		_floor_0.ground_layer.map_to_local(Vector2i(-7, 0)),
		_floor_0.ground_layer.map_to_local(Vector2i(0, 0)),
		_floor_0.ground_layer.map_to_local(Vector2i(0, 6)),
		_floor_0.ground_layer.map_to_local(Vector2i(-7, 6)),
	]
	ai.position = ai.waypoints[0]
	_floor_0.y_sort_root.add_child(ai)

	# A traffic light.
	var tl: TrafficLight = TrafficLight.new()
	tl.position = _floor_0.ground_layer.map_to_local(Vector2i(-3, 0))
	_floor_0.y_sort_root.add_child(tl)


func _spawn_npcs_and_shops() -> void:
	# A fictional grocery shop.
	var shop: Shop = Shop.new()
	shop.shop_name = "Supermercado de barrio"
	shop.stock = [
		{"item_id": "water_bottle", "price": 0.6, "quantity": 10},
		{"item_id": "bread", "price": 0.8, "quantity": 6},
		{"item_id": "canned_beans", "price": 1.1, "quantity": 8},
		{"item_id": "bandage", "price": 0.9, "quantity": 5},
	]
	shop.position = _floor_0.ground_layer.map_to_local(Vector2i(-10, -2))
	_floor_0.y_sort_root.add_child(shop)

	# A few civilian NPCs patrolling unobstructed outdoor sidewalks/plaza.
	var npc1: NPC = NPC.new()
	npc1.npc_name = "María"
	npc1.shirt_color = Color("#8f5946")
	npc1.pants_color = Color("#343942")
	npc1.hair_color = Color("#4a2f22")
	npc1.wear_bag = true
	npc1.waypoints = [
		_floor_0.ground_layer.map_to_local(Vector2i(-5, -3)),
		_floor_0.ground_layer.map_to_local(Vector2i(-2, -3)),
		_floor_0.ground_layer.map_to_local(Vector2i(-2, 1)),
		_floor_0.ground_layer.map_to_local(Vector2i(-5, 1)),
	]
	npc1.position = npc1.waypoints[0]
	_floor_0.y_sort_root.add_child(npc1)

	var npc2: NPC = NPC.new()
	npc2.npc_name = "Carlos"
	npc2.shirt_color = Color("#587052")
	npc2.pants_color = Color("#3d3a35")
	npc2.hair_color = Color("#2b2420")
	npc2.waypoints = [
		_floor_0.ground_layer.map_to_local(Vector2i(1, 1)),
		_floor_0.ground_layer.map_to_local(Vector2i(5, 1)),
		_floor_0.ground_layer.map_to_local(Vector2i(5, 4)),
		_floor_0.ground_layer.map_to_local(Vector2i(1, 4)),
	]
	npc2.position = npc2.waypoints[0]
	_floor_0.y_sort_root.add_child(npc2)

	# A police officer patrolling the plaza when wanted_level == 0.
	var police: PoliceNPC = PoliceNPC.new()
	police.waypoints = [
		_floor_0.ground_layer.map_to_local(Vector2i(-3, 5)),
		_floor_0.ground_layer.map_to_local(Vector2i(2, 5)),
		_floor_0.ground_layer.map_to_local(Vector2i(2, 1)),
		_floor_0.ground_layer.map_to_local(Vector2i(-3, 1)),
	]
	police.wear_cap = true
	police.wear_badge = true
	police.position = police.waypoints[0]
	_floor_0.y_sort_root.add_child(police)

	# A restricted zone (trespass area).
	var zone: RestrictedZone = RestrictedZone.new()
	zone.zone_name = "Propiedad privada"
	zone.position = _floor_0.ground_layer.map_to_local(Vector2i(6, 6))
	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(64.0, 64.0)
	col.shape = rect
	zone.add_child(col)
	_floor_0.y_sort_root.add_child(zone)


func _dump_edges_old(rect: Rect2i, label: String) -> void:
	print("===== EDGE DUMP: ", label, " =====")
	print("Rect: ", rect)
	# Before: cell types from walls_layer.
	print("--- ANTES (legacy): # muro, D puerta, V ventana, . suelo, (espacio) exterior ---")
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		var line: String = ""
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			var cell: Vector2i = Vector2i(x, y)
			var td: TileData = _floor_0.walls_layer.get_cell_tile_data(cell)
			var ch: String = " "
			if td != null:
				ch = "#"
			# Check for door/window interactables at this cell.
			for child: Node in _floor_0.y_sort_root.get_children():
				if child is Interactable and child is not DoorInteractable and child is not WindowInteractable:
					pass
			line += ch
		print(line)
	print("--- DESPUES (EdgeGrid): NW=ambas, N=solo norte, W=solo oeste, .=sin arista ---")
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		var line: String = ""
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			var mask: int = _edge_grid.get_edges(x, y, 0)
			var code: String = "."
			if (mask & EdgeGrid.WALL_N) and (mask & EdgeGrid.WALL_W):
				code = "NW"
			elif mask & EdgeGrid.WALL_N:
				code = "N "
			elif mask & EdgeGrid.WALL_W:
				code = " W"
			if mask & EdgeGrid.DOOR_N:
				code = "DN"
			if mask & EdgeGrid.DOOR_W:
				code = "DW"
			if mask & EdgeGrid.WINDOW_N:
				code = "VN"
			if mask & EdgeGrid.WINDOW_W:
				code = "VW"
			line += code + " "
		print(line)
	print("===== END DUMP =====")


func _dump_edges_v2(rect: Rect2i, label: String) -> void:
	print("===== EDGE DUMP v2: ", label, " top-left=", rect.position, " =====")
	print("--- ANTES (legacy): # muro, . suelo, espacio exterior; D/V = nodos puerta/ventana ---")
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		var line: String = ""
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			var cell: Vector2i = Vector2i(x, y)
			var td: TileData = _floor_0.walls_layer.get_cell_tile_data(cell)
			var ch: String = " "
			if td != null:
				ch = "#"
			for child: Node in _floor_0.y_sort_root.get_children():
				if (child is DoorInteractable or child is WindowInteractable):
					var door_cell: Vector2i = _floor_0.ground_layer.local_to_map(_floor_0.ground_layer.to_local((child as Node2D).global_position))
					if door_cell == cell:
						ch = "D" if child is DoorInteractable else "V"
			line += ch + "  "
		print(line)
	print("--- DESPUES (EdgeGrid): cada celda 3 chars [W-edge][cell][N-edge], W/N=pared, D/V=puerta/ventana, .=sin arista ---")
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		var top_line: String = ""
		var cell_line: String = ""
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			var mask: int = _edge_grid.get_edges(x, y, 0)
			var n_mark: String = "   "
			if mask & EdgeGrid.WALL_N:
				n_mark = "---"
			if mask & EdgeGrid.DOOR_N:
				n_mark = "=D="
			if mask & EdgeGrid.WINDOW_N:
				n_mark = "=V="
			top_line += n_mark
			var w_mark: String = " "
			if mask & EdgeGrid.WALL_W:
				w_mark = "|"
			if mask & EdgeGrid.DOOR_W:
				w_mark = "D"
			if mask & EdgeGrid.WINDOW_W:
				w_mark = "V"
			var cell_ch: String = "."
			var td: TileData = _floor_0.walls_layer.get_cell_tile_data(Vector2i(x, y))
			if td != null:
				cell_ch = "#"
			cell_line += w_mark + cell_ch + " "
		print(top_line)
		print(cell_line)
	print("===== END DUMP =====")


func _on_item_drop_requested(stack: ItemStack) -> void:
	if _player == null or stack == null:
		return
	var parent: Node = _player.get_parent()
	if parent == null:
		return

	var world_item: WorldItem = WORLD_ITEM_SCENE.instantiate() as WorldItem
	world_item.item_id = stack.item_id
	world_item.quantity = stack.quantity
	world_item.created_at_minutes = stack.created_at_minutes
	world_item.stack_data = stack.serialize()
	world_item.floor_index = _player.current_floor
	parent.add_child(world_item)
	world_item.position = _player.position + Vector2(34.0, 18.0)
