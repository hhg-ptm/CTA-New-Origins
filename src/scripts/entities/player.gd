class_name PlayerController
extends CharacterBody2D
## Isometric 8-direction player controller with walk/sprint/sneak, interaction,
## vision cone, flashlight, and noise emission.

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
## Silueta «de rayos X» que se dibuja sobre una casa opaca cuando el jugador
## camina por detrás y el edificio lo tapa. No abre el edificio ni enseña su
## interior: repite el sprite del jugador por encima de todo con alfa reducida.
const XRAY_ALPHA: float = 0.72
const XRAY_Z: int = 3999
## Permite fijar la dirección de mirada en pruebas y capturas sin depender del
## ratón. En juego normal queda en cero y manda el cursor.
var aim_override: Vector2 = Vector2.ZERO

var _xray_visible: bool = false
var _xray_sprite: Sprite2D

var _step_timer: float = 0.0
var _nearby_interactables: Array[Interactable] = []
var _base_sprite_pos: Vector2
var _base_vision_pos: Vector2
var _base_flashlight_pos: Vector2
var _base_ambient_pos: Vector2
var _base_camera_pos: Vector2
var _base_shadow_scale: Vector2
var _base_shadow_alpha: float

@onready var _shadow: Polygon2D = $Shadow
@onready var _sprite: Sprite2D = $Sprite2D
@onready var _interaction_area: Area2D = $InteractionArea
@onready var _vision: VisionComponent = $VisionComponent
@onready var _flashlight: PointLight2D = $Flashlight
@onready var _ambient_glow: PointLight2D = $AmbientGlow
@onready var _inventory_component: InventoryComponent = $InventoryComponent
@onready var _needs_component: NeedsComponent = $NeedsComponent
@onready var _body_health_component: BodyHealthComponent = $BodyHealthComponent
@onready var _equipment_component: EquipmentComponent = $EquipmentComponent
@onready var _skills_component: SkillsComponent = $SkillsComponent
@onready var _camera: Camera2D = $IsoCamera


func _ready() -> void:
	add_to_group(&"player")
	_interaction_area.area_entered.connect(_on_interactable_entered)
	_interaction_area.area_exited.connect(_on_interactable_exited)

	_flashlight.texture = LightTextureFactory.create_cone_light(512, 34.0)
	_flashlight.enabled = flashlight_on
	_ambient_glow.texture = LightTextureFactory.create_radial_light(256)

	if _needs_component != null and _equipment_component != null:
		_needs_component.equipment = _equipment_component

	_base_sprite_pos = _sprite.position
	_base_vision_pos = _vision.position
	_base_flashlight_pos = _flashlight.position
	_base_ambient_pos = _ambient_glow.position
	_base_camera_pos = _camera.position
	_base_shadow_scale = _shadow.scale
	_base_shadow_alpha = _shadow.color.a
	_build_xray_sprite()
	_detach_camera()


func _exit_tree() -> void:
	if _xray_sprite != null and _xray_sprite.is_inside_tree():
		_xray_sprite.queue_free()


## Crea la copia del sprite que se pintará por encima de la casa cuando esta
## tape al jugador. NO es hijo del jugador (si lo fuera, el Y-sort del jugador
## lo metería detrás de la casa). Se cuelga de la escena actual y se posiciona
## en global_position cada frame.
func _build_xray_sprite() -> void:
	_xray_sprite = Sprite2D.new()
	_xray_sprite.name = &"XraySprite"
	_xray_sprite.texture = _sprite.texture
	_xray_sprite.hframes = _sprite.hframes
	_xray_sprite.vframes = _sprite.vframes
	_xray_sprite.frame = _sprite.frame
	_xray_sprite.offset = _sprite.offset
	_xray_sprite.centered = _sprite.centered
	_xray_sprite.flip_h = _sprite.flip_h
	_xray_sprite.flip_v = _sprite.flip_v
	_xray_sprite.scale = _sprite.scale
	_xray_sprite.z_as_relative = false
	_xray_sprite.z_index = XRAY_Z
	_xray_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_xray_sprite.visible = false
	# Colgar de la escena actual (no del Viewport root), al nivel de YSortRoot
	var scene_root: Node = get_tree().current_scene
	if scene_root != null:
		scene_root.add_child(_xray_sprite)
	else:
		add_child(_xray_sprite)  # fallback: si falla, al menos será hijo del jugador


## FloorManager la enciende cuando un edificio se interpone entre la cámara y
## el jugador. La casa no se recorta; solo se ve esta silueta por encima.
func set_xray_visible(visible: bool) -> void:
	_xray_visible = visible


func is_xray_visible() -> bool:
	return _xray_visible


## Desplaza solo la parte visual (sprite, luces y cámara) para que el jugador
## suba o baje por una rampa sin falsear su celda/planta lógica.
func set_visual_height_offset(offset: float) -> void:
	_visual_height = offset
	_sprite.position.y = _base_sprite_pos.y + offset
	_vision.position.y = _base_vision_pos.y + offset
	_flashlight.position.y = _base_flashlight_pos.y + offset
	_ambient_glow.position.y = _base_ambient_pos.y + offset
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
	_sync_xray_sprite(delta)
	if _camera == null or not _camera.is_inside_tree():
		return
	_camera.global_position = global_position + _base_camera_pos + Vector2(0.0, _visual_height)


## Mantiene la silueta alineada con el sprite real (incluido el offset de la
## rampa) y la funde al aparecer o desaparecer. z=3999 la deja sobre las plantas
## y los tejados, pero por debajo del velo de percepción (z=4000).
## Como ya no es hijo del jugador, la posicionamos en global_position cada frame.
func _sync_xray_sprite(delta: float) -> void:
	if _xray_sprite == null or _sprite == null:
		return
	_xray_sprite.texture = _sprite.texture
	_xray_sprite.hframes = _sprite.hframes
	_xray_sprite.vframes = _sprite.vframes
	_xray_sprite.frame = _sprite.frame
	_xray_sprite.offset = _sprite.offset
	_xray_sprite.scale = _sprite.scale
	_xray_sprite.flip_h = _sprite.flip_h
	_xray_sprite.flip_v = _sprite.flip_v
	# Usar la posición global del sprite real (incluye offset de rampa/caída)
	_xray_sprite.global_position = _sprite.global_position
	var color: Color = _xray_sprite.modulate
	var target_alpha: float = XRAY_ALPHA if _xray_visible else 0.0
	color.a = move_toward(color.a, target_alpha, delta * 6.0)
	_xray_sprite.modulate = color
	_xray_sprite.visible = color.a > 0.01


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
		_sprite.frame = facing_index
		_process_footsteps(delta)
	else:
		_step_timer = 0.0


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
