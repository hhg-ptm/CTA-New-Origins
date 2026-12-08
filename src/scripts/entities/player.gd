class_name PlayerController
extends CharacterBody2D
## Isometric 8-direction player controller with walk/sprint/sneak, interaction,
## vision cone, flashlight, and noise emission.
## Uses CharacterViewport (3D model in SubViewport) for rendering.

const CHARACTER_VIEWPORT_POOL: Script = preload("res://scripts/render/character_viewport_pool.gd")
const HUD_SCRIPT: Script = preload("res://scripts/ui/hud.gd")

enum MoveState {
	IDLE,
	SNEAK,
	WALK,
	SPRINT,
}

@export var walk_speed: float = 180.0
@export var sprint_speed: float = 300.0
@export var sneak_speed: float = 95.0
@export var acceleration: float = 16.0
@export var friction: float = 18.0
@export var footstep_interval_walk: float = 0.42
@export var footstep_interval_sprint: float = 0.26

var facing_index: int = 2 # Default: South
var current_floor: int = 0
var move_state: MoveState = MoveState.IDLE
var flashlight_on: bool = false
var current_vehicle: Vehicle = null
## Altura visual sobre el plano de la planta (rampas y caídas). No cambia
## `global_position`: la lógica de celdas y plantas sigue usando el plano.
var _visual_height: float = 0.0
var _movement_locked: bool = false
## Permite fijar la dirección de mirada en pruebas y capturas sin depender del
## ratón. En juego normal queda en cero y manda el cursor.
var aim_override: Vector2 = Vector2.ZERO

var _step_timer: float = 0.0
var _nearby_interactables: Array[Interactable] = []
var _base_sprite_pos: Vector2
var _base_vision_pos: Vector2
var _base_flashlight_pos: Vector2
var _base_camera_pos: Vector2
var _base_shadow_scale: Vector2
var _base_shadow_alpha: float

# CharacterViewport (3D render) management.
var _char_viewport: SubViewport = null
var _viewport_pool: Node = null
var _use_3d_model: bool = true
var _prev_move_state: MoveState = MoveState.IDLE
var _prev_facing_index: int = 2

@onready var _shadow: Polygon2D = $Shadow
@onready var _sprite: Sprite2D = $CharacterSprite
@onready var _interaction_area: Area2D = $InteractionArea
@onready var _vision: VisionComponent = $VisionComponent
@onready var _flashlight: PointLight2D = $Flashlight
@onready var _inventory_component: InventoryComponent = $InventoryComponent
@onready var _needs_component: NeedsComponent = $NeedsComponent
@onready var _body_health_component: BodyHealthComponent = $BodyHealthComponent
@onready var _equipment_component: EquipmentComponent = $EquipmentComponent
@onready var _skills_component: SkillsComponent = $SkillsComponent
@onready var _camera: Camera2D = $IsoCamera

# HUD reference for timed actions.
var _hud: Node = null


func _ready() -> void:
	add_to_group(&"player")
	_interaction_area.area_entered.connect(_on_interactable_entered)
	_interaction_area.area_exited.connect(_on_interactable_exited)

	_flashlight.texture = LightTextureFactory.create_cone_light(512, 34.0)
	_flashlight.enabled = flashlight_on

	if _needs_component != null and _equipment_component != null:
		_needs_component.equipment = _equipment_component

	_base_sprite_pos = _sprite.position
	_base_vision_pos = _vision.position
	_base_flashlight_pos = _flashlight.position
	_base_camera_pos = _camera.position
	_base_shadow_scale = _shadow.scale
	_base_shadow_alpha = _shadow.color.a
	_detach_camera()

	# Adquirir CharacterViewport del pool (se hace en TestWorld tras crear el pool).
	# Si no hay pool, crear uno local.
	# En modo headless (tests), no adquirir viewport para evitar timeouts en reload.
	if DisplayServer.get_name() != "headless":
		_ensure_viewport()
	else:
		# En headless, el sprite usa su textura original (fallback 8-dir).
		# La textura ya está asignada en el .tscn (player_placeholder_8dir.png).
		pass


