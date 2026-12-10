class_name InteriorZone
extends Area2D
## Detects when the player is indoors and smoothly hides/shows the building roof.

@export var floor_index: int = 0
@export var roof_target: CanvasItem
var room_grid: RoomGrid
var ground_layer: TileMapLayer
## Huella en celdas de ESTE edificio. Imprescindible cuando varias zonas
## comparten el RoomGrid de la misma planta: sin ella, entrar en el bar haría
## que la zona de la casa se creyera ocupada y fundiera su tejado.
var footprint: Rect2i = Rect2i()
@export var fade_duration: float = 0.2

var _tween: Tween
var _tracked_player: PlayerController
var _target_alpha: float = -1.0
var _pending_exit: bool = false


func _ready() -> void:
	add_to_group(&"interior_zones")
	collision_layer = 0
	collision_mask = 2 # Layer 2: Player
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if roof_target != null:
		_target_alpha = roof_target.modulate.a


## True cuando el centro del jugador está realmente en una celda interior de
## este edificio. FloorManager lo usa para decidir qué plantas superiores
## ocultar; no basta con estar siguiendo al jugador (puede estar en la puerta).
func is_occupied() -> bool:
	if not is_instance_valid(_tracked_player) or ground_layer == null:
		return false
	var cell: Vector2i = ground_layer.local_to_map(ground_layer.to_local(_tracked_player.global_position))
	return _cell_in_building(cell)


## Distancia en celdas (desde el borde de la huella) a la que el edificio se
## abre en corte para poder leer el interior desde fuera antes de entrar. Es
## suficiente para verlo desde la acera, pero no revela casas lejanas.
const NEAR_REVEAL_CELLS: float = 2.5


## True si el jugador está fuera de la huella y el edificio se interpone entre
## la cámara y él (jugador «detrás» del edificio). FloorManager lo usa para
## aplicar el cutaway desde fuera: tejado fuera, planta alta oculta y muros
## cortados, con el suelo y el mobiliario visibles (D12/D13/D15).
func is_occluding_player(player: PlayerController) -> bool:
	if not is_instance_valid(player) or ground_layer == null:
		return false
	if player.current_floor != floor_index or footprint.size == Vector2i.ZERO:
		return false
	var cell: Vector2i = ground_layer.local_to_map(ground_layer.to_local(player.global_position))
	if _cell_in_building(cell):
		return false
	# Solo las caras traseras (norte y oeste) se interponen entre la cámara y el
	# jugador. Las caras sur y este miran a la cámara y lo dejan ver delante.
	var behind_north: bool = cell.y < footprint.position.y
	var behind_west: bool = cell.x < footprint.position.x
	if not behind_north and not behind_west:
		return false
	# El jugador debe caer dentro de la columna de pantalla del rombo; desde un
	# lateral alejado el edificio ya no se cruza con él. Se deja una celda de
	# margen porque las piezas de muro y el alero sobresalen del rombo teórico.
	var screen_x: int = cell.x - cell.y
	var min_screen_x: int = footprint.position.x - (footprint.end.y - 1) - 1
	var max_screen_x: int = (footprint.end.x - 1) - footprint.position.y + 1
	if screen_x < min_screen_x or screen_x > max_screen_x:
		return false
	# Altura proyectada: una celda de pantalla son HALF_H px. Más allá de la
	# altura total del edificio las paredes ya no llegan a taparlo.
	var depth: int = cell.x + cell.y
	var rear_depth: int = footprint.position.x + footprint.position.y
	var height_cells: float = _total_building_height_px() / IsoConfig.HALF_H
	return float(rear_depth - depth) <= height_cells


## True si el jugador está fuera de la huella pero lo bastante cerca como para
## que el edificio se abra en corte desde cualquier lado (D15). Antes solo se
## cortaba al quedar «detrás»; ahora el interior también se lee desde la
## fachada o el lateral sin necesidad de entrar. El espectador sigue viendo la
## casa cerrada por sus cuatro paredes bajas.
func is_revealable(player: PlayerController) -> bool:
	if not is_instance_valid(player) or ground_layer == null:
		return false
	if player.current_floor != floor_index or footprint.size == Vector2i.ZERO:
		return false
	var cell: Vector2i = ground_layer.local_to_map(ground_layer.to_local(player.global_position))
	if _cell_in_building(cell):
		return false
	var nearest: Vector2i = Vector2i(
		clampi(cell.x, footprint.position.x, footprint.end.x - 1),
		clampi(cell.y, footprint.position.y, footprint.end.y - 1)
	)
	return Vector2(cell - nearest).length() <= NEAR_REVEAL_CELLS


