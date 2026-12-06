class_name PostProcess
extends CanvasLayer
## Post-proceso global: viñeta, grano, color grading, bloom sutil.
## Se dibuja sobre toda la escena (z_index alto).

const POST_PROCESS_SHADER: Shader = preload("res://shaders/post_process.gdshader")

@export var vignette_strength: float = 0.35:
	set = _set_vignette_strength,
	get = _get_vignette_strength
@export var vignette_radius: float = 0.75:
	set = _set_vignette_radius,
	get = _get_vignette_radius
@export var vignette_smoothness: float = 0.45:
	set = _set_vignette_smoothness,
	get = _get_vignette_smoothness

@export var grain_strength: float = 0.03:
	set = _set_grain_strength,
	get = _get_grain_strength
@export var grain_scale: float = 1.0:
	set = _set_grain_scale,
	get = _get_grain_scale
@export var grain_animation_speed: float = 8.0:
	set = _set_grain_animation_speed,
	get = _get_grain_animation_speed

@export var lift: Vector3 = Vector3(0.0, 0.0, 0.0):
	set = _set_lift,
	get = _get_lift
@export var gamma: Vector3 = Vector3(1.0, 1.0, 1.0):
	set = _set_gamma,
	get = _get_gamma
@export var gain: Vector3 = Vector3(1.0, 1.0, 1.0):
	set = _set_gain,
	get = _get_gain

@export var saturation: float = 1.0:
	set = _set_saturation,
	get = _get_saturation
@export var contrast: float = 1.0:
	set = _set_contrast,
	get = _get_contrast

@export var bloom_threshold: float = 0.85:
	set = _set_bloom_threshold,
	get = _get_bloom_threshold
@export var bloom_intensity: float = 0.15:
	set = _set_bloom_intensity,
	get = _get_bloom_intensity
@export var bloom_radius: float = 0.02:
	set = _set_bloom_radius,
	get = _get_bloom_radius

var _material: ShaderMaterial
var _overlay: Polygon2D
var _noise_texture: NoiseTexture2D


func _ready() -> void:
	# Debe dibujarse sobre todo (UI, percepción, etc.)
	layer = 10  # CanvasLayer layer (más alto = encima)

	_material = ShaderMaterial.new()
	_material.shader = POST_PROCESS_SHADER
	_material.set_shader_parameter("vignette_strength", vignette_strength)
	_material.set_shader_parameter("vignette_radius", vignette_radius)
	_material.set_shader_parameter("vignette_smoothness", vignette_smoothness)
	_material.set_shader_parameter("grain_strength", grain_strength)
	_material.set_shader_parameter("grain_scale", grain_scale)
	_material.set_shader_parameter("grain_animation_speed", grain_animation_speed)
	_material.set_shader_parameter("lift", lift)
	_material.set_shader_parameter("gamma", gamma)
	_material.set_shader_parameter("gain", gain)
	_material.set_shader_parameter("saturation", saturation)
	_material.set_shader_parameter("contrast", contrast)
	_material.set_shader_parameter("bloom_threshold", bloom_threshold)
	_material.set_shader_parameter("bloom_intensity", bloom_intensity)
	_material.set_shader_parameter("bloom_radius", bloom_radius)

	# Textura de ruido para grano
	_noise_texture = NoiseTexture2D.new()
	_noise_texture.width = 512
	_noise_texture.height = 512
	_noise_texture.seamless = true
	var fast_noise: FastNoiseLite = FastNoiseLite.new()
	fast_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fast_noise.frequency = 1.0
	_noise_texture.noise = fast_noise
	_material.set_shader_parameter("noise_texture", _noise_texture)

	_build_overlay()
	if not get_viewport().size_changed.is_connected(_fit_overlay_to_viewport):
		get_viewport().size_changed.connect(_fit_overlay_to_viewport)


func _build_overlay() -> void:
	if _overlay != null:
		return
	_overlay = Polygon2D.new()
	_overlay.name = "PostProcessOverlay"
	_overlay.uv = PackedVector2Array([
		Vector2(0, 0),
		Vector2(1, 0),
		Vector2(1, 1),
		Vector2(0, 1),
	])
	_overlay.material = _material
	_overlay.color = Color.WHITE
	_overlay.light_mask = 0
	_overlay.z_index = 4000
	_overlay.antialiased = false
	add_child(_overlay)
	_fit_overlay_to_viewport()