func _ensure_viewport() -> void:
	if _char_viewport != null:
		return
	var pool: Node = get_viewport_pool()
	if pool != null:
		_char_viewport = pool.call("acquire", get_instance_id(), _use_3d_model)
		_viewport_pool = pool
	else:
		# Fallback: crear viewport local.
		var vp_script: Script = preload("res://scripts/render/character_viewport.gd")
		_char_viewport = vp_script.new() as CharacterViewport
		_char_viewport.use_3d_model = _use_3d_model
		_char_viewport.size = Vector2i(128, 256)
		add_child(_char_viewport)
	# Conectar textura del viewport al sprite 2D.
	_char_viewport.set_appearance(Color("#3f6382"), Color("#2e3540"), Color("#3b2d23"))
	_sprite.texture = _char_viewport.get_texture()
	_sprite.offset = CharacterViewport.FEET_SPRITE_OFFSET
	_sprite.scale = Vector2.ONE * CharacterViewport.SPRITE_SCALE
	_sprite.centered = true


func _enter_tree() -> void:
	# Al cambiar de planta el jugador se reparenta: `_exit_tree()` libera su
	# CharacterViewport y, como `_ready()` no se vuelve a ejecutar, el sprite se
	# quedaba con la última textura y la animación congelada. Al reentrar hay
	# que volver a pedir un viewport al pool.
	if DisplayServer.get_name() != "headless" and _char_viewport == null:
		call_deferred("_ensure_viewport")


func _exit_tree() -> void:
	if _viewport_pool != null and _char_viewport != null:
		_viewport_pool.call("release", get_instance_id())
	_viewport_pool = null
	_char_viewport = null


## Obtiene un viewport del pool por ID (para fallback sprites).
func get_pooled_viewport(user_id: int) -> CharacterViewport:
	if _viewport_pool != null:
		return _viewport_pool.call("get_pooled_viewport", user_id)
	return null


## Obtiene el pool de viewports desde TestWorld (o autoload si existe).
func get_viewport_pool() -> Node:
	var root: Node = get_tree().current_scene
	if root != null:
		# Buscar recursivamente en el árbol (el pool está en TestWorld).
		var pool: Node = _find_viewport_pool(root)
		if pool != null:
			return pool
	# Buscar en autoloads
	if Engine.has_singleton("ViewportPool"):
		return Engine.get_singleton("ViewportPool") as Node
	return null


func _find_viewport_pool(node: Node) -> Node:
	if node.has_node("ViewportPool"):
		return node.get_node("ViewportPool")
	for child: Node in node.get_children():
		var found: Node = _find_viewport_pool(child)
		if found != null:
			return found
	return null


## Desplaza solo la parte visual (sprite, luces y cámara) para que el jugador
## suba o baje por una rampa sin falsear su celda/planta lógica.
func set_visual_height_offset(offset: float) -> void:
	_visual_height = offset
	_sprite.position.y = _base_sprite_pos.y + offset
	_vision.position.y = _base_vision_pos.y + offset
	_flashlight.position.y = _base_flashlight_pos.y + offset
	# La sombra se queda en el plano: al subir por la rampa o caer, su tamaño
	# y opacidad se reducen para no parecer una mancha pegada al personaje.
	var height_ratio: float = clampf(absf(offset) / IsoConfig.LEVEL_HEIGHT_PX, 0.0, 1.5)
	_shadow.scale = _base_shadow_scale * (1.0 - 0.25 * height_ratio)
	var shadow_color: Color = _shadow.color
	shadow_color.a = _base_shadow_alpha * (1.0 - 0.45 * height_ratio)
	_shadow.color = shadow_color


func get_visual_height_offset() -> float:
	return _visual_height


