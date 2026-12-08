extends Node2D
## Sonda del tránsito de escalera con entrada real. Imprime planta, posición,
## velocidad, bloqueo de movimiento y animación para localizar atascos.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")


func _ready() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child(main)
	var world: Node = main.get_node_or_null("TestWorld")
	if world == null:
		push_error("[StairsProbe] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(900):
		if world.has_method("get_player") and world.get_player() != null:
			break
		await get_tree().process_frame
	var player: PlayerController = world.get_player() as PlayerController
	var floor_zero: FloorLevel = world.get("_floor_0") as FloorLevel
	var base: Vector2 = floor_zero.ground_layer.to_global(
		floor_zero.ground_layer.map_to_local(Vector2i(2, -2))
	)
	player.global_position = base
	player.velocity = Vector2.ZERO
	for _i in range(4):
		await get_tree().physics_frame
	_print_state(player, "inicio")

	Input.action_press(&"move_up")
	Input.action_press(&"move_right")
	for frame: int in range(180):
		await get_tree().physics_frame
		if frame % 15 == 0:
			_print_state(player, "subiendo f=%d" % frame)
	Input.action_release(&"move_up")
	Input.action_release(&"move_right")
	for _i in range(6):
		await get_tree().physics_frame
	_print_state(player, "tras soltar")

	# Intentar salir caminando en otra dirección: si sigue bloqueado, no se mueve.
	var before: Vector2 = player.global_position
	Input.action_press(&"move_right")
	for _i in range(60):
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	_print_state(player, "tras mover derecha")
	print("[StairsProbe] desplazamiento tras soltar=%.1f px" % before.distance_to(player.global_position))
	get_tree().quit()


func _print_state(player: PlayerController, tag: String) -> void:
	var anim: String = "<sin viewport>"
	var vp: CharacterViewport = player.get("_char_viewport") as CharacterViewport
	if vp != null:
		var ap: Node = vp.get_node_or_null("CharacterRoot/AnimationPlayer")
		if ap != null:
			anim = (ap as AnimationPlayer).current_animation
	print("[StairsProbe] %s floor=%d pos=%s vel=%.1f locked=%s h=%.1f anim=%s state=%s" % [
		tag, player.current_floor, str(player.global_position), player.velocity.length(),
		str(player.is_movement_locked()), player.get_visual_height_offset(), anim,
		player.get_move_state_name()
	])
