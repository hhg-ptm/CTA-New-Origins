extends Node2D
## Sonda de LOD de NPC: aleja al jugador para que los viandantes cambien a los
## sprites 8-dir pre-renderizados y devuelvan su viewport al pool; después se
## acerca para comprobar que recuperan el viewport 3D en vivo.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")


func _ready() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child(main)
	var world: Node = main.get_node_or_null("TestWorld")
	if world == null:
		push_error("[NpcLodProbe] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(900):
		if world.has_method("get_player") and world.get_player() != null:
			break
		await get_tree().process_frame
	var player: PlayerController = world.get_player() as PlayerController
	var pool: Node = world.get("_viewport_pool")
	if player == null or pool == null:
		push_error("[NpcLodProbe] jugador o pool no disponible")
		get_tree().quit(1)
		return

	var npcs: Array = get_tree().get_nodes_in_group(&"npc")
	print("[NpcLodProbe] npcs=%d pool=%s" % [npcs.size(), str(pool.call("get_pool_stats"))])

	# Aleja al jugador de todos los NPC y espera la pre-renderización.
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	player.global_position = Vector2(6000.0, 6000.0)
	var waited: int = 0
	var all_ready: bool = false
	while waited < 900:
		await get_tree().process_frame
		waited += 1
		all_ready = true
		for node: Node in npcs:
			if node is NPC and not (node as NPC).is_fallback_ready():
				all_ready = false
				break
		if all_ready:
			break
	for _i in range(30):
		await get_tree().process_frame

	var far_ok: int = 0
	for node: Node in npcs:
		if node is NPC:
			var npc: NPC = node as NPC
			var sprite: Sprite2D = npc.get("_sprite") as Sprite2D
			var tex: Texture2D = sprite.texture if sprite != null else null
			if npc.is_using_fallback() and not npc.has_live_viewport():
				far_ok += 1
			print("[NpcLodProbe] LEJOS %s ready=%s fallback=%s live=%s tex=%s dist=%.0f" % [
				npc.npc_name, str(npc.is_fallback_ready()), str(npc.is_using_fallback()),
				str(npc.has_live_viewport()), tex.get_class() if tex != null else "<null>",
				npc.global_position.distance_to(player.global_position),
			])
	print("[NpcLodProbe] lejos_ok=%d/%d ready=%s frames=%d pool=%s" % [
		far_ok, npcs.size(), str(all_ready), waited, str(pool.call("get_pool_stats")),
	])

	# Comprueba que el fallback de caminar tiene varios fotogramas y que la
	# textura cambia mientras los NPC se desplazan (no es una pose fija).
	var walk_frames: int = -1
	var seen_by_npc: Dictionary = {}
	var speed_start: Dictionary = {}
	if not npcs.is_empty():
		var first: NPC = npcs[0] as NPC
		var textures: Dictionary = first.get("_fallback_textures")
		var walk_dirs: Dictionary = textures.get("walk", {})
		var frames_dir0: Array = walk_dirs.get(0, [])
		walk_frames = frames_dir0.size()
		for node: Node in npcs:
			seen_by_npc[node.get_instance_id()] = {}
			speed_start[node.get_instance_id()] = (node as Node2D).global_position
		for _i in range(120):
			await get_tree().physics_frame
			for node: Node in npcs:
				if node is NPC:
					var sprite: Sprite2D = (node as NPC).get("_sprite") as Sprite2D
					if sprite != null and sprite.texture != null:
						seen_by_npc[node.get_instance_id()][sprite.texture.get_instance_id()] = true
	var animated: int = 0
	for key: int in seen_by_npc.keys():
		if seen_by_npc[key].size() > 1:
			animated += 1
	var speeds: Array[String] = []
	var best_speed: float = 0.0
	for node: Node in npcs:
		if node is NPC:
			var moved: float = (node as Node2D).global_position.distance_to(speed_start.get(node.get_instance_id(), Vector2.ZERO))
			var speed: float = moved / 2.0
			best_speed = maxf(best_speed, speed)
			speeds.append("%s=%.0f" % [(node as NPC).npc_name, speed])
	print("[NpcLodProbe] walk_frames=%d npcs_animados=%d/%d texturas=%s" % [
		walk_frames, animated, npcs.size(), str(seen_by_npc.values().map(func(d: Dictionary) -> int: return d.size())),
	])
	print("[NpcLodProbe] velocidad_far_px_s=%s max=%.0f (walk_speed=90)" % [str(speeds), best_speed])

	# Acerca al jugador a un NPC: debe recuperar el viewport 3D.
	if not npcs.is_empty():
		var npc: NPC = npcs[0] as NPC
		player.global_position = npc.global_position + Vector2(0.0, 90.0)
		for _i in range(12):
			await get_tree().process_frame
		var sprite: Sprite2D = npc.get("_sprite") as Sprite2D
		var tex: Texture2D = sprite.texture if sprite != null else null
		print("[NpcLodProbe] CERCA %s fallback=%s live=%s tex=%s dist=%.0f pool=%s" % [
			npc.npc_name, str(npc.is_using_fallback()), str(npc.has_live_viewport()),
			tex.get_class() if tex != null else "<null>",
			npc.global_position.distance_to(player.global_position),
			str(pool.call("get_pool_stats")),
		])
		var img: Image = get_viewport().get_texture().get_image()
		print("[NpcLodProbe] save=", img.save_png("user://npc_lod_probe.png"))
	get_tree().quit()