## La cámara no puede colgar del jugador: al cambiar de planta el jugador se
## reparenta y la cámara saldría del árbol, reiniciando su suavizado. Ese
## reinicio resolvía de golpe el retraso acumulado durante la rampa y se veía
## como un tirón. Se cuelga de un padre estable y se sigue a mano.
func _detach_camera() -> void:
	if _camera == null:
		return
	var stable_parent: Node = get_parent()
	if stable_parent == null or _camera.get_parent() == stable_parent:
		return
	_camera.reparent(stable_parent)
	_camera.global_position = global_position + _base_camera_pos


func _process(delta: float) -> void:
	if _camera == null or not _camera.is_inside_tree():
		return
	_camera.global_position = global_position + _base_camera_pos + Vector2(0.0, _visual_height)


## Bloquea el control mientras dura una caída o transición.
func set_movement_locked(locked: bool) -> void:
	_movement_locked = locked
	if locked:
		velocity = Vector2.ZERO


func is_movement_locked() -> bool:
	return _movement_locked


func _unhandled_input(event: InputEvent) -> void:
	if GameState.ui_modal_open or _movement_locked:
		return
	if in_vehicle():
		if event.is_action_pressed(&"interact"):
			current_vehicle.exit()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"interact"):
		var target: Interactable = get_closest_interactable()
		if target != null:
			target.interact(self)
			get_viewport().set_input_as_handled()
		else:
			var v: Vehicle = _get_closest_vehicle()
			if v != null:
				if v.enter(self):
					v.start_engine()
				get_viewport().set_input_as_handled()
			else:
				var n: NPC = _get_closest_npc()
				if n != null:
					n.interact(self)
					get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"interact_alt"):
		var target: Interactable = get_closest_interactable()
		if target != null:
			target.interact_alt(self)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		# D6: menú contextual sobre el objeto/NPC bajo el cursor. Se usa la
		# posición del clic (no el ratón actual) para que también funcione con
		# eventos sintéticos y en capturas.
		var click_world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * event.position
		if _open_context_menu(click_world):
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_flashlight"):
		flashlight_on = not flashlight_on
		_flashlight.enabled = flashlight_on
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if in_vehicle():
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if _movement_locked:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if GameState.ui_modal_open:
		if _needs_component != null:
			_needs_component.set_activity(Needs.Activity.IDLE)
		velocity = velocity.lerp(Vector2.ZERO, clampf(delta * friction, 0.0, 1.0))
		move_and_slide()
		return

	var aim_dir: Vector2 = aim_override if not aim_override.is_zero_approx() else get_global_mouse_position() - global_position
	if not aim_dir.is_zero_approx():
		var target_angle: float = aim_dir.angle()
		_vision.set_look_direction(aim_dir)
		_flashlight.rotation = lerp_angle(_flashlight.rotation, target_angle, clampf(delta * 14.0, 0.0, 1.0))

	var raw_input: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var target_dir: Vector2 = IsoMath.compensate_iso_input(raw_input)

	var speed: float = _resolve_move_state(raw_input)
	if _needs_component != null:
		var act: Needs.Activity = Needs.Activity.IDLE
		match move_state:
			MoveState.SNEAK:
				act = Needs.Activity.SNEAK
			MoveState.WALK:
				act = Needs.Activity.WALK
			MoveState.SPRINT:
				act = Needs.Activity.SPRINT
			_:
				act = Needs.Activity.IDLE
		_needs_component.set_activity(act)
		speed *= _needs_component.get_movement_multiplier()
		speed *= WeatherManager.get_movement_modifier()
	var target_velocity: Vector2 = target_dir * speed

	var rate: float = acceleration if not raw_input.is_zero_approx() else friction
	velocity = velocity.lerp(target_velocity, clampf(delta * rate, 0.0, 1.0))

	move_and_slide()

	if not raw_input.is_zero_approx():
		facing_index = IsoMath.get_direction_index_8(raw_input)
		_process_footsteps(delta)
	else:
		_step_timer = 0.0

	# Sincronizar CharacterViewport: estado de animación y dirección.
	if _char_viewport != null:
		var vp_state: String = "idle"
		match move_state:
			MoveState.IDLE:
				vp_state = "idle"
			MoveState.SNEAK:
				vp_state = "walk"  # Sigilo usa animación de caminar
			MoveState.WALK:
				vp_state = "walk"
			MoveState.SPRINT:
				vp_state = "run"
		_char_viewport.set_animation_state(vp_state)
		_char_viewport.set_direction(facing_index)
		# Actualizar textura del sprite 2D desde el viewport.
		_sprite.texture = _char_viewport.get_texture()