## Altura total del edificio al que pertenece esta zona, contando las plantas
## con la misma huella. La casa de prueba tiene dos; el bar, una.
func _total_building_height_px() -> float:
	var top_floor: int = floor_index
	for node: Node in get_tree().get_nodes_in_group(&"interior_zones"):
		var zone: InteriorZone = node as InteriorZone
		if zone != null and zone.footprint == footprint:
			top_floor = maxi(top_floor, zone.floor_index)
	var floors: int = maxi(top_floor - floor_index + 1, 1)
	return float(floors) * IsoConfig.LEVEL_HEIGHT_PX


func _cell_in_building(cell: Vector2i) -> bool:
	if footprint.size != Vector2i.ZERO and not footprint.has_point(cell):
		return false
	if room_grid == null:
		return true
	return room_grid.is_interior_world_cell(cell)


func _physics_process(_delta: float) -> void:
	# Reconcile occupancy as well as relying on Area2D signals. Reparenting the
	# player between floor roots can leave an overlap without a fresh enter signal.
	if not is_instance_valid(_tracked_player):
		var player := get_tree().get_first_node_in_group(&"player") as PlayerController
		if is_instance_valid(player) and player.current_floor == floor_index and overlaps_body(player):
			_tracked_player = player
			_pending_exit = false
	# body_entered can fire as the player's collision shape first touches the zone,
	# while their center still maps to an exterior cell beside the doorway. Keep
	# checking until body_exited so crossing the threshold is not missed.
	if is_instance_valid(_tracked_player):
		_update_roof_for_player(_tracked_player)


func refresh_for_player(player: PlayerController) -> void:
	# FloorLevel.set_active_floor() resets roof modulation. Re-evaluate the active
	# player's room immediately after a floor switch instead of waiting for a
	# collision signal that may not fire again after reparenting.
	if player.current_floor != floor_index:
		if _tracked_player == player:
			_tracked_player = null
			_pending_exit = false
		return
	_tracked_player = player
	_pending_exit = false
	_update_roof_for_player(player)


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerController and body.current_floor == floor_index:
		_tracked_player = body
		_pending_exit = false
		_update_roof_for_player(body)


func _on_body_exited(body: Node2D) -> void:
	if body == _tracked_player:
		# The collision shape can leave the Area2D through a window while the
		# player's center still maps to an interior cell. Keep tracking until the
		# center crosses the room boundary, otherwise roof state flickers at exits.
		_pending_exit = true
		_update_roof_for_player(_tracked_player)


func _update_roof_for_player(player: PlayerController) -> void:
	if player.current_floor != floor_index:
		# Multiple floor zones can share one roof. A zone from another floor must
		# release ownership without overriding the active floor's roof decision.
		_tracked_player = null
		_pending_exit = false
		return
	var target_alpha: float = 0.0
	var is_interior_cell := false
	if ground_layer != null:
		var cell: Vector2i = ground_layer.local_to_map(ground_layer.to_local(player.global_position))
		is_interior_cell = _cell_in_building(cell)
	# Solo se funde el tejado con el jugador dentro. Detrás del edificio se usa
	# una silueta sobre la casa opaca: fundir el tejado desde fuera revelaría el
	# interior de la vivienda, que es justo lo que no debe verse.
	if not is_interior_cell:
		target_alpha = 1.0
	_fade_roof(target_alpha)
	if _pending_exit and not is_interior_cell:
		_tracked_player = null
		_pending_exit = false


func _fade_roof(target_alpha: float) -> void:
	if roof_target == null:
		return
	if is_equal_approx(_target_alpha, target_alpha):
		# FloorLevel.set_active_floor() can restore the roof's modulate color while
		# this zone still owns the same target. Keep a running tween, but recover if
		# another system changed the alpha after our previous tween had completed.
		if _tween != null and _tween.is_running():
			return
		if is_equal_approx(roof_target.modulate.a, target_alpha):
			return
	_target_alpha = target_alpha
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(roof_target, "modulate:a", target_alpha, fade_duration)

