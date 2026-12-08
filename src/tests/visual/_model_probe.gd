extends Node
## Inspecciona el GLB del personaje: jerarquía, materiales y caja envolvente.

const MODEL_PATH := "res://assets/characters/char_base.glb"


func _ready() -> void:
	var packed: PackedScene = load(MODEL_PATH) as PackedScene
	if packed == null:
		print("[ModelProbe] no se pudo cargar %s" % MODEL_PATH)
		get_tree().quit(1)
		return
	var inst: Node = packed.instantiate()
	add_child(inst)
	print("[ModelProbe] raíz=%s clase=%s" % [inst.name, inst.get_class()])
	_dump(inst, 1)
	_report_bounds(inst)
	get_tree().quit()


func _dump(node: Node, depth: int) -> void:
	var extra := ""
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			extra = " mesh=%s surf=%d" % [mi.mesh.get_class(), mi.mesh.get_surface_count()]
			for s: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.mesh.surface_get_material(s)
				if mat != null:
					extra += " mat=%s" % mat.resource_name
	print("[ModelProbe] %s%s (%s)%s" % ["  ".repeat(depth), node.name, node.get_class(), extra])
	for child: Node in node.get_children():
		_dump(child, depth + 1)


func _report_bounds(root: Node) -> void:
	var aabb := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh != null:
				var box: AABB = mi.global_transform * mi.mesh.get_aabb()
				aabb = box if first else aabb.merge(box)
				first = false
		for child: Node in node.get_children():
			stack.append(child)
	print("[ModelProbe] aabb pos=%s size=%s" % [str(aabb.position), str(aabb.size)])
