class_name HUD
extends CanvasLayer
## HUD principal que agrupa MoodlePanel, HealthPanel, GameContextMenu, ActionProgress.
## El HUD de texto legacy solo se muestra en F3 (GameState.debug_mode).

const HUD_THEME_SCRIPT: Script = preload("res://scripts/ui/hud_theme.gd")

@export var theme_resource: Resource = null

var _moodle_panel: MoodlePanel = null
var _health_panel: HealthPanel = null
var _context_menu: GameContextMenu = null
var _action_progress: ActionProgress = null
var _status_panel: VBoxContainer = null
var _money_label: Label = null
var _wanted_label: Label = null

var _player: PlayerController = null
var _debug_hud_visible: bool = false
var _legacy_debug_label: Label = null


func _ready() -> void:
	# CanvasLayer sobre todo (menos debug F3)
	layer = 10

	# Cargar theme por defecto si no hay uno asignado
	if theme_resource == null:
		theme_resource = HUD_THEME_SCRIPT.new() as Resource

	_build_ui()
	_setup_signals()

	# El HUD legacy solo en debug
	_legacy_debug_label = Label.new()
	_legacy_debug_label.name = "LegacyDebugHUD"
	_legacy_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_legacy_debug_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_legacy_debug_label.anchors_preset = Control.PRESET_TOP_LEFT
	_legacy_debug_label.position = Vector2(16, 16)
	_legacy_debug_label.visible = GameState.debug_mode
	_legacy_debug_label.z_index = 1000
	add_child(_legacy_debug_label)


func _build_ui() -> void:
	# Panel de moodles (arriba-izquierda)
	_moodle_panel = MoodlePanel.new()
	_moodle_panel.name = "MoodlePanel"
	_moodle_panel.anchor_left = 0.0
	_moodle_panel.anchor_right = 0.0
	_moodle_panel.offset_left = 16.0
	_moodle_panel.offset_right = 216.0
	_moodle_panel.offset_top = 16.0
	_moodle_panel.offset_bottom = 200.0
	_moodle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moodle_panel.visible = true
	add_child(_moodle_panel)

	# Panel de salud (arriba-derecha)
	_health_panel = HealthPanel.new()
	_health_panel.name = "HealthPanel"
	_health_panel.anchor_left = 1.0
	_health_panel.anchor_top = 0.0
	_health_panel.anchor_right = 1.0
	_health_panel.anchor_bottom = 0.0
	_health_panel.offset_left = -220.0
	_health_panel.offset_right = -16.0
	_health_panel.offset_top = 16.0
	_health_panel.offset_bottom = 200.0
	_health_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_health_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_panel.visible = true
	add_child(_health_panel)

	# Panel de estado (arriba-centro): dinero y nivel de búsqueda. Va aparte de
	# los moodles y la salud para no taparlos y se actualiza por señales.
	_status_panel = VBoxContainer.new()
	_status_panel.name = "StatusPanel"
	_status_panel.anchor_left = 0.5
	_status_panel.anchor_right = 0.5
	_status_panel.offset_left = -110.0
	_status_panel.offset_right = 110.0
	_status_panel.offset_top = 64.0
	_status_panel.offset_bottom = 116.0
	_status_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_panel)

	_money_label = Label.new()
	_money_label.name = "MoneyLabel"
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money_label.add_theme_color_override("font_color", Color(0.95, 0.86, 0.62, 1.0))
	_money_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_money_label.add_theme_constant_override("outline_size", 4)
	_money_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_child(_money_label)

	_wanted_label = Label.new()
	_wanted_label.name = "WantedLabel"
	_wanted_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wanted_label.add_theme_color_override("font_color", Color(0.95, 0.45, 0.35, 1.0))
	_wanted_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_wanted_label.add_theme_constant_override("outline_size", 4)
	_wanted_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wanted_label.visible = false
	_status_panel.add_child(_wanted_label)

	# Menú contextual (popup)
	_context_menu = GameContextMenu.new()
	_context_menu.name = "GameContextMenu"
	_context_menu.connect("action_selected", _on_context_action_selected)
	add_child(_context_menu)

	# Barra de progreso de acciones (centro-abajo)
	_action_progress = ActionProgress.new()
	_action_progress.name = "ActionProgress"
	_action_progress.anchor_left = 0.5
	_action_progress.anchor_top = 1.0
	_action_progress.anchor_right = 0.5
	_action_progress.anchor_bottom = 1.0
	_action_progress.offset_left = -130.0
	_action_progress.offset_top = -148.0
	_action_progress.offset_right = 130.0
	_action_progress.offset_bottom = -76.0
	_action_progress.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_action_progress.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_action_progress.visible = false
	add_child(_action_progress)


