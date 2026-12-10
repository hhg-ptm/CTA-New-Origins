class_name PerceptionSystem
extends Node2D
## Visión y memoria visual al estilo Project Zomboid, con código original.
##
## Solo se ve lo que entra en el cono de visión del jugador (con línea de
## visión real contra EdgeGrid) más un pequeño radio de percepción cercana.
## Las celdas que dejan de verse quedan en memoria durante unos segundos y
## después se desvanecen a negro. El resultado se escribe en una textura de
## baja resolución que un shader muestrea en coordenadas de mundo.
##
## No copia código ni recursos de Project Zomboid: reproduce el comportamiento
## documentado (cono de visión + memoria de habitación) con un sistema propio.

const DARKNESS_SHADER: Shader = preload("res://shaders/perception_darkness.gdshader")

## Tiempo que una celda recordada se mantiene legible antes de empezar a fundirse.
@export var memory_hold_seconds: float = 2.5
## Duración del fundido de la memoria hasta negro.
@export var memory_fade_seconds: float = 1.8
## Brillo relativo de una celda recordada (1 = visible, 0 = negro).
@export var memory_level: float = 0.42
## Oscurecimiento del velo durante el día. Muy bajo: PZ no borra el mundo de
## día; el cono apenas matiza lo que queda fuera de la vista.
@export var day_darkness: float = 0.10
## Oscurecimiento máximo del velo de noche. Tampoco llega a negro: el mundo
## sigue legible, como en las capturas nocturnas de PZ.
@export var night_darkness: float = 0.50
## Radio del círculo suave que siempre se ve alrededor del personaje.
@export var near_awareness_px: float = 110.0
## Cada cuánto se recalcula el cono y la máscara.
@export var update_interval: float = 0.10
## Radio inicial ya conocido alrededor del jugador, para no arrancar a ciegas.
@export var spawn_reveal_radius: float = 3.0
## Margen de celdas alrededor del mapa usado.
@export var grid_margin: int = 20
## Extensión del quad que cubre la cámara; debe ser mayor que el mapa.
@export var overlay_half_extent: float = 8000.0

var _player: PlayerController
var _floor_manager: FloorManager
var _image: Image
var _texture: ImageTexture
var _material: ShaderMaterial
var _overlay: Polygon2D
var _grid_origin: Vector2i = Vector2i.ZERO
var _grid_size: Vector2i = Vector2i.ONE
var _last_seen: Dictionary = {} # Vector2i -> float (segundos)
## Celdas visibles en el último cálculo. No basta con mirar la marca de tiempo:
## entre actualizaciones, una celda recién vista tendría un elapsed mínimo y se
## confundiría con memoria. El conjunto explícito mantiene la API coherente con
## la máscara que muestrea el shader.
var _visible_now: Dictionary = {}
var _elapsed: float = 0.0
var _ready_for_updates: bool = false
var _last_visible_count: int = 0
var _day_night: CanvasModulate
var _effective_darkness: float = 0.10


func _ready() -> void:
	z_index = 4000
	_material = ShaderMaterial.new()
	_material.shader = DARKNESS_SHADER
	_material.set_shader_parameter("unseen_darkness", _effective_darkness)
	_material.set_shader_parameter("near_radius", near_awareness_px)
	_day_night = get_tree().get_first_node_in_group(&"day_night_cycle") as CanvasModulate
	refresh_ambient_darkness()


## Conecta el sistema al jugador y calcula la rejilla que cubre las plantas.
func setup(player: PlayerController, floor_manager: FloorManager) -> void:
	_player = player
	_floor_manager = floor_manager
	if _player == null or _floor_manager == null:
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
	_image = Image.create(_grid_size.x, _grid_size.y, false, Image.FORMAT_R8)
	_image.fill(Color(0.0, 0.0, 0.0, 1.0))
	_texture = ImageTexture.create_from_image(_image)
	_material.set_shader_parameter("visibility_mask", _texture)
	_material.set_shader_parameter("grid_origin", Vector2(_grid_origin))
	_material.set_shader_parameter("grid_size", Vector2(_grid_size))
	_material.set_shader_parameter("half_tile_w", IsoConfig.HALF_W)
	_material.set_shader_parameter("half_tile_h", IsoConfig.HALF_H)
	_material.set_shader_parameter("near_radius", near_awareness_px)
	refresh_ambient_darkness()
	_build_overlay()
	_seed_circle(_player.global_position, spawn_reveal_radius)
	_ready_for_updates = true
	force_update()


