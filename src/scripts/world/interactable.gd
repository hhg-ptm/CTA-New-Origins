class_name Interactable
extends Area2D
## Base class for world objects the player or NPCs can interact with.

enum WallSide { AUTO, NORTH, SOUTH, EAST, WEST }

@export var floor_index: int = 0
@export var prompt_label: String = "Interactuar"
@export var wall_side: WallSide = WallSide.AUTO

var edge_grid: EdgeGrid
var edge_cell: Vector2i = Vector2i.ZERO
var edge_opening_flag: int = 0


func configure_edge_state(grid: EdgeGrid, cell: Vector2i, opening_flag: int) -> void:
	edge_grid = grid
	edge_cell = cell
	edge_opening_flag = opening_flag
	_sync_edge_state()


func _sync_edge_state() -> void:
	if edge_grid == null or edge_opening_flag == 0:
		return
	edge_grid.set_edge(edge_cell.x, edge_cell.y, floor_index, edge_opening_flag, true)


func _ready() -> void:
	collision_layer = 16 # Layer 5: Interactables
	collision_mask = 0
	monitoring = false
	monitorable = true
	# Ensure a default interaction shape exists for code-created instances.
	if get_node_or_null("InteractShape") == null:
		var shape: CollisionShape2D = CollisionShape2D.new()
		shape.name = "InteractShape"
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = 32.0
		shape.shape = circle
		add_child(shape)


func interact(_actor: Node2D) -> void:
	pass


func interact_alt(_actor: Node2D) -> void:
	pass


func get_prompt_text() -> String:
	return "[E] %s" % prompt_label


## Acciones que ofrece el menú contextual (clic derecho). Por defecto, la
## acción principal de [E] sin el prefijo de tecla. Las subclases pueden
## devolver más de una.
func get_context_actions() -> Array[String]:
	var raw: String = get_prompt_text()
	raw = raw.replace("[E] ", "").replace("[C] ", "")
	if "|" in raw:
		raw = raw.get_slice("|", 0).strip_edges()
	var actions: Array[String] = []
	if not raw.is_empty():
		actions.append(raw)
	return actions


## Ejecuta la acción elegida en el menú: la primera equivale a [E] y la segunda
## a la acción alternativa (interact_alt, p. ej. cortinas).
func perform_context_action(actor: Node2D, action: String) -> void:
	var actions: Array[String] = get_context_actions()
	if actions.is_empty() or action == actions[0]:
		interact(actor)
	elif actions.size() > 1 and action == actions[1]:
		interact_alt(actor)


func set_floor_active(_active: bool) -> void:
	pass


## La oclusión corta los muros por altura; las puertas son sprites de altura
## completa y sobresaldrían del zócalo, así que se ocultan durante el corte.
func set_occlusion_cut(_active: bool) -> void:
	pass


## El recorte interior funde los muros delanteros de la vivienda. Puertas y
## ventanas son sprites de altura completa que se dibujan por delante del muro
## recortado; si no acompañan ese fundido quedan opacas y parecen flotar.
func set_cutaway_fade(_alpha: float) -> void:
	pass