## El quad debe cubrir toda la pantalla. Antes medía 2x2 px en el origen y el
## post-proceso nunca se veía (D1 de la auditoría).
func _fit_overlay_to_viewport() -> void:
	if _overlay == null:
		return
	var screen: Vector2 = get_viewport().get_visible_rect().size
	_overlay.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(screen.x, 0.0),
		Vector2(screen.x, screen.y),
		Vector2(0.0, screen.y),
	])


# Setters/Getters para parámetros exportados

func _set_vignette_strength(v: float) -> void:
	vignette_strength = clampf(v, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("vignette_strength", vignette_strength)

func _get_vignette_strength() -> float:
	return vignette_strength

func _set_vignette_radius(v: float) -> void:
	vignette_radius = clampf(v, 0.01, 2.0)
	if _material != null:
		_material.set_shader_parameter("vignette_radius", vignette_radius)

func _get_vignette_radius() -> float:
	return vignette_radius

func _set_vignette_smoothness(v: float) -> void:
	vignette_smoothness = clampf(v, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("vignette_smoothness", vignette_smoothness)

func _get_vignette_smoothness() -> float:
	return vignette_smoothness

func _set_grain_strength(v: float) -> void:
	grain_strength = clampf(v, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("grain_strength", grain_strength)

func _get_grain_strength() -> float:
	return grain_strength

func _set_grain_scale(v: float) -> void:
	grain_scale = clampf(v, 0.1, 10.0)
	if _material != null:
		_material.set_shader_parameter("grain_scale", grain_scale)

func _get_grain_scale() -> float:
	return grain_scale

func _set_grain_animation_speed(v: float) -> void:
	grain_animation_speed = clampf(v, 0.0, 60.0)
	if _material != null:
		_material.set_shader_parameter("grain_animation_speed", grain_animation_speed)

func _get_grain_animation_speed() -> float:
	return grain_animation_speed

func _set_lift(v: Vector3) -> void:
	lift = v.clamp(Vector3(-1.0, -1.0, -1.0), Vector3(1.0, 1.0, 1.0))
	if _material != null:
		_material.set_shader_parameter("lift", lift)

func _get_lift() -> Vector3:
	return lift

func _set_gamma(v: Vector3) -> void:
	gamma = v.clamp(Vector3(0.1, 0.1, 0.1), Vector3(3.0, 3.0, 3.0))
	if _material != null:
		_material.set_shader_parameter("gamma", gamma)

func _get_gamma() -> Vector3:
	return gamma

func _set_gain(v: Vector3) -> void:
	gain = v.clamp(Vector3(0.0, 0.0, 0.0), Vector3(2.0, 2.0, 2.0))
	if _material != null:
		_material.set_shader_parameter("gain", gain)

func _get_gain() -> Vector3:
	return gain

func _set_saturation(v: float) -> void:
	saturation = clampf(v, 0.0, 2.0)
	if _material != null:
		_material.set_shader_parameter("saturation", saturation)

func _get_saturation() -> float:
	return saturation

func _set_contrast(v: float) -> void:
	contrast = clampf(v, 0.0, 3.0)
	if _material != null:
		_material.set_shader_parameter("contrast", contrast)

func _get_contrast() -> float:
	return contrast

func _set_bloom_threshold(v: float) -> void:
	bloom_threshold = clampf(v, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("bloom_threshold", bloom_threshold)

func _get_bloom_threshold() -> float:
	return bloom_threshold

func _set_bloom_intensity(v: float) -> void:
	bloom_intensity = clampf(v, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("bloom_intensity", bloom_intensity)

func _get_bloom_intensity() -> float:
	return bloom_intensity

func _set_bloom_radius(v: float) -> void:
	bloom_radius = clampf(v, 0.0, 0.1)
	if _material != null:
		_material.set_shader_parameter("bloom_radius", bloom_radius)

func _get_bloom_radius() -> float:
	return bloom_radius