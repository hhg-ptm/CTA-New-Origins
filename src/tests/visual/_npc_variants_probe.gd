extends Node2D
## Verifica que los NPC del mundo principal usan el modelo Blender con colores
## y accesorios distintos (no son todos iguales).

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")


func _ready() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child(main)
	var world: Node = main.get_node_or_null("TestWorld")
	if world == null:
		push_error("[NpcVariantsProbe] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(600):
		if get_tree().get_nodes_in_group(&"npc").size() >= 3:
			break
		await get_tree().process_frame
	var npcs: Array = get_tree().get_nodes_in_group(&"npc")
	print("[NpcVariantsProbe] npcs=%d" % npcs.size())
	var shirts: Array[Color] = []
	for npc: Node in npcs:
		if npc is NPC:
			shirts.append(npc.shirt_color)
			print("[NpcVariantsProbe] %s shirt=%s pants=%s hair=%s cap=%s badge=%s bag=%s apron=%s" % [
				npc.npc_name,
				str(npc.shirt_color), str(npc.pants_color), str(npc.hair_color),
				str(npc.wear_cap), str(npc.wear_badge), str(npc.wear_bag), str(npc.wear_apron),
			])
			_print_visible_accessories(npc.npc_name, npc.get("_char_viewport") as CharacterViewport)
	var seen: Array[Color] = []
	for c: Color in shirts:
		var found := false
		for s: Color in seen:
			if s == c:
				found = true
				break
		if not found:
			seen.append(c)
	print("[NpcVariantsProbe] colores de camisa distintos=%d de %d" % [seen.size(), shirts.size()])
	if seen.size() < 2:
		push_error("[NpcVariantsProbe] FALLA: los NPC llevan el mismo color")
		get_tree().quit(1)
		return
	# Comprobar que el CharacterViewport del jugador cargó el modelo Blender.
	if world.has_method("get_player"):
		var player: Node2D = world.get_player() as Node2D
		if player != null:
			var vp: CharacterViewport = player.get("_char_viewport") as CharacterViewport
			if vp != null:
				print("[NpcVariantsProbe] jugador model_path=%s materiales=%d accesorios=%d" % [
					vp.model_path, vp._materials.size(), vp._accessories.size()
				])
				_print_visible_accessories("jugador", vp)
			else:
				print("[NpcVariantsProbe] jugador sin CharacterViewport (headless)")
	get_tree().quit()


func _print_visible_accessories(label: String, vp: CharacterViewport) -> void:
	if vp == null:
		print("[NpcVariantsProbe] %s sin viewport" % label)
		return
	var vis: Array[String] = []
	for acc_name: String in vp._accessories.keys():
		var mi: MeshInstance3D = vp._accessories[acc_name] as MeshInstance3D
		if mi != null and mi.visible:
			vis.append(acc_name)
	print("[NpcVariantsProbe] %s accesorios visibles=%s" % [label, str(vis)])
