class_name DayNightCycle
extends CanvasModulate
## Modulates ambient world lighting continuously based on GameTime.get_day_progress().

var _gradient: Gradient


func _ready() -> void:
	add_to_group(&"day_night_cycle")
	_build_default_gradient()
	_update_color()


func _process(_delta: float) -> void:
	_update_color()


func _update_color() -> void:
	if _gradient != null:
		color = _gradient.sample(GameTime.get_day_progress())


## Nivel de luz ambiente para el LightGrid (0..1). De día es 1.0 (no oscurece
## nada); de noche baja a 0.65 para que las farolas destaquen sin dejar la
## pantalla negra. La oscuridad global la sigue aplicando este CanvasModulate.
func get_ambient_light() -> float:
	var lum: float = color.get_luminance()
	return lerpf(0.65, 1.0, smoothstep(0.17, 0.95, lum))


func _build_default_gradient() -> void:
	_gradient = Gradient.new()
	# Stops at normalized time-of-day: 0.0 = 00:00, 0.5 = 12:00, 1.0 = 24:00
	_gradient.offsets = PackedFloat32Array([
		0.00, # 00:00 Midnight
		0.22, # 05:17 Pre-dawn
		0.29, # 07:00 Sunrise
		0.38, # 09:07 Morning
		0.55, # 13:12 Midday
		0.76, # 18:15 Late afternoon
		0.84, # 20:10 Dusk
		0.92, # 22:05 Night
		1.00, # 24:00 Midnight
	])
	_gradient.colors = PackedColorArray([
		Color(0.14, 0.17, 0.28, 1.0),
		Color(0.20, 0.22, 0.34, 1.0),
		Color(0.76, 0.62, 0.58, 1.0),
		Color(0.98, 0.97, 0.94, 1.0),
		Color(1.00, 0.99, 0.96, 1.0),
		Color(0.96, 0.88, 0.78, 1.0),
		Color(0.72, 0.50, 0.46, 1.0),
		Color(0.18, 0.20, 0.32, 1.0),
		Color(0.14, 0.17, 0.28, 1.0),
	])
