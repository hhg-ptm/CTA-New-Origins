class_name StairsInteractable
extends Interactable
## Rampa física entre dos plantas. Se recorre caminando: la altura visual del
## jugador sube o baja de forma progresiva según su avance por el tramo y el
## cambio de planta se dispara al llegar al extremo, sin teletransporte ni [E].
##
## El nodo se coloca en el extremo de entrada; `exit_offset` apunta al extremo
## de salida en coordenadas locales de la planta de origen. El área de detección
## cubre todo el tramo y dos raíles invisibles obligan a entrar por la base, de
## modo que no se puede saltar al tercer escalón desde un lateral.

signal floor_transition_requested(actor: Node2D, target_floor: int, target_world_pos: Vector2)

@export var target_floor: int = 1
## Extremo de salida, relativo a la posición del nodo y en coordenadas locales
## de la planta de origen.
@export var exit_offset: Vector2 = Vector2(0.0, -192.0)
## Anchura del pasillo de la rampa (perpendicular al recorrido).
@export var corridor_width: float = 44.0
## Crea raíles de colisión para que la rampa solo se pueda entrar por la base.
@export var build_rails: bool = true
## Grosor de los raíles laterales, en píxeles.
@export var rail_thickness: float = 8.0
## Fracción mínima del tramo que debe recorrerse para cambiar de planta.
@export var transition_progress: float = 0.97
## Construye peldaños isométricos reales (no una baldosa plana).
@export var build_steps: bool = true
@export var step_count: int = 10
@export var step_top_color: Color = Color(0.64, 0.49, 0.34, 1.0)
@export var step_riser_color: Color = Color(0.42, 0.30, 0.21, 1.0)
@export var step_side_color: Color = Color(0.30, 0.22, 0.16, 1.0)
## Mientras el jugador sube, jugador y escalera se dibujan por encima de la
## planta que se revela. Si no, el suelo translúcido de la planta superior tapa
## la mitad inferior del tramo (que queda por delante en pantalla).
const CLIMB_RENDER_Z: int = 2000
const STAIRS_CLIMB_RENDER_Z: int = 1500

var _tracked: PlayerController
var _shape: CollisionShape2D
var _rails: StaticBody2D
var _visual_root: Node2D
var _visual_polygon_count: int = 0
var _visual_min_y: float = 0.0
var _visual_max_y: float = 0.0
var _direction: Vector2 = Vector2.UP
var _perpendicular: Vector2 = Vector2.RIGHT
var _length: float = 1.0
var _height_sign: float = -1.0
var _progress: float = 0.0
var _entry_progress: float = 0.0
var _entry_valid: bool = false


func _ready() -> void:
	# No usamos la capa de interactables: la rampa detecta cuerpos, no [E].
	collision_layer = 0
	collision_mask = 2 # Layer 2: Player
	monitoring = true
	monitorable = false
	_refresh_geometry()
	_configure_shape()
	if build_rails:
		_build_rails()
	if build_steps:
		_build_visual_steps()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## La dirección y la altura dependen de la planta: subir mueve el sprite hacia
## arriba en pantalla (offset negativo) y bajar lo mueve hacia abajo.
func _refresh_geometry() -> void:
	_length = maxf(exit_offset.length(), 1.0)
	_direction = exit_offset / _length if _length > 0.0 else Vector2.UP
	_perpendicular = Vector2(-_direction.y, _direction.x)
	_height_sign = -1.0 if target_floor > floor_index else 1.0


func _configure_shape() -> void:
	for child: Node in get_children():
		if child is CollisionShape2D:
			_shape = child as CollisionShape2D
			break
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape)
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(corridor_width, _length)
	_shape.shape = rect
	_shape.position = exit_offset * 0.5
	_shape.rotation = _direction.angle() - PI * 0.5


## Raíles laterales y tope en el extremo de salida. Dejan libre la base para
## entrar caminando y bloquean los laterales y la llegada desde arriba.
func _build_rails() -> void:
	if get_node_or_null("StairsRails") != null:
		return
	var rails: StaticBody2D = StaticBody2D.new()
	rails.name = "StairsRails"
	rails.collision_layer = 33 # World_Walls + Vision_Occluders
	rails.collision_mask = 0
	add_child(rails)
	_rails = rails

	var half_clear: float = corridor_width * 0.5
	var offset_side: float = half_clear + rail_thickness * 0.5
	for side: float in [-1.0, 1.0]:
		var center: Vector2 = _direction * (_length * 0.5) + _perpendicular * offset_side * side
		# Largo a lo largo de la rampa (eje local X) y fino de lado.
		_add_rail(rails, center, Vector2(_length, rail_thickness))

	# Tope situado 28 px más allá de la salida: el jugador puede llegar al
	# extremo (y disparar el cambio), pero no entrar en la rampa desde arriba.
	var end_center: Vector2 = _direction * (_length + 28.0)
	_add_rail(rails, end_center, Vector2(rail_thickness, corridor_width + rail_thickness * 2.0))


