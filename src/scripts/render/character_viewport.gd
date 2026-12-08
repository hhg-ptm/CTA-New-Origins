class_name CharacterViewport
extends SubViewport
## Renders an articulated 3D humanoid into a 2D Sprite2D via ViewportTexture.
## Usa el modelo Blender original `char_base.glb` (cabeza, torso, brazos y piernas
## separados, pies en el suelo) con respaldo procedural si falta el archivo.
## transparent_bg + own_world_3d for isolation. Supports 8-directional
## animated characters (idle/walk/run) with pre-rendered fallback for LOD.

@export var camera_elevation_deg: float = 30.0
@export var camera_azimuth_deg: float = 45.0
@export var ortho_size: float = 3.3
@export var render_size: Vector2i = Vector2i(128, 256)
## Si true, usa el modelo 3D animado; si false, usa sprites pre-renderizados 8-dir.
@export var use_3d_model: bool = true

@export var model_path: String = "res://assets/characters/char_base.glb"
## Si la carga del GLB falla, se genera un modelo procedural de respaldo para
## que el juego no se quede sin personajes.
@export var use_procedural_fallback: bool = true

const TARGET_HEIGHT_M: float = 0.88
const FEET_SPRITE_OFFSET: Vector2 = Vector2(0.0, -59.0)
## El cuerpo se renderiza a ~120 px de alto dentro de la textura; este factor
## lo deja en ~102 px de mundo (1,5 baldosas), coherente con puertas y props.
const SPRITE_SCALE: float = 0.85
## Fotogramas por estado en el fallback 8-dir. `walk` necesita bastantes para
## que la zancada se vea fluida y no como una pose fija o a cámara lenta.
## `run` no lo usan los NPC actuales, así que no se pre-renderiza.
const FALLBACK_FRAME_COUNTS: Dictionary = {"idle": 1, "walk": 8, "run": 4}
const FALLBACK_STATES: Array[String] = ["idle", "walk"]

## Nodos del modelo Blender (char_base.glb) que se animan o se muestran/ocultan.
var _camera: Camera3D
var _character_root: Node3D # raíz instanciada del GLB (o modelo procedural de respaldo)
var _animation_player: AnimationPlayer
var _current_state: String = "idle"
var _current_direction: int = 2 # IsoMath index: 0=E, 1=SE, 2=S, 3=SW, 4=W, 5=NW, 6=N, 7=NE
var _fallback_sprites: Dictionary = {} # state -> direction -> Texture2D

