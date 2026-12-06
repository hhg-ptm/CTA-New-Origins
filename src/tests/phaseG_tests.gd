extends Node
## Headless test suite for Phase G (LightGrid, FOV, day/night).

var _passes: int = 0
var _failures: int = 0


func _ready() -> void:
	_test_light_grid()
	_test_field_of_view()
	_test_day_night_canvas_loads()
	_test_light_overlay_multiplies()

	print("[TESTS PG] %d passed, %d failed" % [_passes, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		_passes += 1
	else:
		_failures += 1
		printerr("[FAIL] " + message)


func _test_light_grid() -> void:
	var lg: LightGrid = LightGrid.new(5, 5)
	_check(lg.get_texture() != null, "LightGrid crea textura")
	lg.set_light(2, 2, 1.0)
	_check(_approx(lg.get_light(2, 2), 1.0), "set_light funciona")
	# Propagation.
	lg.clear()
	lg.propagate(2, 2, 1.0, 0.2, func(x, y): return false)
	_check(lg.get_light(2, 2) > 0.0, "Propagacion ilumina el origen")
	_check(lg.get_light(1, 2) > 0.0, "Propagacion ilumina vecinos")
	# Serialization.
	var data: Dictionary = lg.serialize()
	var lg2: LightGrid = LightGrid.new(1, 1)
	lg2.deserialize(data)
	_check(lg2.width == 5, "Serializacion de LightGrid")


func _approx(a: float, b: float, epsilon: float = 0.001) -> bool:
	return absf(a - b) <= epsilon


func _test_field_of_view() -> void:
	var grid: EdgeGrid = EdgeGrid.new()
	var fov: FieldOfView = FieldOfView.new()
	fov.compute(grid, 2, 2, 3)
	_check(fov.is_visible(2, 2), "Origen es visible")
	_check(fov.is_visible(3, 2), "Vecino es visible")


func _test_day_night_canvas_loads() -> void:
	var script: GDScript = load("res://scripts/world/day_night_canvas.gd") as GDScript
	_check(script != null, "DayNightCanvas script se carga")


## Regresión del bug de pantalla negra (K1.5-fix): el overlay de luz debe
## MULTIPLICAR la escena, no taparla con un gris opaco.
func _test_light_overlay_multiplies() -> void:
	var code: String = FileAccess.get_file_as_string("res://shaders/light_grid.gdshader")
	_check(code.contains("render_mode unshaded, blend_mul"), "light_grid.gdshader usa blend_mul")

	var dnc: DayNightCycle = DayNightCycle.new()
	dnc.color = Color(1.0, 0.99, 0.96)
	_check(dnc.get_ambient_light() >= 0.99, "Ambiente de día no oscurece")
	dnc.color = Color(0.14, 0.17, 0.28)
	_check(dnc.get_ambient_light() <= 0.7, "Ambiente de noche oscurece pero no a negro")
	dnc.free()