func _add_rail(rails: StaticBody2D, center: Vector2, size: Vector2) -> void:
	var shape_node: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = size
	shape_node.shape = rect
	shape_node.position = center
	shape_node.rotation = _direction.angle()
	rails.add_child(shape_node)


## Construye una escalera isométrica de peldaños con huella y contrahuella.
## Se dibuja como nodo hermano del YSortRoot y con z=-1 para quedar por encima
## del suelo y por debajo de muros/jugador (el jugador siempre se ve encima).
func _build_visual_steps() -> void:
	if step_count < 1 or get_parent() == null:
		return
	_visual_root = Node2D.new()
	_visual_root.name = "StairsVisual"
	_visual_root.z_index = -1
	_visual_root.position = position
	# La escalera es interior: solo se dibuja cuando su planta está activa.
	# Así, desde la calle no se ve la rampa de la planta alta colgada de la
	# fachada; al entrar en cada planta, su tramo vuelve a mostrarse.
	_visual_root.visible = false
	get_parent().add_child(_visual_root)

	# La anchura de un peldaño es la arista de una baldosa (eje X del mapa);
	# el avance es la dirección de salida. La altura se aplica como offset de
	# pantalla, igual que `set_visual_height_offset` del jugador.
	var across: Vector2 = Vector2(IsoConfig.HALF_W, IsoConfig.HALF_H)
	var step_vec: Vector2 = _direction * (_length / float(step_count))
	var rise: float = IsoConfig.LEVEL_HEIGHT_PX / float(step_count)
	_visual_min_y = 0.0
	_visual_max_y = 0.0
	# De arriba abajo: los peldaños cercanos a la cámara se dibujan después.
	for i: int in range(step_count - 1, -1, -1):
		var p0: Vector2 = step_vec * float(i)
		var p1: Vector2 = step_vec * float(i + 1)
		var h0: float = _height_sign * float(i) * rise
		var h1: float = _height_sign * float(i + 1) * rise

		# Huella: paralelogramo horizontal a la altura del peldaño.
		var top: Polygon2D = _make_step_polygon(PackedVector2Array([
			p0 - across * 0.5 + Vector2(0.0, h1),
			p0 + across * 0.5 + Vector2(0.0, h1),
			p1 + across * 0.5 + Vector2(0.0, h1),
			p1 - across * 0.5 + Vector2(0.0, h1),
		]), step_top_color.lightened(0.03 * float(i % 3)))
		_visual_root.add_child(top)

		# Contrahuella vertical en el borde de entrada del peldaño.
		var riser: Polygon2D = _make_step_polygon(PackedVector2Array([
			p0 - across * 0.5 + Vector2(0.0, h0),
			p0 + across * 0.5 + Vector2(0.0, h0),
			p0 + across * 0.5 + Vector2(0.0, h1),
			p0 - across * 0.5 + Vector2(0.0, h1),
		]), step_riser_color)
		_visual_root.add_child(riser)

		# Laterales: solo el lado lejano. El lado cercano a la cámara taparía
		# las huellas con un muro macizo y la escalera parecería un poste; las
		# contrahuellas ya dan volumen suficiente.
		var far_offset: Vector2 = across * 0.5 * -1.0
		var side_face: Polygon2D = _make_step_polygon(PackedVector2Array([
			p0 + far_offset,
			p1 + far_offset,
			p1 + far_offset + Vector2(0.0, h1),
			p0 + far_offset + Vector2(0.0, h0),
		]), step_side_color)
		_visual_root.add_child(side_face)


func _make_step_polygon(points: PackedVector2Array, color: Color) -> Polygon2D:
	var poly: Polygon2D = Polygon2D.new()
	poly.polygon = points
	poly.color = color
	poly.antialiased = true
	_visual_polygon_count += 1
	for p: Vector2 in points:
		_visual_min_y = minf(_visual_min_y, p.y)
		_visual_max_y = maxf(_visual_max_y, p.y)
	return poly


## Altura real dibujada por los peldaños, en píxeles de pantalla.
func get_visual_height_px() -> float:
	return _visual_max_y - _visual_min_y


func get_visual_polygon_count() -> int:
	return _visual_polygon_count


