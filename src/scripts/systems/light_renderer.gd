class_name LightRenderer
extends Node2D
## Renders global lighting from LightGrid onto the scene using a full-screen shader.
## One LightGrid instance per floor, sampled by a single overlay covering the camera.

const LIGHT_GRID_SHADER: Shader = preload("res://shaders/light_grid.gdshader")

var _floor_manager: FloorManager
var _light_grids: Dictionary = {} # int -> LightGrid
var _material: ShaderMaterial
var _overlay: Polygon2D
var _grid_origin: Vector2i = Vector2i.ZERO
var _grid_size: Vector2i = Vector2i.ONE
## Margen de celdas alrededor del mapa usado.
@export var grid_margin: int = 20
## Extensión del quad que cubre la cámara; debe ser mayor que el mapa.
@export var overlay_half_extent: float = 8000.0
## Mínimo nivel de luz ambiente (noche). 0.15 = visible pero oscuro.
@export var ambient_min: float = 0.15
## Cada cuánto se propaga y actualiza la luz (segundos).
@export var update_interval: float = 0.10

var _elapsed: float = 0.0
var _ready_for_updates: bool = false


func _ready() -> void:
	# En headless, no crear overlay para evitar problemas.
	if DisplayServer.get_name() == "headless":
		return
	# Debe dibujarse sobre el mundo pero bajo la UI y la percepción
	z_index = 3900
	_material = ShaderMaterial.new()
	_material.shader = LIGHT_GRID_SHADER
	_material.set_shader_parameter("ambient_min", ambient_min)
	_build_overlay()


func setup(floor_manager: FloorManager) -> void:
	_floor_manager = floor_manager
	if _floor_manager == null:
		return
	var used: Rect2i = Rect2i()
	var first: bool = true
	for idx: int in _floor_manager.get_floor_indices():
		var level: FloorLevel = _floor_manager.get_floor(idx)
		if level == null or level.ground_layer == null:
			continue
		var r: Rect2i = level.ground_layer.get_used_rect()
		if first:
			used = r
			first = false
		else:
			used = used.merge(r)
	if used.size == Vector2i.ZERO:
		used = Rect2i(-12, -12, 25, 25)
	used = used.grow(grid_margin)
	_grid_origin = used.position
	_grid_size = used.size

	# Crear un LightGrid por planta
	for idx: int in _floor_manager.get_floor_indices():
		var level: FloorLevel = _floor_manager.get_floor(idx)
		if level == null or level.ground_layer == null:
			continue
		var lg: LightGrid = LightGrid.new(_grid_size.x, _grid_size.y)
		_light_grids[idx] = lg

	# Configurar shader
	_material.set_shader_parameter("grid_origin", Vector2(_grid_origin))
	_material.set_shader_parameter("grid_size", Vector2(_grid_size))
	_material.set_shader_parameter("half_tile_w", IsoConfig.HALF_W)
	_material.set_shader_parameter("half_tile_h", IsoConfig.HALF_H)
	_material.set_shader_parameter("ambient_min", ambient_min)

	_build_overlay()
	_ready_for_updates = true
	force_update()


func _build_overlay() -> void:
	if _overlay != null:
		return
	_overlay = Polygon2D.new()
	_overlay.name = "LightGridOverlay"
	_overlay.top_level = true
	_overlay.polygon = PackedVector2Array([
		Vector2(-overlay_half_extent, -overlay_half_extent),
		Vector2(overlay_half_extent, -overlay_half_extent),
		Vector2(overlay_half_extent, overlay_half_extent),
		Vector2(-overlay_half_extent, overlay_half_extent),
	])
	# UV = posición de mundo. El shader invierte la proyección 2:1.
	_overlay.uv = _overlay.polygon
	_overlay.color = Color.WHITE
	_overlay.material = _material
	_overlay.light_mask = 0
	_overlay.z_index = 3900
	_overlay.antialiased = false
	add_child(_overlay)


func _process(delta: float) -> void:
	if not _ready_for_updates or _floor_manager == null:
		return
	_elapsed += delta
	if _elapsed < update_interval:
		return
	_elapsed = 0.0
	_update_light()


func force_update() -> void:
	if _ready_for_updates:
		_update_light()