## Materiales del modelo indexados por nombre de recurso ("Shirt", "Pants", ...).
var _materials: Dictionary = {}
## Nodos accesorio indexados por nombre ("Cap", "Badge", "Bag", "Apron", ...).
var _accessories: Dictionary = {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		transparent_bg = true
		size = render_size
		render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var img: Image = Image.create(render_size.x, render_size.y, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		self.texture.update(img)
		return

	transparent_bg = true
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	size = render_size

	_setup_3d_scene()
	call_deferred("_ensure_cleanup")


func _ensure_cleanup() -> void:
	if not tree_exiting.is_connected(_on_tree_exiting):
		tree_exiting.connect(_on_tree_exiting)


func _setup_3d_scene() -> void:
	# Isometric 2:1 orthographic camera (Y is UP in Godot 3D, X/Z is ground plane).
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = ortho_size
	add_child(_camera)

	var elev: float = deg_to_rad(camera_elevation_deg)
	var azim: float = deg_to_rad(camera_azimuth_deg)
	var dist: float = 6.0
	var target: Vector3 = Vector3(0.0, TARGET_HEIGHT_M, 0.0)
	_camera.position = target + Vector3(
		dist * cos(elev) * cos(azim),
		dist * sin(elev),
		dist * cos(elev) * sin(azim)
	)
	_camera.look_at(target, Vector3.UP)

	# World lighting inside isolated SubViewport.
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.light_color = Color(1.0, 0.96, 0.90)
	light.light_energy = 1.45
	light.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(32.0), 0.0)
	add_child(light)

	var fill_light: DirectionalLight3D = DirectionalLight3D.new()
	fill_light.light_color = Color(0.75, 0.82, 0.95)
	fill_light.light_energy = 0.55
	fill_light.rotation = Vector3(deg_to_rad(-30.0), deg_to_rad(-135.0), 0.0)
	add_child(fill_light)

	# Articulated humanoid: modelo Blender original (char_base.glb) con pies en
	# el suelo y ~1.73 m de alto; respaldo procedural si falta el archivo.
	var glb: PackedScene = load(model_path) as PackedScene
	if glb != null:
		_character_root = glb.instantiate() as Node3D
		_character_root.name = "CharacterRoot"
		add_child(_character_root)
		_capture_materials_and_accessories(_character_root)
	else:
		push_warning("CharacterViewport: no se pudo cargar %s; usando modelo procedural de respaldo." % model_path)
		if use_procedural_fallback:
			_build_procedural_model()
		else:
			push_error("CharacterViewport: no hay modelo 3D disponible para renderizar.")

	# AnimationPlayer con pistas relativas al nodo raíz (biblioteca "").
	_animation_player = AnimationPlayer.new()
	_animation_player.name = "AnimationPlayer"
	_character_root.add_child(_animation_player)
	_setup_placeholder_animations()
	_apply_direction_rotation(_current_direction)


## Captura materiales y nodos accesorio del GLB. Cada mesh obtiene su propia
## copia de material (duplicada) para que teñir un personaje no afecte a los
## demás; se agrupan por intención ("Shirt", "Pants", ...) para teñir conjunto.
func _capture_materials_and_accessories(root: Node3D) -> void:
	_materials = {}
	_accessories = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node as MeshInstance3D
			var base_mat: Material = null
			if mi.material_override != null:
				base_mat = mi.material_override
			elif mi.mesh != null and mi.mesh.get_surface_count() > 0:
				base_mat = mi.mesh.surface_get_material(0)
			if base_mat != null and base_mat is StandardMaterial3D:
				var key: String = base_mat.resource_name
				if key == "":
					key = node.name
				var copy: StandardMaterial3D = base_mat.duplicate()
				mi.material_override = copy
				if not _materials.has(key):
					_materials[key] = []
				_materials[key].append(copy)
			for accessory_name: String in ["Cap", "CapBrim", "Bag", "BagStrap", "Badge", "Apron"]:
				if node.name == accessory_name:
					# Los accesorios nacen ocultos: solo se muestran si la variante
					# del personaje lo pide. Si no, parecían cajas pegadas al cuerpo.
					mi.visible = false
					_accessories[accessory_name] = mi
		for child: Node in node.get_children():
			stack.append(child)


## Construye el modelo procedural de respaldo (cápsulas simples) si falta el GLB.
func _build_procedural_model() -> void:
	_character_root = Node3D.new()
	_character_root.name = "CharacterRoot"
	add_child(_character_root)

	var torso_mat = _make_mat(Color(0.32, 0.45, 0.56))
	var pants_mat = _make_mat(Color(0.22, 0.25, 0.30))
	var hair_mat = _make_mat(Color(0.24, 0.18, 0.14))
	var skin_mat = _make_mat(Color(0.84, 0.69, 0.57))
	var shoe_mat: StandardMaterial3D = _make_mat(Color(0.16, 0.15, 0.14))
	var visor_mat: StandardMaterial3D = _make_mat(Color(0.14, 0.16, 0.20))

	_materials = {
		"Shirt": torso_mat,
		"Pants": pants_mat,
		"Hair": hair_mat,
		"Skin": skin_mat,
		"Shoes": shoe_mat,
		"Accent": visor_mat,
	}

	# Torso
	var torso: MeshInstance3D = MeshInstance3D.new()
	torso.name = "Torso"
	var torso_mesh: BoxMesh = BoxMesh.new()
	torso_mesh.size = Vector3(0.34, 0.56, 0.20)
	torso.mesh = torso_mesh
	torso.material_override = torso_mat
	torso.position = Vector3(0.0, 1.12, 0.0)
	_character_root.add_child(torso)

	# Head + Hair + band facing +Z
	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.54, 0.0)
	_character_root.add_child(head_pivot)

	var head: MeshInstance3D = MeshInstance3D.new()
	head.name = "Head"
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.135
	head_mesh.height = 0.27
	head.mesh = head_mesh
	head.material_override = skin_mat
	head_pivot.add_child(head)

	var hair: MeshInstance3D = MeshInstance3D.new()
	hair.name = "Hair"
	var hair_mesh: SphereMesh = SphereMesh.new()
	hair_mesh.radius = 0.142
	hair_mesh.height = 0.20
	hair.mesh = hair_mesh
	hair.material_override = hair_mat
	hair.position = Vector3(0.0, 0.055, -0.015)
	head_pivot.add_child(hair)

	var face_band: MeshInstance3D = MeshInstance3D.new()
	face_band.name = "FaceDirectionBand"
	var band_mesh: BoxMesh = BoxMesh.new()
	band_mesh.size = Vector3(0.16, 0.045, 0.05)
	face_band.mesh = band_mesh
	face_band.material_override = visor_mat
	face_band.position = Vector3(0.0, 0.02, 0.12)
	head_pivot.add_child(face_band)

	# Arms
	_add_limb("LeftArmPivot", Vector3(-0.23, 1.36, 0.0), 0.06, 0.48, torso_mat, Vector3(0.0, -0.22, 0.0))
	_add_limb("RightArmPivot", Vector3(0.23, 1.36, 0.0), 0.06, 0.48, torso_mat, Vector3(0.0, -0.22, 0.0))

	# Legs + Shoes
	var left_leg: Node3D = _add_limb("LeftLegPivot", Vector3(-0.095, 0.84, 0.0), 0.075, 0.72, pants_mat, Vector3(0.0, -0.36, 0.0))
	var right_leg: Node3D = _add_limb("RightLegPivot", Vector3(0.095, 0.84, 0.0), 0.075, 0.72, pants_mat, Vector3(0.0, -0.36, 0.0))
	_add_shoe(left_leg, shoe_mat)
	_add_shoe(right_leg, shoe_mat)