func _build_overlay() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _overlay != null:
		return
	_overlay = Polygon2D.new()
	_overlay.name = "PerceptionOverlay"
	_overlay.top_level = true
	_overlay.polygon = PackedVector2Array([
		Vector2(-overlay_half_extent, -overlay_half_extent),
		Vector2(overlay_half_extent, -overlay_half_extent),
		Vector2(overlay_half_extent, overlay_half_extent),
		Vector2(-overlay_half_extent, overlay_half_extent),
	])
	# UV = posición de mundo. El shader invierte la proyección isométrica.
	_overlay.uv = _overlay.polygon
	_overlay.color = Color.WHITE
	_overlay.material = _material
	_overlay.light_mask = 0
	_overlay.z_index = 4000
	_overlay.antialiased = false
	add_child(_overlay)


func _process(delta: float) -> void:
	if not _ready_for_updates or _player == null:
		return
	refresh_ambient_darkness()
	_elapsed += delta
	if _elapsed < update_interval:
		return
	_elapsed = 0.0
	_update_perception()


## Ajusta la fuerza del velo a la luz ambiental real (día/noche). Así el mundo
## se ve de día y la visión solo oscurece de verdad cuando cae la noche, igual
## que la referencia de Project Zomboid, en vez de parecer noche a las 8:00.
func refresh_ambient_darkness() -> void:
	if _material == null:
		return
	if _day_night == null:
		_day_night = get_tree().get_first_node_in_group(&"day_night_cycle") as CanvasModulate
	var luminance: float = 1.0
	if _day_night != null:
		luminance = _day_night.color.r * 0.2126 + _day_night.color.g * 0.7152 + _day_night.color.b * 0.0722
	var night_factor: float = smoothstep(0.15, 0.85, clampf(1.0 - luminance, 0.0, 1.0))
	_effective_darkness = lerpf(day_darkness, night_darkness, night_factor)
	_material.set_shader_parameter("unseen_darkness", _effective_darkness)
	_material.set_shader_parameter("near_radius", near_awareness_px)
	if _player != null:
		_material.set_shader_parameter("player_world", _player.global_position)


## Recalcula el cono y refresca la máscara inmediatamente (pruebas/capturas).
func force_update() -> void:
	if _ready_for_updates and _player != null:
		refresh_ambient_darkness()
		_update_perception()


func _update_perception() -> void:
	var now: float = _now()
	var vision: VisionComponent = _player.get_node_or_null("VisionComponent") as VisionComponent
	var origin: Vector2i = _cell_of(_player.global_position)
	var look: float = vision.look_angle if vision != null else 0.0
	var fov_half: float = deg_to_rad((vision.fov_degrees if vision != null else 105.0) * 0.5)
	var range_px: float = vision.vision_range if vision != null else 460.0
	var close_px: float = vision.close_awareness_radius if vision != null else 85.0
	var radius_cells: int = maxi(1, ceili(range_px / IsoConfig.TILE_H) + 1)
	var visible_count: int = 0
	_visible_now = {}

	for y: int in range(origin.y - radius_cells, origin.y + radius_cells + 1):
		for x: int in range(origin.x - radius_cells, origin.x + radius_cells + 1):
			var cell := Vector2i(x, y)
			if not _grid_contains(cell):
				continue
			var center: Vector2 = _world_of_cell(cell)
			var delta: Vector2 = center - _player.global_position
			var dist: float = delta.length()
			if dist > range_px:
				continue
			if dist > close_px:
				var angle_diff: float = absf(wrapf(delta.angle() - look, -PI, PI))
				if angle_diff > fov_half:
					continue
			# Cerca del cuerpo se percibe en 360°, pero una pared pegada sigue
			# bloqueando. Más lejos manda el cono y la línea de visión.
			if dist > 36.0 and vision != null and not vision.has_edge_line_of_sight(origin, cell):
				continue
			_last_seen[cell] = now
			_visible_now[cell] = true
			visible_count += 1
	_apply_reveal_footprint(now)
	_last_visible_count = visible_count
	_material.set_shader_parameter("player_world", _player.global_position)
	_render_mask(now)