func _resolve_move_state(raw_input: Vector2) -> float:
	if raw_input.is_zero_approx():
		move_state = MoveState.IDLE
		return 0.0
	if Input.is_action_pressed(&"sneak"):
		move_state = MoveState.SNEAK
		return sneak_speed
	if Input.is_action_pressed(&"sprint"):
		# Block sprint when exhausted.
		if _needs_component != null and _needs_component.needs.fatigue > 90.0:
			move_state = MoveState.WALK
			return walk_speed
		move_state = MoveState.SPRINT
		return sprint_speed
	move_state = MoveState.WALK
	return walk_speed


func _process_footsteps(delta: float) -> void:
	if move_state == MoveState.SNEAK or move_state == MoveState.IDLE:
		return

	var interval: float = footstep_interval_sprint if move_state == MoveState.SPRINT else footstep_interval_walk
	_step_timer += delta
	if _step_timer >= interval:
		_step_timer = 0.0
		var noise_radius: float = 320.0 if move_state == MoveState.SPRINT else 140.0
		EventBus.noise_emitted.emit(global_position, current_floor, noise_radius, get_instance_id())


func get_inventory() -> Inventory:
	if _inventory_component == null:
		return null
	return _inventory_component.get_inventory()


func set_hud(hud: Node) -> void:
	_hud = hud


## Inicia una acción temporizada a través del HUD.
func start_timed_action(duration: float, label: String, on_complete: Callable, on_cancel: Callable = Callable()) -> void:
	if _hud != null:
		_hud.start_action(duration, label, on_complete, on_cancel)


## Consume un item (comer/beber) con acción temporizada.
## duration_override: si > 0, usa esa duración; si no, calcula según el item (2-5s).
func consume_item(item_id: String, duration_override: float = 0.0) -> void:
	var inventory: Inventory = get_inventory()
	if inventory == null or not inventory.has_item(item_id, 1):
		EventBus.notification_pushed.emit("No tienes ese objeto.", &"warning")
		return

	var item: ItemData = ItemDatabase.get_item(item_id)
	if item == null:
		return

	# Solo comida y bebida son consumibles.
	if not item.is_consumable():
		EventBus.notification_pushed.emit("Ese objeto no se puede consumir.", &"warning")
		return

	# Duración base: 2.5s comida, 2.0s bebida. Override para tests/acciones rápidas.
	var duration: float = duration_override
	if duration <= 0.0:
		duration = 2.5 if item.category == ItemData.Category.FOOD else 2.0

	var label: String = "Comiendo %s" % item.display_name if item.category == ItemData.Category.FOOD else "Bebiendo %s" % item.display_name

	start_timed_action(duration, label, Callable(self, "_do_consume_item").bind(item_id))


func _do_consume_item(item_id: String) -> void:
	var inventory: Inventory = get_inventory()
	if inventory == null or not inventory.has_item(item_id, 1):
		return

	var item: ItemData = ItemDatabase.get_item(item_id)
	if item == null:
		return

	# Remover 1 unidad del inventario.
	inventory.remove_item(item_id, 1)

	# Emitir señal de consumo para que NeedsComponent lo procese.
	EventBus.item_consumed.emit(item_id, item.nutrition, item.hydration)
	EventBus.notification_pushed.emit("Consumido: %s" % item.display_name, &"info")


