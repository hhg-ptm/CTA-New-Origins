class_name StairsInteractable
extends Interactable
## Rampa física entre dos plantas. Se recorre caminando: al llegar al extremo
## de salida se emite el cambio de planta en la posición actual del jugador,
## sin teletransporte ni pulsar [E].
##
## El nodo se coloca en el extremo de entrada; `exit_offset` apunta al extremo
## de salida en coordenadas locales de la planta de origen. El área de detección
## cubre todo el tramo para que el jugador pueda caminarlo sin colisionar.

signal floor_transition_requested(actor: Node2D, target_floor: int, target_world_pos: Vector2)

@export var target_floor: int = 1
## Extremo de salida, relativo a la posición del nodo y en coordenadas locales
## de la planta de origen.
@export var exit_offset: Vector2 = Vector2(0.0, -192.0)
## Anchura del pasillo de la rampa (perpendicular al recorrido).
@export var corridor_width: float = 44.0
## Distancia al extremo de salida que dispara el cambio de planta.
@export var arrival_radius: float = 30.0

var _tracked: PlayerController
var _shape: CollisionShape2D


func _ready() -> void:
	# No usamos la capa de interactables: la rampa detecta cuerpos, no [E].
	collision_layer = 0
	collision_mask = 2 # Layer 2: Player
	monitoring = true
	monitorable = false
	_configure_shape()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _configure_shape() -> void:
	for child: Node in get_children():
		if child is CollisionShape2D:
			_shape = child as CollisionShape2D
			break
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape)
	var length: float = exit_offset.length()
	if length < 1.0:
		length = 1.0
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(corridor_width, length)
	_shape.shape = rect
	_shape.position = exit_offset * 0.5
	_shape.rotation = exit_offset.angle() - PI * 0.5


func _physics_process(_delta: float) -> void:
	if not monitoring:
		_tracked = null
		return
	# Recuperar el jugador por solape: al cruzar el extremo, body_exited puede
	# llegar antes que este proceso y perderíamos el disparo.
	if _tracked == null or not is_instance_valid(_tracked):
		var player: PlayerController = get_tree().get_first_node_in_group(&"player") as PlayerController
		if player != null and player.current_floor == floor_index and overlaps_body(player):
			_tracked = player
	if _tracked == null or not is_instance_valid(_tracked):
		return
	if _tracked.current_floor != floor_index:
		_tracked = null
		return
	var exit_global: Vector2 = to_global(exit_offset)
	if _tracked.global_position.distance_to(exit_global) <= arrival_radius:
		var actor: PlayerController = _tracked
		_tracked = null
		floor_transition_requested.emit(actor, target_floor, actor.global_position)


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerController and body.current_floor == floor_index:
		_tracked = body as PlayerController


func _on_body_exited(body: Node2D) -> void:
	if body == _tracked:
		_tracked = null


## La rampa se recorre andando; [E] no debe teletransportar.
func interact(_actor: Node2D) -> void:
	pass


func get_prompt_text() -> String:
	return ""


func set_floor_active(active: bool) -> void:
	monitoring = active
	if not active:
		_tracked = null
