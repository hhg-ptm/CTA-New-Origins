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


## True si el jugador está fuera de la huella pero el edificio se interpone
## entre la cámara y él (jugador «detrás» del edificio). En ese caso hay que
## recortar la planta superior, el tejado y los muros cercanos igual que si
## estuviera dentro; si no, la losa del piso alto tapa al personaje.
func is_occluding_player(player: PlayerController) -> bool:
	if not is_instance_valid(player) or ground_layer == null:
		return false
	if player.current_floor != floor_index or footprint.size == Vector2i.ZERO:
		return false
	var cell: Vector2i = ground_layer.local_to_map(ground_layer.to_local(player.global_position))
	if _cell_in_building(cell):
		return false
	# Profundidad isométrica: la pantalla crece con (x + y). El jugador está
	# detrás si su profundidad es menor que la esquina trasera del edificio.
	var player_depth: int = cell.x + cell.y
	var min_depth: int = footprint.position.x + footprint.position.y
	if player_depth >= min_depth:
		return false
	# La proyección horizontal del edificio es el ancho del rombo de la huella.
	var player_screen_x: int = cell.x - cell.y
	var min_screen_x: int = footprint.position.x - (footprint.end.y - 1)
	var max_screen_x: int = (footprint.end.x - 1) - footprint.position.y
	if player_screen_x < min_screen_x or player_screen_x > max_screen_x:
		return false
	# Solo recorta si el jugador queda dentro de la altura proyectada de la
	# fachada. Una celda de profundidad son HALF_H píxeles de pantalla.
	var height_px: float = _total_building_height_px()
	return float(min_depth - player_depth) <= height_px / float(IsoConfig.HALF_H)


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
		if is_instance_valid(player) and player.current_floor == floor_index \
				and (overlaps_body(player) or is_occluding_player(player)):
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
	var is_occluding: bool = is_occluding_player(player)
	# Detrás del edificio también se recorta: su planta alta y su tejado tapan
	# al jugador en la proyección isométrica. Fuera y sin ocultar, el tejado
	# vuelve a ser opaco (casas vecinas y vista desde la calle).
	if not is_interior_cell and not is_occluding:
		target_alpha = 1.0
	_fade_roof(target_alpha)
	if _pending_exit and not is_interior_cell and not is_occluding:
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

