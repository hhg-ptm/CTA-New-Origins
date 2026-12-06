class_name CharacterViewport
extends SubViewport
## Renders a 3D character into a 2D Sprite2D via ViewportTexture.
## transparent_bg + own_world_3d for isolation. Supports 8-directional
## animated characters (idle/walk/run) with pre-rendered fallback for LOD.

@export var camera_elevation_deg: float = 30.0
@export var camera_azimuth_deg: float = 45.0
@export var ortho_size: float = 2.0
@export var render_size: Vector2i = Vector2i(128, 256)
## Si true, usa el modelo 3D animado; si false, usa sprites pre-renderizados 8-dir.
@export var use_3d_model: bool = true

var _camera: Camera3D
var _character_root: Node3D
var _animation_player: AnimationPlayer
var _current_state: String = "idle"
var _current_direction: int = 2  # 0=N, 1=NE, 2=E, 3=SE, 4=S, 5=SW, 6=W, 7=NW
var _mesh_instance: MeshInstance3D
var _fallback_sprites: Dictionary = {}  # state -> direction -> Texture2D


func _ready() -> void:
	# En modo headless (tests), no crear la escena 3D para evitar timeouts.
	if OS.has_feature("headless"):
		transparent_bg = true
		size = render_size
		render_target_update_mode = SubViewport.UPDATE_ALWAYS
		# Crear textura vacía para que el sprite no falle.
		var img: Image = Image.create(render_size.x, render_size.y, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		self.texture.update(img)
		return

	transparent_bg = true
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	size = render_size

	# Configurar escena 3D.
	_setup_3d_scene()

	# Ensure cleanup on exit.
	call_deferred("_ensure_cleanup")


func _ensure_cleanup() -> void:
	# Register for cleanup on tree exit.
	if not tree_exiting.is_connected(_on_tree_exiting):
		tree_exiting.connect(_on_tree_exiting)


func _setup_3d_scene() -> void:
	# Camera 3D ortográfica para isométrico 2:1.
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = ortho_size
	add_child(_camera)

	# Position camera for 2:1 isometric (30° elev, 45° azim).
	var elev: float = deg_to_rad(camera_elevation_deg)
	var azim: float = deg_to_rad(camera_azimuth_deg)
	var dist: float = 5.0
	var x: float = dist * cos(elev) * cos(azim)
	var y: float = dist * cos(elev) * sin(azim)
	var z: float = dist * sin(elev)
	_camera.position = Vector3(x, y, z)
	_camera.look_at(Vector3.ZERO, Vector3.UP)

	# Character root (for rotation).
	_character_root = Node3D.new()
	_character_root.name = "CharacterRoot"
	add_child(_character_root)

	# Placeholder character: a capsule (1.75m tall).
	_mesh_instance = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	_mesh_instance.mesh = capsule
	_mesh_instance.position = Vector3(0, 0.875, 0)
	_character_root.add_child(_mesh_instance)

	# AnimationPlayer for 3D model animations.
	_animation_player = AnimationPlayer.new()
	_animation_player.name = "AnimationPlayer"
	_character_root.add_child(_animation_player)
	_setup_placeholder_animations()

	# Luz simple para el personaje en el viewport.
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.light_color = Color(1.0, 0.95, 0.9)
	light.light_energy = 1.5
	light.rotation = Vector3(deg_to_rad(-45), deg_to_rad(45), 0)
	add_child(light)

	# Suelo invisible para sombras (opcional).
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(10, 10)
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(0, -0.01, 0)
	floor_mesh.material_override = StandardMaterial3D.new()
	floor_mesh.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	floor_mesh.material_override.albedo_color = Color(0, 0, 0, 0)
	add_child(floor_mesh)


func _on_tree_exiting() -> void:
	# Cleanup 3D resources.
	if _character_root != null and _character_root.is_inside_tree():
		_character_root.queue_free()
	if _camera != null and _camera.is_inside_tree():
		_camera.queue_free()
	if _animation_player != null and _animation_player.is_inside_tree():
		_animation_player.queue_free()


func _setup_placeholder_animations() -> void:
	# Animaciones placeholder usando interpolación de propiedades.
	# En modelo real serían Animation3D importados.
	var lib: AnimationLibrary = AnimationLibrary.new()
	# Biblioteca por defecto (""), para que play("idle"/"walk") resuelva el
	# nombre sin prefijo. Con "default" fallaba con "Animation not found".
	_animation_player.add_animation_library("", lib)

	# Idle: respiración sutil (scale Y).
	var idle_anim: Animation = Animation.new()
	idle_anim.length = 2.0
	idle_anim.loop_mode = Animation.LOOP_PINGPONG
	var track_idx: int = idle_anim.add_track(Animation.TYPE_VALUE)
	idle_anim.track_set_path(track_idx, "MeshInstance3D:scale:y")
	idle_anim.track_insert_key(track_idx, 0.0, 1.0)
	idle_anim.track_insert_key(track_idx, 1.0, 1.02)
	idle_anim.track_insert_key(track_idx, 2.0, 1.0)
	lib.add_animation("idle", idle_anim)

	# Walk: balanceo lateral + paso.
	var walk_anim: Animation = Animation.new()
	walk_anim.length = 0.6
	walk_anim.loop_mode = Animation.LOOP_LINEAR
	track_idx = walk_anim.add_track(Animation.TYPE_VALUE)
	walk_anim.track_set_path(track_idx, "rotation:y")
	walk_anim.track_insert_key(track_idx, 0.0, 0.0)
	walk_anim.track_insert_key(track_idx, 0.15, 0.15)
	walk_anim.track_insert_key(track_idx, 0.3, 0.0)
	walk_anim.track_insert_key(track_idx, 0.45, -0.15)
	walk_anim.track_insert_key(track_idx, 0.6, 0.0)
	track_idx = walk_anim.add_track(Animation.TYPE_VALUE)
	walk_anim.track_set_path(track_idx, "MeshInstance3D:position:y")
	walk_anim.track_insert_key(track_idx, 0.0, 0.875)
	walk_anim.track_insert_key(track_idx, 0.15, 0.9)
	walk_anim.track_insert_key(track_idx, 0.3, 0.875)
	walk_anim.track_insert_key(track_idx, 0.45, 0.9)
	walk_anim.track_insert_key(track_idx, 0.6, 0.875)
	lib.add_animation("walk", walk_anim)

	# Run: más rápido, más inclinación.
	var run_anim: Animation = Animation.new()
	run_anim.length = 0.35
	run_anim.loop_mode = Animation.LOOP_LINEAR
	track_idx = run_anim.add_track(Animation.TYPE_VALUE)
	run_anim.track_set_path(track_idx, "rotation:y")
	run_anim.track_insert_key(track_idx, 0.0, 0.0)
	run_anim.track_insert_key(track_idx, 0.0875, 0.25)
	run_anim.track_insert_key(track_idx, 0.175, 0.0)
	run_anim.track_insert_key(track_idx, 0.2625, -0.25)
	run_anim.track_insert_key(track_idx, 0.35, 0.0)
	track_idx = run_anim.add_track(Animation.TYPE_VALUE)
	run_anim.track_set_path(track_idx, "MeshInstance3D:position:y")
	run_anim.track_insert_key(track_idx, 0.0, 0.875)
	run_anim.track_insert_key(track_idx, 0.0875, 0.92)
	run_anim.track_insert_key(track_idx, 0.175, 0.875)
	run_anim.track_insert_key(track_idx, 0.2625, 0.92)
	run_anim.track_insert_key(track_idx, 0.35, 0.875)
	lib.add_animation("run", run_anim)

	# play() en el siguiente frame para que el AnimationPlayer procese la librería.
	if _animation_player != null and not OS.has_feature("headless"):
		call_deferred("_play_idle_deferred")


func _play_idle_deferred() -> void:
	if _animation_player != null and _animation_player.has_animation("idle"):
		_animation_player.play("idle")


## Cambia estado de animación: "idle", "walk", "run".
func set_animation_state(state: String) -> void:
	if state not in ["idle", "walk", "run"]:
		return
	if _current_state == state:
		return
	_current_state = state
	if use_3d_model and _animation_player != null:
		_animation_player.play(state)


## Cambia dirección (0-7, sentido horario desde Norte).
func set_direction(dir: int) -> void:
	dir = wrapi(dir, 0, 8)
	if _current_direction == dir:
		return
	_current_direction = dir
	if use_3d_model and _character_root != null:
		# Rotar el personaje en el plano XZ para que mire a la dirección.
		# 0=N (+Z), 2=E (+X), 4=S (-Z), 6=W (-X)
		var angle: float = deg_to_rad(-dir * 45.0)
		_character_root.rotation.y = angle


## Pre-renderiza las 8 direcciones x 3 estados a Textures para LOD/fallback.
## Llama desde el hilo principal (puede tardar ~200ms).
func pre_render_fallbacks() -> void:
	if not use_3d_model or OS.has_feature("headless"):
		return
	var states: Array[String] = ["idle", "walk", "run"]
	_fallback_sprites.clear()
	for state: String in states:
		_fallback_sprites[state] = {}
		_animation_player.play(state)
		for dir: int in range(8):
			set_direction(dir)
			# Forzar render del viewport.
			render_target_update_mode = SubViewport.UPDATE_ALWAYS
			await get_tree().process_frame
			# Capturar la textura.
			var img: Image = get_texture().get_image()
			if img != null:
				var tex: ImageTexture = ImageTexture.create_from_image(img)
				_fallback_sprites[state][dir] = tex
	_animation_player.play("idle")
	set_direction(2)


## Obtiene sprite pre-renderizado para LOD (devuelve null si no existe).
func get_fallback_sprite(state: String, dir: int) -> Texture2D:
	if not _fallback_sprites.has(state):
		return null
	dir = wrapi(dir, 0, 8)
	return _fallback_sprites[state].get(dir, null)