func _make_mat(col: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	return mat


func _add_limb(
	pivot_name: String,
	pivot_pos: Vector3,
	radius: float,
	height: float,
	mat: StandardMaterial3D,
	mesh_offset: Vector3
) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.name = pivot_name
	pivot.position = pivot_pos
	_character_root.add_child(pivot)

	var limb: MeshInstance3D = MeshInstance3D.new()
	limb.name = "Mesh"
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = radius
	cap.height = height
	limb.mesh = cap
	limb.material_override = mat
	limb.position = mesh_offset
	pivot.add_child(limb)
	return pivot


func _add_shoe(leg_pivot: Node3D, shoe_mat: StandardMaterial3D) -> void:
	var shoe: MeshInstance3D = MeshInstance3D.new()
	shoe.name = "Shoe"
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.13, 0.10, 0.22)
	shoe.mesh = box
	shoe.material_override = shoe_mat
	shoe.position = Vector3(0.0, -0.76, 0.04)
	leg_pivot.add_child(shoe)


func set_appearance(
	shirt_color: Color,
	pants_color: Color,
	hair_color: Color,
	skin_color: Color = Color(0.84, 0.69, 0.57)
) -> void:
	_aplicar_a_intencion("Shirt", shirt_color)
	_aplicar_a_intencion("Pants", pants_color)
	_aplicar_a_intencion("Hair", hair_color)
	_aplicar_a_intencion("Skin", skin_color)


## Aplica un color a todas las meshes de una intención (ej. todas las de "Shirt").
func _aplicar_a_intencion(key: String, color: Color) -> void:
	for mat: StandardMaterial3D in _materials.get(key, []):
		mat.albedo_color = color


## Activa o desactiva un accesorio del modelo por nombre ("Cap", "Badge",
## "Bag", "Apron", ...). Sirve para diferenciar variantes de NPC (policía,
## dependienta, civil) sin duplicar modelos.
func set_accessory(name: String, show: bool) -> void:
	## "Cap" incluye la visera y "Bag" la correa, para que la variante se vea completa.
	var names: Array[String] = [name]
	if name == "Cap":
		names = ["Cap", "CapBrim"]
	elif name == "Bag":
		names = ["Bag", "BagStrap"]
	for n: String in names:
		var acc: MeshInstance3D = _accessories.get(n, null)
		if acc != null:
			acc.visible = show


func _on_tree_exiting() -> void:
	if _character_root != null and _character_root.is_inside_tree():
		_character_root.queue_free()
	if _camera != null and _camera.is_inside_tree():
		_camera.queue_free()
	if _animation_player != null and _animation_player.is_inside_tree():
		_animation_player.queue_free()


func _setup_placeholder_animations() -> void:
	var lib: AnimationLibrary = AnimationLibrary.new()
	_animation_player.add_animation_library("", lib)

	# Idle: subtle breathing + neutral limb pose.
	var idle_anim: Animation = Animation.new()
	idle_anim.length = 2.0
	idle_anim.loop_mode = Animation.LOOP_PINGPONG
	var t_torso: int = idle_anim.add_track(Animation.TYPE_VALUE)
	idle_anim.track_set_path(t_torso, "Torso:scale:y")
	idle_anim.track_insert_key(t_torso, 0.0, 1.0)
	idle_anim.track_insert_key(t_torso, 1.0, 1.025)
	idle_anim.track_insert_key(t_torso, 2.0, 1.0)
	for limb_name: String in ["LeftArmPivot", "RightArmPivot", "LeftLegPivot", "RightLegPivot"]:
		var t_reset: int = idle_anim.add_track(Animation.TYPE_VALUE)
		idle_anim.track_set_path(t_reset, "%s:rotation:x" % limb_name)
		idle_anim.track_insert_key(t_reset, 0.0, 0.0)
	lib.add_animation("idle", idle_anim)

	# Walk: opposing arm/leg swing + gentle vertical step bob.
	lib.add_animation("walk", _create_stride_animation(0.65, 0.55))
	# Run: faster, wider stride.
	lib.add_animation("run", _create_stride_animation(0.38, 0.85))

	if _animation_player != null and DisplayServer.get_name() != "headless":
		call_deferred("_play_idle_deferred")


