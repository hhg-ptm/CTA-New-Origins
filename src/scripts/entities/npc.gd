class_name NPC
extends CharacterBody2D
## Fictional civilian NPC with a simple waypoint routine.
## K1.6/D7: usa un CharacterViewport del pool (humanoide 3D -> textura 2D) para
## que los viandantes sean visibles y animados en la escena principal.

const VIEWPORT_POOL_GROUP: StringName = &"viewport_pool"
const VIEWPORT_SCRIPT: Script = preload("res://scripts/render/character_viewport.gd")

@export var npc_name: String = "Vecino"
@export var walk_speed: float = 90.0
@export var waypoints: Array[Vector2] = []
@export var shirt_color: Color = Color("#6f584c")
@export var pants_color: Color = Color("#2f333a")
@export var hair_color: Color = Color("#3a2b22")
## Variantes de ropa visibles (sobre el modelo Blender base) para que los NPC
## no sean todos iguales sin duplicar modelos.
@export var wear_cap: bool = false
@export var wear_badge: bool = false
@export var wear_bag: bool = false
@export var wear_apron: bool = false

var _waypoint_index: int = 0
var _pause_timer: float = 0.0
var _stuck_timer: float = 0.0
var _lod_skip: int = 0

var _char_viewport: CharacterViewport = null
var _viewport_pool: Node = null
var _sprite: Sprite2D = null
var _last_dir: int = 2


func _ready() -> void:
	add_to_group(&"npc")
	collision_layer = 4 # Layer 3: NPCs
	collision_mask = 1 # Layer 1: World_Walls
	motion_mode = MOTION_MODE_FLOATING
	_setup_visual()
	if get_node_or_null("CollisionShape2D") == null:
		var shape: CollisionShape2D = CollisionShape2D.new()
		var circle: CircleShape2D = CircleShape2D.new()
		circle.radius = 10.0
		shape.shape = circle
		add_child(shape)


func _setup_visual() -> void:
	if get_node_or_null("Shadow") == null:
		var shadow: Polygon2D = Polygon2D.new()
		shadow.name = "Shadow"
		shadow.z_index = -1
		shadow.color = Color(0.0, 0.0, 0.0, 0.28)
		shadow.polygon = PackedVector2Array([
			Vector2(-14, 0), Vector2(-9, -5), Vector2(0, -7), Vector2(9, -5),
			Vector2(14, 0), Vector2(9, 5), Vector2(0, 7), Vector2(-9, 5),
		])
		add_child(shadow)

	_sprite = Sprite2D.new()
	_sprite.name = "CharacterSprite"
	_sprite.offset = CharacterViewport.FEET_SPRITE_OFFSET
	_sprite.scale = Vector2.ONE * CharacterViewport.SPRITE_SCALE
	_sprite.centered = true
	add_child(_sprite)
	# En headless (tests) no hace falta renderizar el modelo 3D.
	if OS.has_feature("headless"):
		return
	_viewport_pool = get_tree().get_first_node_in_group(VIEWPORT_POOL_GROUP)
	if _viewport_pool != null:
		_char_viewport = _viewport_pool.call("acquire", get_instance_id(), true) as CharacterViewport
	else:
		# Fallback: viewport local si el pool aún no existe.
		_char_viewport = VIEWPORT_SCRIPT.new() as CharacterViewport
		_char_viewport.use_3d_model = true
		_char_viewport.size = Vector2i(128, 256)
		add_child(_char_viewport)
	if _char_viewport != null:
		_char_viewport.set_appearance(shirt_color, pants_color, hair_color)
		_char_viewport.set_accessory("Cap", wear_cap)
		_char_viewport.set_accessory("Badge", wear_badge)
		_char_viewport.set_accessory("Bag", wear_bag)
		_char_viewport.set_accessory("Apron", wear_apron)
		_sprite.texture = _char_viewport.get_texture()


func _exit_tree() -> void:
	if _viewport_pool != null and is_instance_valid(_viewport_pool) and _char_viewport != null:
		_viewport_pool.call("release", get_instance_id())
	_viewport_pool = null
	_char_viewport = null


func _physics_process(delta: float) -> void:
	_tick(delta)
	_update_visual()


func _tick(delta: float) -> void:
	if waypoints.is_empty():
		velocity = Vector2.ZERO
		return
	# LOD: far NPCs update less frequently, scaling step_delta accordingly.
	var step_delta: float = delta
	var players: Array = get_tree().get_nodes_in_group(&"player")
	if not players.is_empty():
		var p: Node2D = players[0] as Node2D
		if p != null and global_position.distance_to(p.global_position) > 800.0:
			_lod_skip += 1
			if _lod_skip % 3 != 0:
				return
			step_delta = delta * 3.0
	if _pause_timer > 0.0:
		_pause_timer -= step_delta
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var target: Vector2 = waypoints[_waypoint_index]
	var to_target: Vector2 = target - global_position
	if to_target.length() < 16.0:
		_waypoint_index = (_waypoint_index + 1) % waypoints.size()
		_pause_timer = 1.0
		_stuck_timer = 0.0
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var dir: Vector2 = to_target.normalized()
	velocity = dir * walk_speed
	move_and_slide()
	if is_on_wall():
		_stuck_timer += step_delta
		if _stuck_timer > 0.75:
			_stuck_timer = 0.0
			_waypoint_index = (_waypoint_index + 1) % waypoints.size()
	else:
		_stuck_timer = 0.0


func _update_visual() -> void:
	if _char_viewport == null or _sprite == null:
		return
	var moving: bool = velocity.length() > 5.0
	if not velocity.is_zero_approx():
		_last_dir = IsoMath.get_direction_index_8(velocity)
	_char_viewport.set_direction(_last_dir)
	_char_viewport.set_animation_state("walk" if moving else "idle")
	_sprite.texture = _char_viewport.get_texture()


## Dirección visual actual (0-7). Expuesta para tests.
func get_visual_direction() -> int:
	return _last_dir


func interact(_actor: Node2D) -> void:
	EventBus.notification_pushed.emit("%s: Hola, ¿qué tal?" % npc_name, &"info")


## Acciones del menú contextual (clic derecho) para un NPC.
func get_context_actions() -> Array[String]:
	var actions: Array[String] = []
	actions.append("Hablar con %s" % npc_name)
	return actions


func perform_context_action(actor: Node2D, _action: String) -> void:
	interact(actor)


func get_prompt_text() -> String:
	return "[E] Hablar con %s" % npc_name
