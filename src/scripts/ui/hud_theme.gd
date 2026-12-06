class_name HUDTheme
extends Resource
## Tema visual unificado para el HUD.
## Define colores, fuentes y estilos compartidos.

@export var font: FontFile = null
@export var font_size: int = 14
@export var font_color: Color = Color(0.95, 0.92, 0.88, 1.0)
@export var font_outline_color: Color = Color(0.0, 0.0, 0.0, 0.8)
@export var font_outline_size: int = 1

@export var panel_bg_color: Color = Color(0.08, 0.08, 0.10, 0.92)
@export var panel_border_color: Color = Color(0.25, 0.22, 0.18, 0.6)
@export var panel_corner_radius: int = 6

@export var progress_bg_color: Color = Color(0.12, 0.10, 0.08, 0.85)
@export var progress_fill_color: Color = Color(0.55, 0.45, 0.35, 1.0)
@export var progress_border_color: Color = Color(0.25, 0.20, 0.15, 0.6)

@export var moodle_ok_color: Color = Color(0.35, 0.75, 0.35, 1.0)
@export var moodle_warn_color: Color = Color(0.95, 0.75, 0.15, 1.0)
@export var moodle_danger_color: Color = Color(0.9, 0.3, 0.2, 1.0)

@export var health_healthy_color: Color = Color(0.4, 0.8, 0.4, 1.0)
@export var health_hurt_color: Color = Color(0.9, 0.6, 0.2, 1.0)
@export var health_critical_color: Color = Color(0.9, 0.2, 0.15, 1.0)

@export var context_menu_bg: Color = Color(0.10, 0.08, 0.06, 0.96)
@export var context_menu_hover: Color = Color(0.35, 0.28, 0.20, 0.9)
@export var context_menu_text: Color = Color(0.95, 0.92, 0.88, 1.0)

@export var action_progress_bg: Color = Color(0.12, 0.10, 0.08, 0.9)
@export var action_progress_fill: Color = Color(0.65, 0.52, 0.38, 1.0)
@export var action_progress_text: Color = Color(0.95, 0.92, 0.88, 1.0)

@export var panel_margin: int = 8
@export var item_spacing: int = 4
@export var icon_size: int = 18


func _init() -> void:
	# La fuente por defecto la aporta el tema del motor. Aquí no se carga
	# ningún recurso: `font` queda nulo hasta que se asigne uno real.
	pass