func _update_light() -> void:
	# Ambiente dia/noche: de dia 1.0 (no oscurece), de noche 0.65.
	var day_night: DayNightCycle = get_parent().get_node_or_null("DayNightCycle") as DayNightCycle
	var ambient: float = 1.0
	if day_night != null and day_night.has_method("get_ambient_light"):
		ambient = day_night.call("get_ambient_light")
	ambient_min = ambient
	if _material != null:
		_material.set_shader_parameter("ambient_min", ambient_min)
	# Propagar luz desde todas las fuentes en todas las plantas
	for idx: int in _floor_manager.get_floor_indices():
		var level: FloorLevel = _floor_manager.get_floor(idx)
		var lg: LightGrid = _light_grids.get(idx, null)
		if level == null or level.ground_layer == null or lg == null:
			continue
		lg.clear()

		# 1. Luz ambiente base (día/noche) -> se aplica como floor en el shader
		# 2. Luces puntuales: farolas, antorchas, ventanas, etc.
		_propagate_floor_lights(level, lg, idx)

		# Actualizar textura
		lg.update_texture()

	# El overlay solo puede muestrear una planta a la vez. Antes se asignaba
	# dentro del bucle y ganaba siempre la última (la planta 1, vacía), por lo
	# que la luz de las farolas de la planta 0 nunca llegaba al shader (D2).
	var active_floor: int = _resolve_active_floor()
	var active_grid: LightGrid = _light_grids.get(active_floor, null)
	if _material != null and active_grid != null:
		_material.set_shader_parameter("light_texture", active_grid.get_texture())
		_material.set_shader_parameter("grid_origin", Vector2(_grid_origin))
		_material.set_shader_parameter("grid_size", Vector2(_grid_size))


## Planta cuya iluminación debe verse: la del jugador si existe en el grid.
func _resolve_active_floor() -> int:
	var active: int = GameState.current_floor
	if _light_grids.has(active):
		return active
	if _floor_manager != null:
		var manager_floor: int = _floor_manager.get_active_floor_index()
		if _light_grids.has(manager_floor):
			return manager_floor
	var keys: Array = _light_grids.keys()
	keys.sort()
	return int(keys[0]) if not keys.is_empty() else 0


func _propagate_floor_lights(level: FloorLevel, lg: LightGrid, floor_idx: int) -> void:
	# Función de bloqueo: true si la luz NO pasa (paredes, puertas cerradas, etc.)
	var blocked := Callable(self, "_blocked_light").bind(floor_idx)

	# Fuentes de luz en esta planta
	# TODO: iterar fuentes reales (farolas, ventanas, antorchas, etc.)
	# Por ahora: luz ambiente suave desde el cielo (ya está en ambient_min)
	# y fuentes puntuales de ejemplo
	var ground: TileMapLayer = level.ground_layer
	if ground == null:
		return

	# Ejemplo: farolas en planta 0 (buscar StreetLamp en YSortRoot)
	if floor_idx == 0 and level.y_sort_root != null:
		for child: Node in level.y_sort_root.get_children():
			if child is StreetLamp:
				var cell: Vector2i = ground.local_to_map(child.global_position)
				lg.propagate(cell.x, cell.y, 0.9, 0.08, blocked)

	# Ventanas emiten luz hacia fuera
	if level.y_sort_root != null:
		for child: Node in level.y_sort_root.get_children():
			if child is WindowInteractable:
				var cell: Vector2i = ground.local_to_map(child.global_position)
				var intensity: float = 0.5
				lg.propagate(cell.x, cell.y, intensity, 0.1, blocked)


func _blocked_light(x: int, y: int, floor_idx: int) -> bool:
	if _floor_manager == null:
		return true
	var lvl: FloorLevel = _floor_manager.get_floor(floor_idx)
	if lvl == null or lvl.ground_layer == null:
		return true
	# Comprobar aristas que bloquean visión/luz
	if lvl.room_grid != null and lvl.room_grid.edge_grid != null:
		var m: int = lvl.room_grid.edge_grid.get_edges(x, y, floor_idx)
		# Paredes bloquean; puertas y ventanas según estado
		if m & EdgeGrid.WALL_N or m & EdgeGrid.WALL_W:
			return true
		if m & EdgeGrid.DOOR_N or m & EdgeGrid.DOOR_W:
			# Comprobar si la puerta está abierta
			var door_state_n: bool = bool(m & EdgeGrid.DOOR_OPEN_N)
			var door_state_w: bool = bool(m & EdgeGrid.DOOR_OPEN_W)
			if not door_state_n and not door_state_w:
				return true
		if m & EdgeGrid.WINDOW_N or m & EdgeGrid.WINDOW_W:
			# Ventanas dejan pasar luz pero no visión completa; aquí las tratamos como semitransparentes
			return false
	# Si no hay EdgeGrid, usar TileMapLayer legacy
	if lvl.walls_layer != null:
		var td: TileData = lvl.walls_layer.get_cell_tile_data(Vector2i(x, y))
		if td != null:
			return true
	return false


func get_light_grid(floor_idx: int) -> LightGrid:
	return _light_grids.get(floor_idx, null)


func set_ambient_min(value: float) -> void:
	ambient_min = clampf(value, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("ambient_min", ambient_min)