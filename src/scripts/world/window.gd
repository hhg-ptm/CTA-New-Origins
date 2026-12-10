class_name WindowInteractable
extends Interactable
## Interactive window that blocks movement when closed and supports curtains for LoS.

@export var is_open: bool = false
@export var curtains_closed: bool = false

var _edge_collision_mode: bool = false
var _floor_is_active: bool = true

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _blocker_shape: CollisionShape2D = $StaticBody2D/CollisionShape2D
@onready var _vision_shape: CollisionShape2D = $VisionBody2D/CollisionShape2D
@onready var _occluder: LightOccluder2D = $LightOccluder2D


func _ready() -> void:
	super._ready()
	_apply_state()


func interact(actor: Node2D) -> void:
	# En headless (tests) o si no hay HUD con ActionProgress, acción instantánea.
	if DisplayServer.get_name() == "headless" or not _has_action_progress(actor):
		_do_toggle_window(actor)
		return

	# Duración: 0.7s abrir, 0.5s cerrar.
	var duration: float = 0.7 if not is_open else 0.5
	var label: String = "Abriendo ventana" if not is_open else "Cerrando ventana"

	if actor.has_method("start_timed_action"):
		actor.start_timed_action(duration, label, Callable(self, "_do_toggle_window").bind(actor))
	else:
		_do_toggle_window(actor)


func _do_toggle_window(actor: Node2D) -> void:
	is_open = not is_open
	_apply_state()
	_sync_edge_state()
	EventBus.noise_emitted.emit(global_position, floor_index, 130.0, actor.get_instance_id())


func interact_alt(actor: Node2D) -> void:
	# En headless (tests) o si no hay HUD con ActionProgress, acción instantánea.
	if DisplayServer.get_name() == "headless" or not _has_action_progress(actor):
		_do_toggle_curtains(actor)
		return

	# Duración: 0.4s para cortinas.
	var duration: float = 0.4
	var label: String = "Abriendo cortinas" if curtains_closed else "Cerrando cortinas"

	if actor.has_method("start_timed_action"):
		actor.start_timed_action(duration, label, Callable(self, "_do_toggle_curtains").bind(actor))
	else:
		_do_toggle_curtains(actor)


func _do_toggle_curtains(actor: Node2D) -> void:
	curtains_closed = not curtains_closed
	_apply_state()
	_sync_edge_state()


func get_prompt_text() -> String:
	var win_text: String = "[E] Cerrar ventana" if is_open else "[E] Abrir ventana"
	var cur_text: String = "[C] Abrir cortinas" if curtains_closed else "[C] Cerrar cortinas"
	return "%s  |  %s" % [win_text, cur_text]


## La ventana ofrece dos acciones: abrir/cerrar y cortinas.
func get_context_actions() -> Array[String]:
	var actions: Array[String] = []
	actions.append("Cerrar ventana" if is_open else "Abrir ventana")
	actions.append("Abrir cortinas" if curtains_closed else "Cerrar cortinas")
	return actions


func set_floor_active(active: bool) -> void:
	_floor_is_active = active
	monitorable = active
	_blocker_shape.set_deferred("disabled", not active or is_open or _edge_collision_mode)
	_vision_shape.set_deferred("disabled", not active or not curtains_closed)
	if _occluder != null:
		_occluder.visible = active and curtains_closed


func set_edge_collision_mode(enabled: bool) -> void:
	_edge_collision_mode = enabled
	if _blocker_shape != null:
		_blocker_shape.set_deferred("disabled", enabled or is_open or not _floor_is_active)


## Igual que la puerta: la ventana es un sprite de altura completa y debe
## fundirse con el muro delantero del cutaway interior, no quedar opaca.
func set_cutaway_fade(alpha: float) -> void:
	if _sprite != null:
		_sprite.self_modulate.a = clampf(alpha, 0.0, 1.0)


## El sprite mide 96 px y el zócalo del edificio cortado ~52 px: la ventana
## sobresaldría y parecería flotar. Se oculta durante la oclusión; la pieza de
## muro ya dibuja el hueco de la ventana.
func set_occlusion_cut(active: bool) -> void:
	if _sprite != null:
		_sprite.visible = not active


func _apply_state() -> void:
	if _sprite != null:
		_sprite.frame = 3 if is_open else 2
		_sprite.modulate = Color(0.55, 0.52, 0.60, 1.0) if curtains_closed else Color.WHITE
	if _blocker_shape != null:
		_blocker_shape.set_deferred("disabled", is_open or _edge_collision_mode or not _floor_is_active)
	if _vision_shape != null:
		_vision_shape.set_deferred("disabled", not curtains_closed)
	if _occluder != null:
		_occluder.visible = curtains_closed


func _sync_edge_state() -> void:
	if edge_grid == null or edge_opening_flag == 0:
		return
	edge_grid.set_edge(edge_cell.x, edge_cell.y, floor_index, edge_opening_flag, true)
	var curtain_flag: int = EdgeGrid.CURTAIN_CLOSED_N if edge_opening_flag == EdgeGrid.WINDOW_N else EdgeGrid.CURTAIN_CLOSED_W
	var open_flag: int = EdgeGrid.WINDOW_OPEN_N if edge_opening_flag == EdgeGrid.WINDOW_N else EdgeGrid.WINDOW_OPEN_W
	edge_grid.set_edge(edge_cell.x, edge_cell.y, floor_index, open_flag, is_open)
	edge_grid.set_edge(edge_cell.x, edge_cell.y, floor_index, curtain_flag, curtains_closed)


func _has_action_progress(actor: Node2D) -> bool:
	if not actor.has_method("start_timed_action"):
		return false
	var hud: Node = actor.get("_hud")
	return hud != null and hud.has_node("ActionProgress")