func _create_stride_animation(duration: float, swing_rad: float) -> Animation:
	var anim: Animation = Animation.new()
	anim.length = duration
	anim.loop_mode = Animation.LOOP_LINEAR
	var q1: float = duration * 0.25
	var q2: float = duration * 0.5
	var q3: float = duration * 0.75

	_add_swing_track(anim, "LeftLegPivot:rotation:x", duration, q1, q2, q3, swing_rad)
	_add_swing_track(anim, "RightLegPivot:rotation:x", duration, q1, q2, q3, -swing_rad)
	_add_swing_track(anim, "LeftArmPivot:rotation:x", duration, q1, q2, q3, -swing_rad * 0.75)
	_add_swing_track(anim, "RightArmPivot:rotation:x", duration, q1, q2, q3, swing_rad * 0.75)

	var bob_track: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(bob_track, ".:position:y")
	anim.track_insert_key(bob_track, 0.0, 0.0)
	anim.track_insert_key(bob_track, q1, 0.03)
	anim.track_insert_key(bob_track, q2, 0.0)
	anim.track_insert_key(bob_track, q3, 0.03)
	anim.track_insert_key(bob_track, duration, 0.0)
	return anim


func _add_swing_track(
	anim: Animation,
	path: String,
	duration: float,
	q1: float,
	q2: float,
	q3: float,
	amp: float
) -> void:
	var idx: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(idx, path)
	anim.track_insert_key(idx, 0.0, 0.0)
	anim.track_insert_key(idx, q1, amp)
	anim.track_insert_key(idx, q2, 0.0)
	anim.track_insert_key(idx, q3, -amp)
	anim.track_insert_key(idx, duration, 0.0)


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


## Cambia dirección según IsoMath.get_direction_index_8 (0=E, 1=SE, 2=S, 3=SW, 4=W, 5=NW, 6=N, 7=NE).
func set_direction(dir: int) -> void:
	dir = wrapi(dir, 0, 8)
	if _current_direction == dir:
		return
	_current_direction = dir
	_apply_direction_rotation(dir)


func _apply_direction_rotation(dir: int) -> void:
	if use_3d_model and _character_root != null:
		_character_root.rotation.y = (3.0 * PI / 4.0) - float(dir) * (PI / 4.0)


func pre_render_fallbacks() -> void:
	if not use_3d_model or DisplayServer.get_name() == "headless":
		return
	var states: Array[String] = FALLBACK_STATES
	_fallback_sprites.clear()
	for state: String in states:
		var count: int = int(FALLBACK_FRAME_COUNTS.get(state, 1))
		var length: float = 0.0
		var anim: Animation = null
		if _animation_player != null:
			anim = _animation_player.get_animation(state)
		if anim != null:
			length = anim.length
		var per_dir: Dictionary = {}
		for dir: int in range(8):
			per_dir[dir] = []
		for frame_i: int in range(count):
			var t: float = (float(frame_i) / float(count)) * length
			for dir: int in range(8):
				if _animation_player != null:
					_animation_player.play(state)
					_animation_player.seek(t, true)
				set_direction(dir)
				render_target_update_mode = SubViewport.UPDATE_ALWAYS
				await get_tree().process_frame
				var img: Image = get_texture().get_image()
				if img != null:
					var tex: ImageTexture = ImageTexture.create_from_image(img)
					var frames: Array = per_dir[dir]
					frames.append(tex)
		_fallback_sprites[state] = per_dir
	if _animation_player != null:
		_animation_player.play("idle")
	set_direction(2)


func get_fallback_sprite(state: String, dir: int, frame: int = 0) -> Texture2D:
	if not _fallback_sprites.has(state):
		return null
	dir = wrapi(dir, 0, 8)
	var frames: Array = _fallback_sprites[state].get(dir, [])
	if frames.is_empty():
		return null
	return frames[wrapi(frame, 0, frames.size())]


func get_fallback_frame_count(state: String) -> int:
	if not _fallback_sprites.has(state):
		return 0
	var frames: Array = _fallback_sprites[state].get(0, [])
	return frames.size()


## Segundos entre fotogramas del fallback, para reproducirlo a la misma
## velocidad que la animación 3D original.
func get_fallback_frame_duration(state: String) -> float:
	var count: int = get_fallback_frame_count(state)
	if count <= 1 or _animation_player == null:
		return 0.2
	var anim: Animation = _animation_player.get_animation(state)
	if anim == null:
		return 0.2
	return anim.length / float(count)


## Libera las texturas pre-renderizadas cuando el NPC ya guardó su copia; el
## viewport puede reutilizarse para otra apariencia sin arrastrar memoria.
func clear_fallback_sprites() -> void:
	_fallback_sprites.clear()
