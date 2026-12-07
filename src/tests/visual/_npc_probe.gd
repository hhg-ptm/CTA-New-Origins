extends Node2D
## Sonda de movimiento y escala de NPC en la escena real. No forma parte del
## juego: imprime posiciones con tiempos, escala del sprite y animación activa
## para demostrar que los vecinos se desplazan y que el humanoide se ve.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")
const SAMPLE_FRAMES: int = 180  # 3 s a 60 Hz
const SAMPLES: int = 3


func _ready() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child(main)
	var world: Node = main.get_node_or_null("TestWorld")
	if world == null:
		push_error("[NPCProbe] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(900):
		if world.has_method("get_player") and world.get_player() != null:
			break
		await get_tree().process_frame

	var player: PlayerController = world.get_player() as PlayerController
	var player_sprite: Sprite2D = player.get_node("CharacterSprite") as Sprite2D
	print("[NPCProbe] player scale=%.2f offset=%s tex=%s" % [
		player_sprite.scale.x, str(player_sprite.offset),
		str(player_sprite.texture.get_size() if player_sprite.texture != null else Vector2.ZERO)
	])

	var npcs: Array = get_tree().get_nodes_in_group(&"npc")
	var start: Dictionary = {}
	print("[NPCProbe] t=0.00s npcs=%d" % npcs.size())
	for n: Node in npcs:
		var npc: NPC = n as NPC
		start[npc.get_instance_id()] = npc.global_position
		var sprite: Sprite2D = npc.get_node("CharacterSprite") as Sprite2D
		print("[NPCProbe] %s start=%s waypoints=%d scale=%.2f" % [
			npc.npc_name, str(npc.global_position), npc.waypoints.size(), sprite.scale.x
		])

	for sample: int in range(1, SAMPLES + 1):
		for _step in range(SAMPLE_FRAMES):
			await get_tree().physics_frame
		print("[NPCProbe] t=%.2fs" % (sample * 3.0))
		for n: Node in npcs:
			var npc: NPC = n as NPC
			var moved: float = npc.global_position.distance_to(start[npc.get_instance_id()])
			var vp: CharacterViewport = npc.get("_char_viewport") as CharacterViewport
			var anim: String = "<sin viewport>"
			var leg_x: float = 0.0
			if vp != null:
				var player_node: Node = vp.get_node_or_null("CharacterRoot/AnimationPlayer")
				if player_node != null:
					anim = (player_node as AnimationPlayer).current_animation
				var leg: Node3D = vp.get_node_or_null("CharacterRoot/LeftLegPivot") as Node3D
				if leg != null:
					leg_x = leg.rotation.x
			print("[NPCProbe] %s pos=%s moved=%.1f px wp=%d anim=%s leg_x=%.3f" % [
				npc.npc_name, str(npc.global_position), moved,
				int(npc.get("_waypoint_index")), anim, leg_x
			])

	var used_player: Rect2i = _alpha_rect(player_sprite.texture)
	print("[NPCProbe] player body=%s -> %.1f px tall" % [
		str(used_player.size), used_player.size.y * player_sprite.scale.y
	])
	if not npcs.is_empty():
		var first_sprite: Sprite2D = (npcs[0] as NPC).get_node("CharacterSprite") as Sprite2D
		var used_npc: Rect2i = _alpha_rect(first_sprite.texture)
		print("[NPCProbe] npc body=%s -> %.1f px tall" % [
			str(used_npc.size), used_npc.size.y * first_sprite.scale.y
		])
	get_tree().quit()


func _alpha_rect(tex: Texture2D) -> Rect2i:
	if tex == null:
		return Rect2i()
	var img: Image = tex.get_image()
	if img == null:
		return Rect2i()
	return img.get_used_rect()