func _setup_signals() -> void:
	EventBus.debug_mode_toggled.connect(_on_debug_mode_changed)
	GameState.money_changed.connect(_on_money_changed)
	CrimeManager.wanted_changed.connect(_on_wanted_changed)
	_update_money(GameState.money)
	_update_wanted(CrimeManager.get_wanted_level())


func _on_money_changed(amount: float, _delta: float) -> void:
	_update_money(amount)


func _on_wanted_changed(level: int) -> void:
	_update_wanted(level)


func _update_money(amount: float) -> void:
	if _money_label != null:
		_money_label.text = "Dinero: %.2f" % amount


func _update_wanted(level: int) -> void:
	if _wanted_label == null:
		return
	_wanted_label.visible = level > 0
	_wanted_label.text = "Buscado: %s" % "★".repeat(clampi(level, 0, CrimeManager.MAX_WANTED))


func _on_debug_mode_changed(enabled: bool) -> void:
	_debug_hud_visible = enabled
	if _legacy_debug_label != null:
		_legacy_debug_label.visible = enabled


## API pública para sistemas externos

func bind_player(player: PlayerController) -> void:
	_player = player
	if _player != null:
		var needs_comp: NeedsComponent = _player.get_node_or_null("NeedsComponent")
		if needs_comp != null:
			needs_comp.needs_changed.connect(_on_needs_changed)
		var health_comp: BodyHealthComponent = _player.get_node_or_null("BodyHealthComponent")
		if health_comp != null:
			health_comp.health_changed.connect(_on_health_changed)
		# Solicitar actualización inicial
		_update_all()


func _on_needs_changed(_needs: Needs = null) -> void:
	if _moodle_panel != null and _player != null:
		_moodle_panel.update_from(_player.get_needs(), _player.get_body_health())


func _on_health_changed(_health: BodyHealth = null) -> void:
	if _health_panel != null and _player != null:
		_health_panel.update_from(_player.get_body_health())


func _update_all() -> void:
	if _player != null:
		_on_needs_changed()
		_on_health_changed()


## Context Menu

func show_context_menu(world_pos: Vector2, target: Node, actions: Array[String]) -> void:
	if _context_menu != null:
		# Convertir posición mundo a pantalla
		var canvas_transform: Transform2D = get_viewport().get_canvas_transform()
		var screen_pos: Vector2 = _transform_xform(canvas_transform, world_pos)
		_context_menu.show_at(screen_pos, target, actions)


func _transform_xform(t: Transform2D, v: Vector2) -> Vector2:
	# xform manual: v.x * x_axis + v.y * y_axis + origin
	return Vector2(
		v.x * t.x.x + v.y * t.y.x + t.origin.x,
		v.x * t.x.y + v.y * t.y.y + t.origin.y
	)


func _on_context_action_selected(action: String, target: Node) -> void:
	if target == null:
		return
	if target.has_method("perform_context_action"):
		target.call("perform_context_action", _player, action)
	elif target.has_method("interact"):
		target.call("interact", _player)


## Action Progress

func start_action(duration: float, label: String, on_complete: Callable, on_cancel: Callable = Callable()) -> void:
	if _action_progress != null:
		_action_progress.start(duration, label, on_complete, on_cancel)


func cancel_action() -> void:
	if _action_progress != null:
		_action_progress.cancel()


## Debug HUD Legacy (solo F3)

func _process(_delta: float) -> void:
	if _legacy_debug_label != null and GameState.debug_mode and _player != null:
		var needs: Needs = _player.get_needs()
		var health: BodyHealth = _player.get_body_health()
		var parts: Array[String] = []
		if needs != null:
			parts.append("Hambre: %.1f" % needs.hunger)
			parts.append("Sed: %.1f" % needs.thirst)
			parts.append("Fatiga: %.1f" % needs.fatigue)
			parts.append("Temp: %.1f°C" % needs.body_temperature)
			parts.append("Estrés: %.1f" % needs.stress)
		if health != null:
			parts.append("Salud: %.1f%%" % (health.get_overall_health() * 100.0))
		_legacy_debug_label.text = "\n".join(parts)