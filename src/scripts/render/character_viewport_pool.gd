class_name CharacterViewportPool
extends Node
## Pool de CharacterViewport para jugador y NPCs.
## Reutiliza viewports para no crear/destruir cada frame (caro).
## NPCs lejanos usan sprites pre-renderizados (fallback 8-dir).

const VIEWPORT_SCRIPT: Script = preload("res://scripts/render/character_viewport.gd")

var _available: Array[CharacterViewport] = []
var _in_use: Dictionary = {}  # instance_id -> CharacterViewport
var _max_pool_size: int = 16
var _fallback_ready: bool = false


func _init(max_size: int = 16) -> void:
	_max_pool_size = max_size


func _ready() -> void:
	add_to_group(&"viewport_pool")


func acquire(user_id: int, use_3d: bool = true) -> CharacterViewport:
	var existing: CharacterViewport = _in_use.get(user_id, null)
	if existing != null:
		return existing
	var vp: CharacterViewport
	if _available.size() > 0:
		vp = _available.pop_back()
	else:
		vp = VIEWPORT_SCRIPT.new() as CharacterViewport
	# El SubViewport debe estar en el árbol para que su _ready cree la escena
	# 3D y la cámara; si no, la textura sale vacía.
	if not vp.is_inside_tree():
		add_child(vp)
	vp.use_3d_model = use_3d
	vp.size = Vector2i(128, 256)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_in_use[user_id] = vp
	return vp


func release(user_id: int) -> void:
	if _in_use.has(user_id):
		var vp: CharacterViewport = _in_use[user_id]
		_in_use.erase(user_id)
		# Dejar de renderizar mientras está libre (ahorra GPU).
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _available.size() < _max_pool_size:
			# Resetear estado.
			vp.set_animation_state("idle")
			vp.set_direction(2)
			_available.append(vp)
		else:
			vp.queue_free()


func get_pooled_viewport(user_id: int) -> CharacterViewport:
	return _in_use.get(user_id, null)


## Pre-renderiza fallbacks para todos los viewports del pool.
## Debe llamarse UNA vez al inicio (p.ej. en _ready de TestWorld).
func pre_render_all_fallbacks() -> void:
	if _fallback_ready:
		return
	for vp: CharacterViewport in _available:
		vp.pre_render_fallbacks()
	for vp: CharacterViewport in _in_use.values():
		vp.pre_render_fallbacks()
	_fallback_ready = true


func get_fallback_sprite(user_id: int, state: String, dir: int) -> Texture2D:
	var vp: CharacterViewport = _in_use.get(user_id, null)
	if vp == null:
		return null
	return vp.get_fallback_sprite(state, dir)


func get_pool_stats() -> Dictionary:
	return {
		"available": _available.size(),
		"in_use": _in_use.size(),
		"max": _max_pool_size,
		"fallback_ready": _fallback_ready
	}


func _finalize() -> void:
	# Limpiar todos los viewports al destruirse el pool.
	for vp: CharacterViewport in _available:
		if vp != null and vp.is_inside_tree():
			vp.queue_free()
	for vp: CharacterViewport in _in_use.values():
		if vp != null and vp.is_inside_tree():
			vp.queue_free()
	_available.clear()
	_in_use.clear()