## Equipa un item en su slot correspondiente con acción temporizada.
func equip_item(item_id: String, duration_override: float = 0.0) -> void:
	var inventory: Inventory = get_inventory()
	var equipment: EquipmentComponent = get_equipment()
	if inventory == null or equipment == null or not inventory.has_item(item_id, 1):
		EventBus.notification_pushed.emit("No tienes ese objeto.", &"warning")
		return

	var item: ItemData = ItemDatabase.get_item(item_id)
	if item == null or item.equip_slot.is_empty():
		EventBus.notification_pushed.emit("Ese objeto no se puede equipar.", &"warning")
		return

	var slot: String = item.equip_slot
	var duration: float = duration_override if duration_override > 0.0 else 1.5
	var label: String = "Equipando %s" % item.display_name

	start_timed_action(duration, label, Callable(self, "_do_equip_item").bind(item_id, slot))


func _do_equip_item(item_id: String, slot: String) -> void:
	var inventory: Inventory = get_inventory()
	var equipment: EquipmentComponent = get_equipment()
	if inventory == null or equipment == null:
		return

	if equipment.equip(item_id, slot, inventory):
		var item: ItemData = ItemDatabase.get_item(item_id)
		EventBus.notification_pushed.emit("Equipado: %s" % item.display_name, &"info")
	else:
		EventBus.notification_pushed.emit("No se pudo equipar.", &"warning")


## Desequipa un slot con acción temporizada.
func unequip_item(slot: String, duration_override: float = 0.0) -> void:
	var inventory: Inventory = get_inventory()
	var equipment: EquipmentComponent = get_equipment()
	if inventory == null or equipment == null:
		return

	var item_id: String = equipment.get_equipped(slot)
	if item_id.is_empty():
		EventBus.notification_pushed.emit("No hay nada equipado en ese slot.", &"warning")
		return

	var item: ItemData = ItemDatabase.get_item(item_id)
	var duration: float = duration_override if duration_override > 0.0 else 1.0
	var label: String = "Desequipando %s" % item.display_name

	start_timed_action(duration, label, Callable(self, "_do_unequip_item").bind(slot, item_id))


func _do_unequip_item(slot: String, item_id: String) -> void:
	var inventory: Inventory = get_inventory()
	var equipment: EquipmentComponent = get_equipment()
	if inventory == null or equipment == null:
		return

	if equipment.unequip(slot, inventory):
		var item: ItemData = ItemDatabase.get_item(item_id)
		EventBus.notification_pushed.emit("Desequipado: %s" % item.display_name, &"info")
	else:
		EventBus.notification_pushed.emit("No se pudo desequipar (inventario lleno).", &"warning")


func set_current_vehicle(v: Vehicle) -> void:
	current_vehicle = v


func in_vehicle() -> bool:
	return current_vehicle != null


func get_needs() -> Needs:
	if _needs_component == null:
		return null
	return _needs_component.needs


func get_body_health() -> BodyHealth:
	if _body_health_component == null:
		return null
	return _body_health_component.body_health


func get_equipment() -> EquipmentComponent:
	return _equipment_component


func get_skills() -> SkillsComponent:
	return _skills_component


func _get_closest_npc() -> NPC:
	var best: NPC = null
	var best_dist: float = 96.0 * 96.0
	for node: Node in get_tree().get_nodes_in_group(&"npc"):
		if node is NPC:
			var n: NPC = node as NPC
			var dist: float = global_position.distance_squared_to(n.global_position)
			if dist < best_dist:
				best_dist = dist
				best = n
	return best


func _get_closest_vehicle() -> Vehicle:
	var best: Vehicle = null
	var best_dist: float = 96.0 * 96.0
	for node: Node in get_tree().get_nodes_in_group(&"vehicle"):
		if node is Vehicle and node != self:
			var v: Vehicle = node as Vehicle
			var dist: float = global_position.distance_squared_to(v.global_position)
			if dist < best_dist:
				best_dist = dist
				best = v
	return best


