class_name DoorInteractable
extends Interactable
## Interactive door with dynamic collision, lock state, and noise emission.

signal toggled(is_open: bool)

@export var is_open: bool = false
@export var is_locked: bool = false

var _edge_collision_mode: bool = false
var _floor_is_active: bool = true

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _blocker_shape: CollisionShape2D = $StaticBody2D/CollisionShape2D
@onready var _occluder: LightOccluder2D = $LightOccluder2D


func _ready() -> void:
	super._ready()
	_apply_visual_and_physics()


func interact(actor: Node2D) -> void:
	if is_locked:
		EventBus.noise_emitted.emit(global_position, floor_index, 180.0, actor.get_instance_id())
		EventBus.notification_pushed.emit("La puerta está cerrada con llave.", &"warning")
		return

	# En headless (tests) o si no hay HUD con ActionProgress, acción instantánea.
	if DisplayServer.get_name() == "headless" or not _has_action_progress(actor):
		_do_toggle(actor)
		return

	# Duración: 0.8s abrir, 0.6s cerrar.
	var duration: float = 0.8 if not is_open else 0.6
	var label: String = "Abriendo puerta" if not is_open else "Cerrando puerta"

	if actor.has_method("start_timed_action"):
		actor.start_timed_action(duration, label, Callable(self, "_do_toggle").bind(actor))
	else:
		_do_toggle(actor)


func _do_toggle(actor: Node2D) -> void:
	is_open = not is_open
	_apply_visual_and_physics()
	_sync_edge_state()
	EventBus.noise_emitted.emit(global_position, floor_index, 150.0, actor.get_instance_id())
	toggled.emit(is_open)


func get_prompt_text() -> String:
	if is_locked:
		return "[E] Puerta cerrada con llave"
	return "[E] Cerrar puerta" if is_open else "[E] Abrir puerta"


func set_floor_active(active: bool) -> void:
	_floor_is_active = active
	monitorable = active
	_blocker_shape.set_deferred("disabled", not active or is_open or _edge_collision_mode)
	if _occluder != null:
		_occluder.visible = active and not is_open


func set_edge_collision_mode(enabled: bool) -> void:
	_edge_collision_mode = enabled
	if _blocker_shape != null:
		_blocker_shape.set_deferred("disabled", enabled or is_open or not _floor_is_active)


## El edificio que tapa al jugador se corta por altura. Las puertas son sprites
## de altura completa que sobresaldrían del zócalo cortado, así que se ocultan
## mientras dura el corte. La pieza de muro conserva su hueco de puerta.
func set_occlusion_cut(active: bool) -> void:
	if _sprite != null:
		_sprite.visible = not active


## Acompaña el fundido de los muros delanteros del cutaway interior: el sprite
## de la puerta usa la misma mezcla que el muro de la celda, así no queda opaca
## sobre una pared casi transparente. `self_modulate` no pisa el frame ni el
## tinte de otros estados.
func set_cutaway_fade(alpha: float) -> void:
	if _sprite != null:
		_sprite.self_modulate.a = clampf(alpha, 0.0, 1.0)


func _apply_visual_and_physics() -> void:
	if _sprite != null:
		_sprite.frame = 1 if is_open else 0
	if _blocker_shape != null:
		_blocker_shape.set_deferred("disabled", is_open or _edge_collision_mode or not _floor_is_active)
	if _occluder != null:
		_occluder.visible = not is_open


func _sync_edge_state() -> void:
	if edge_grid == null or edge_opening_flag == 0:
		return
	edge_grid.set_edge(edge_cell.x, edge_cell.y, floor_index, edge_opening_flag, true)
	var open_flag: int = EdgeGrid.DOOR_OPEN_N if edge_opening_flag == EdgeGrid.DOOR_N else EdgeGrid.DOOR_OPEN_W
	edge_grid.set_edge(edge_cell.x, edge_cell.y, floor_index, open_flag, is_open)


func _has_action_progress(actor: Node2D) -> bool:
	if not actor.has_method("start_timed_action"):
		return false
	var hud: Node = actor.get("_hud")
	return hud != null and hud.has_node("ActionProgress")