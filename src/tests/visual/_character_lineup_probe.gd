extends Node2D
## Primer plano reproducible de los cuatro personajes (jugador, María, Carlos y
## policía) para revisar proporciones y accesorios tras cambios de arte.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")


func _ready() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child(main)
	var world: Node = main.get_node_or_null("TestWorld")
	if world == null:
		push_error("[LineupProbe] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(900):
		if world.has_method("get_player") and world.get_player() != null:
			break
		await get_tree().process_frame
	var player: PlayerController = world.get_player() as PlayerController
	var floor_zero: FloorLevel = world.get("_floor_0") as FloorLevel
	var base: Vector2 = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(-3, 2)))
	player.global_position = base
	player.velocity = Vector2.ZERO
	var npcs: Array = get_tree().get_nodes_in_group(&"npc")
	var offsets: Array[Vector2] = [Vector2(-120.0, -45.0), Vector2(120.0, -45.0), Vector2(0.0, 75.0)]
	for i: int in range(npcs.size()):
		var npc: Node2D = npcs[i] as Node2D
		if npc == null:
			continue
		npc.set_physics_process(false)
		npc.global_position = base + offsets[i % offsets.size()]
		npc.velocity = Vector2.ZERO
	# Los NPC tardan un frame en actualizar la textura de su viewport.
	for _i in range(8):
		await get_tree().process_frame
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera != null:
		camera.position_smoothing_enabled = false
		camera.set("look_ahead_strength", 0.0)
		camera.offset = Vector2.ZERO
		camera.set("_target_zoom", 1.7)
		camera.zoom = Vector2(1.7, 1.7)
	for _i in range(20):
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = "user://character_lineup.png"
	print("[LineupProbe] save=", path, " err=", img.save_png(path))
	for npc: Node in npcs:
		if npc is NPC:
			print("[LineupProbe] %s pos=%s" % [npc.npc_name, str(npc.global_position)])
	get_tree().quit()