func get_closest_interactable() -> Interactable:
	var best: Interactable = null
	var best_dist: float = INF
	for item: Interactable in _nearby_interactables:
		if not is_instance_valid(item) or item.floor_index != current_floor:
			continue
		var dist: float = global_position.distance_squared_to(item.global_position)
		if dist < best_dist:
			best_dist = dist
			best = item
	return best


func get_active_prompt() -> String:
	var target: Interactable = get_closest_interactable()
	return target.get_prompt_text() if target != null else ""


func get_move_state_name() -> String:
	match move_state:
		MoveState.SNEAK:
			return "Sigilo"
		MoveState.WALK:
			return "Caminando"
		MoveState.SPRINT:
			return "Esprintando"
		_:
			return "Quieto"


func _on_interactable_entered(area: Area2D) -> void:
	if area is Interactable and area not in _nearby_interactables:
		_nearby_interactables.append(area)


func _on_interactable_exited(area: Area2D) -> void:
	if area is Interactable:
		_nearby_interactables.erase(area)


## D6: abre el menú contextual del objeto/NPC bajo el cursor. Devuelve true si
## había un objetivo con acciones y el HUD lo mostró.
func _open_context_menu(world_pos: Vector2) -> bool:
	if _hud == null or not _hud.has_method("show_context_menu"):
		return false
	var target: Node = get_context_target_at(world_pos)
	if target == null or not target.has_method("get_context_actions"):
		return false
	var actions: Array[String] = []
	for action: Variant in target.call("get_context_actions"):
		actions.append(str(action))
	if actions.is_empty():
		return false
	_hud.call("show_context_menu", world_pos, target, actions)
	return true


## Objetivo del menú contextual: interactable o NPC más cercano al punto de
## clic, con umbral para no abrir el menú sobre el vacío.
func get_context_target_at(world_pos: Vector2) -> Node:
	var best: Node = null
	var best_dist: float = INF

	# Interactables: primero la forma física exacta, luego la cercanía al ancla.
	# Solo cuentan los que están al alcance de interacción del jugador.
	var hit: Interactable = _interactable_at_point(world_pos)
	if hit != null and hit.floor_index == current_floor \
			and global_position.distance_to(hit.global_position) <= 64.0:
		best = hit
		best_dist = world_pos.distance_to(hit.global_position)
	for item: Interactable in _nearby_interactables:
		if not is_instance_valid(item) or item.floor_index != current_floor:
			continue
		var d: float = world_pos.distance_to(item.global_position)
		if d <= 48.0 and d < best_dist:
			best_dist = d
			best = item

	# NPCs: el sprite se dibuja desde los pies hacia arriba, así que se mide la
	# distancia al segmento vertical que ocupa el cuerpo.
	var npc_best: NPC = null
	var npc_dist: float = 28.0
	for node: Node in get_tree().get_nodes_in_group(&"npc"):
		if node is NPC:
			var n: NPC = node as NPC
			if global_position.distance_squared_to(n.global_position) > 96.0 * 96.0:
				continue
			var feet: Vector2 = n.global_position
			var head: Vector2 = feet + Vector2(0.0, -110.0)
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(world_pos, feet, head)
			var d: float = world_pos.distance_to(closest)
			if d < npc_dist:
				npc_dist = d
				npc_best = n
	if npc_best != null and npc_dist <= best_dist:
		best = npc_best
	return best


func _interactable_at_point(world_pos: Vector2) -> Interactable:
	if not is_inside_tree():
		return null
	var params: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	params.position = world_pos
	params.collision_mask = 16 # Layer 5: Interactables
	params.collide_with_areas = true
	params.collide_with_bodies = false
	var hits: Array[Dictionary] = get_world_2d().direct_space_state.intersect_point(params, 8)
	for hit: Dictionary in hits:
		var collider: Object = hit.get("collider")
		if collider is Interactable:
			return collider as Interactable
	return null
