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

## LOD por distancia: por debajo de `lod_live_distance` el NPC usa su viewport
## 3D en vivo; por encima de `lod_fallback_distance` se cambia a los sprites
## 8-dir pre-renderizados y se devuelve el viewport al pool. Los dos umbrales
## distintos evitan parpadeo al cruzar la frontera (histéresis).
@export var lod_live_distance: float = 560.0
@export var lod_fallback_distance: float = 680.0

var _waypoint_index: int = 0
var _pause_timer: float = 0.0
var _stuck_timer: float = 0.0
var _lod_skip: int = 0

var _char_viewport: CharacterViewport = null
var _viewport_pool: Node = null
var _sprite: Sprite2D = null
var _last_dir: int = 2

var _fallback_textures: Dictionary = {} # state -> direction -> Array[Texture2D]
var _fallback_frame_durations: Dictionary = {} # state -> segundos por fotograma
var _fallback_anim_time: float = 0.0
var _fallback_ready: bool = false
var _fallback_building: bool = false
var _using_fallback: bool = false
var _player_node: Node2D = null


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
	if DisplayServer.get_name() == "headless":
		return
	_viewport_pool = get_tree().get_first_node_in_group(VIEWPORT_POOL_GROUP)
	_char_viewport = _acquire_viewport()
	if _char_viewport != null:
		_apply_appearance(_char_viewport)
		_sprite.texture = _char_viewport.get_texture()


func _acquire_viewport() -> CharacterViewport:
	if _viewport_pool != null:
		return _viewport_pool.call("acquire", get_instance_id(), true) as CharacterViewport
	# Fallback: viewport local si el pool aún no existe.
	var vp: CharacterViewport = VIEWPORT_SCRIPT.new() as CharacterViewport
	vp.use_3d_model = true
	vp.size = Vector2i(128, 256)
	add_child(vp)
	return vp


func _apply_appearance(vp: CharacterViewport) -> void:
	vp.set_appearance(shirt_color, pants_color, hair_color)
	vp.set_accessory("Cap", wear_cap)
	vp.set_accessory("Badge", wear_badge)
	vp.set_accessory("Bag", wear_bag)
	vp.set_accessory("Apron", wear_apron)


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
	if _sprite == null:
		return
	var moving: bool = velocity.length() > 5.0
	if not velocity.is_zero_approx():
		_last_dir = IsoMath.get_direction_index_8(velocity)
	if DisplayServer.get_name() == "headless":
		return
	_update_lod(_player_distance())
	if _using_fallback:
		var tex: Texture2D = _fallback_texture(moving)
		if tex != null:
			_sprite.texture = tex
		return
	if _char_viewport == null:
		return
	_char_viewport.set_direction(_last_dir)
	_char_viewport.set_animation_state("walk" if moving else "idle")
	_sprite.texture = _char_viewport.get_texture()


## Histéresis del LOD: al alejarse se cambia al fallback al superar el umbral
## lejano; al acercarse solo se vuelve al viewport 3D por debajo del cercano.
func should_use_fallback(distance: float, currently_fallback: bool) -> bool:
	if currently_fallback:
		return distance >= lod_live_distance
	return distance > lod_fallback_distance


func _update_lod(distance: float) -> void:
	if should_use_fallback(distance, _using_fallback):
		if _fallback_ready:
			if not _using_fallback:
				_switch_to_fallback()
		elif not _fallback_building and _char_viewport != null:
			_build_fallbacks()
	elif _using_fallback:
		_switch_to_live()


## Pre-renderiza los 8 ángulos en idle/walk/run con la apariencia actual del
## NPC. Se hace cuando el personaje ya está lo bastante lejos como para que el
## giro de captura no se note, y una sola vez por NPC.
func _build_fallbacks() -> void:
	_fallback_building = true
	var vp: CharacterViewport = _char_viewport
	if vp == null:
		_fallback_building = false
		return
	if _sprite != null:
		_sprite.visible = false
	await vp.pre_render_fallbacks()
	_fallback_building = false
	if not is_inside_tree():
		return
	if _sprite != null:
		_sprite.visible = true
	if _char_viewport != vp:
		return
	for state: String in ["idle", "walk", "run"]:
		var per_dir: Dictionary = {}
		var count: int = vp.get_fallback_frame_count(state)
		for dir: int in range(8):
			var frames: Array[Texture2D] = []
			for frame_i: int in range(count):
				var tex: Texture2D = vp.get_fallback_sprite(state, dir, frame_i)
				if tex != null:
					frames.append(tex)
			if not frames.is_empty():
				per_dir[dir] = frames
		if not per_dir.is_empty():
			_fallback_textures[state] = per_dir
			_fallback_frame_durations[state] = vp.get_fallback_frame_duration(state)
	_fallback_ready = not _fallback_textures.is_empty()
	vp.clear_fallback_sprites()


func _switch_to_fallback() -> void:
	if not _fallback_ready:
		return
	_using_fallback = true
	_fallback_anim_time = 0.0
	if _viewport_pool != null:
		if _char_viewport != null:
			_viewport_pool.call("release", get_instance_id())
		_char_viewport = null
	elif _char_viewport != null:
		# Sin pool: basta con dejar de renderizar el viewport local.
		_char_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _switch_to_live() -> void:
	_using_fallback = false
	if _char_viewport == null:
		_char_viewport = _acquire_viewport()
		if _char_viewport == null:
			return
		_apply_appearance(_char_viewport)
	_char_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_char_viewport.set_direction(_last_dir)
	_char_viewport.set_animation_state("walk" if velocity.length() > 5.0 else "idle")
	_sprite.texture = _char_viewport.get_texture()


func _fallback_texture(moving: bool) -> Texture2D:
	var state: String = "walk" if moving else "idle"
	var per_dir: Dictionary = _fallback_textures.get(state, {})
	if per_dir.is_empty():
		state = "idle"
		per_dir = _fallback_textures.get("idle", {})
	var frames: Array = per_dir.get(_last_dir, [])
	if frames.is_empty():
		frames = per_dir.get(2, [])
	if frames.is_empty():
		return null
	if not moving or frames.size() <= 1:
		return frames[0]
	# Ciclo de zancada a la misma velocidad que la animación 3D original.
	_fallback_anim_time += get_physics_process_delta_time()
	var duration: float = maxf(float(_fallback_frame_durations.get(state, 0.16)), 0.02)
	var idx: int = int(_fallback_anim_time / duration) % frames.size()
	return frames[idx]


func _player_distance() -> float:
	if _player_node == null or not is_instance_valid(_player_node):
		var players: Array = get_tree().get_nodes_in_group(&"player")
		_player_node = players[0] as Node2D if not players.is_empty() else null
	if _player_node == null:
		return INF
	return global_position.distance_to(_player_node.global_position)


## Estado de LOD expuesto para sondas y tests.
func is_using_fallback() -> bool:
	return _using_fallback


func is_fallback_ready() -> bool:
	return _fallback_ready


func has_live_viewport() -> bool:
	return _char_viewport != null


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