func get_visual_root() -> Node2D:
	return _visual_root


func _physics_process(_delta: float) -> void:
	if not monitoring:
		_clear_tracking()
		return
	# Recuperar el jugador por solape: al cruzar el extremo, body_exited puede
	# llegar antes que este proceso y perderíamos el disparo.
	if _tracked == null or not is_instance_valid(_tracked):
		var player: PlayerController = get_tree().get_first_node_in_group(&"player") as PlayerController
		if player != null and player.current_floor == floor_index and overlaps_body(player):
			_begin_tracking(player)
	if _tracked == null or not is_instance_valid(_tracked):
		return
	if _tracked.current_floor != floor_index:
		_clear_tracking()
		return

	_progress = _progress_for(_tracked.global_position)
	if not _entry_valid:
		# Entrada lateral en un tramo medio/alto: no se sube por arte de magia.
		# Hay que salir y volver a entrar por la base.
		return

	_apply_visual_height(_progress)
	if _progress >= transition_progress:
		_finish_transition()


func _progress_for(world_pos: Vector2) -> float:
	return clampf((world_pos - global_position).dot(_direction) / _length, 0.0, 1.0)


func _begin_tracking(player: PlayerController) -> void:
	_tracked = player
	_progress = _progress_for(player.global_position)
	_entry_progress = _progress
	# Solo es una entrada legítima si viene de la base del tramo. Si aparece
	# directamente en el tercer escalón, no se dispara el cambio de planta.
	_entry_valid = _entry_progress <= 0.35
	if not _entry_valid:
		player.set_visual_height_offset(0.0)
		player.z_index = 0


func _apply_visual_height(progress: float) -> void:
	if _tracked == null:
		return
	var height: float = _height_sign * progress * IsoConfig.LEVEL_HEIGHT_PX
	_tracked.set_visual_height_offset(height)
	var climbing: bool = absf(height) > 0.5
	_tracked.z_index = CLIMB_RENDER_Z if climbing else 0
	if _visual_root != null:
		_visual_root.z_index = STAIRS_CLIMB_RENDER_Z if climbing else -1


func _finish_transition() -> void:
	if _tracked == null:
		return
	var actor: PlayerController = _tracked
	# Llegar al extremo con la altura completa; `switch_player_to_floor`
	# compensa la altura de planta y reinicia el offset en el mismo fotograma.
	actor.set_visual_height_offset(_height_sign * IsoConfig.LEVEL_HEIGHT_PX)
	_tracked = null
	_entry_valid = false
	if _visual_root != null:
		_visual_root.z_index = -1
	floor_transition_requested.emit(actor, target_floor, actor.global_position)


func _clear_tracking() -> void:
	if _tracked != null and is_instance_valid(_tracked):
		_tracked.set_visual_height_offset(0.0)
		_tracked.z_index = 0
	if _visual_root != null:
		_visual_root.z_index = -1
	_tracked = null
	_progress = 0.0
	_entry_progress = 0.0
	_entry_valid = false


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerController and body.current_floor == floor_index:
		_begin_tracking(body as PlayerController)


func _on_body_exited(body: Node2D) -> void:
	if body == _tracked:
		_clear_tracking()


## La rampa se recorre andando; [E] no debe teletransportar.
func interact(_actor: Node2D) -> void:
	pass


func get_prompt_text() -> String:
	return ""


func set_floor_active(active: bool) -> void:
	monitoring = active
	_set_rails_active(active)
	if _visual_root != null:
		_visual_root.visible = active
	if not active:
		_clear_tracking()


## Las plantas inactivas siguen en el árbol: sus raíles deben apagarse para no
## bloquear al jugador que camina por la misma posición en otra planta.
func _set_rails_active(active: bool) -> void:
	if _rails == null:
		return
	for child: Node in _rails.get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).set_deferred("disabled", not active)


## True si `world_pos` cae dentro del pasillo de la rampa. El hueco de la
## planta superior no tiene baldosa, así que el sistema de caída debe saber que
## la escalera sostiene al jugador y no debe dejarlo caer por el hueco.
func supports_world_position(world_pos: Vector2) -> bool:
	if not monitoring or not is_inside_tree():
		return false
	var local: Vector2 = world_pos - global_position
	var along: float = local.dot(_direction)
	if along < -4.0 or along > _length + 4.0:
		return false
	return absf(local.dot(_perpendicular)) <= corridor_width * 0.5 + 2.0


## Expuesto para pruebas: altura visual actual dentro del tramo (0..1).
func get_progress() -> float:
	return _progress