## D15: el interior del edificio que FloorManager muestra en corte se considera
## conocido. Sin esto, las celdas interiores quedan fuera del cono de visión
## (las paredes bloquean la línea de visión) y su contenido se apaga como si no
## existiera. Así se ve qué hay dentro desde fuera, antes de entrar.
func _apply_reveal_footprint(now: float) -> void:
	if _floor_manager == null or not _floor_manager.has_method("get_reveal_footprint"):
		return
	var rect: Rect2i = _floor_manager.get_reveal_footprint()
	if rect.size == Vector2i.ZERO:
		return
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var cell := Vector2i(x, y)
			if not _grid_contains(cell):
				continue
			_last_seen[cell] = now
			_visible_now[cell] = true


func _render_mask(now: float) -> void:
	if _image == null or _texture == null:
		return
	for y: int in range(_grid_size.y):
		for x: int in range(_grid_size.x):
			var cell := _grid_origin + Vector2i(x, y)
			var value: float = _value_for(cell, now)
			_image.set_pixel(x, y, Color(value, 0.0, 0.0, 1.0))
	_texture.update(_image)


func _value_for(cell: Vector2i, now: float) -> float:
	if _visible_now.has(cell):
		return 1.0
	var seen: float = float(_last_seen.get(cell, -100000.0))
	var elapsed: float = now - seen
	if elapsed <= 0.0001:
		return 1.0
	if elapsed <= memory_hold_seconds:
		return memory_level
	var fade: float = elapsed - memory_hold_seconds
	if fade >= memory_fade_seconds or memory_fade_seconds <= 0.0:
		return 0.0
	return memory_level * (1.0 - fade / memory_fade_seconds)


func _seed_circle(world_pos: Vector2, radius_cells: float) -> void:
	var center: Vector2i = _cell_of(world_pos)
	var now: float = _now()
	var r: int = ceili(radius_cells)
	for y: int in range(center.y - r, center.y + r + 1):
		for x: int in range(center.x - r, center.x + r + 1):
			var cell := Vector2i(x, y)
			if not _grid_contains(cell):
				continue
			if Vector2(cell - center).length() <= radius_cells:
				_last_seen[cell] = now


func _cell_of(world_pos: Vector2) -> Vector2i:
	var level: FloorLevel = _floor_manager.get_floor(_player.current_floor) if _floor_manager != null else null
	if level == null or level.ground_layer == null:
		return Vector2i.ZERO
	return level.ground_layer.local_to_map(level.ground_layer.to_local(world_pos))


func _world_of_cell(cell: Vector2i) -> Vector2:
	var level: FloorLevel = _floor_manager.get_floor(_player.current_floor) if _floor_manager != null else null
	if level == null or level.ground_layer == null:
		return Vector2.ZERO
	return level.ground_layer.to_global(level.ground_layer.map_to_local(cell))


func _grid_contains(cell: Vector2i) -> bool:
	return cell.x >= _grid_origin.x and cell.y >= _grid_origin.y \
		and cell.x < _grid_origin.x + _grid_size.x and cell.y < _grid_origin.y + _grid_size.y


func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


## APIs de prueba y depuración.
func get_cell_visibility(cell: Vector2i) -> float:
	return _value_for(cell, _now())


func get_visibility_at_world(world_pos: Vector2) -> float:
	return get_cell_visibility(_cell_of(world_pos))


func get_visible_cell_count() -> int:
	return _last_visible_count


func get_grid_origin() -> Vector2i:
	return _grid_origin


func get_grid_size() -> Vector2i:
	return _grid_size


func get_memory_darkness() -> float:
	return _effective_darkness


func get_effective_darkness() -> float:
	return _effective_darkness
