extends Node2D
## Main entry point scene. Hosts the active world and debug/status HUD.

const WallTextureFactory = preload("res://scripts/render/wall_texture_factory.gd")

var _last_noise_radius: float = 0.0
var _toast_timer: float = 0.0

@onready var _world: Node2D = $TestWorld
@onready var _clock_label: Label = %ClockLabel
@onready var _status_label: Label = %StatusLabel
@onready var _debug_label: Label = %DebugLabel
@onready var _needs_label: Label = %NeedsLabel
@onready var _prompt_label: Label = %PromptLabel
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _toast_label: Label = %ToastLabel


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		match key:
			KEY_1:
				# Macro shader toggle (instant, no reload).
				VisualDebug.macro_enabled = not VisualDebug.macro_enabled
				if _world != null:
					var fl: Node = _world.get("_floor_0")
					if fl != null and fl.has_method("set_macro_enabled"):
						fl.set_macro_enabled(VisualDebug.macro_enabled)
				get_viewport().set_input_as_handled()
			KEY_0:
				# Borrar caché y reiniciar el juego completo.
				var dir: DirAccess = DirAccess.open("user://cache")
				if dir != null:
					dir.list_dir_begin()
					var f: String = dir.get_next()
					while f != "":
						if not dir.current_is_dir():
							DirAccess.remove_absolute("user://cache/" + f)
						f = dir.get_next()
					dir.list_dir_end()
				WallTextureFactory.clear_memory_cache()
				get_viewport().set_input_as_handled()
				SceneManager.reload_current_scene()
				return


func _ready() -> void:
	EventBus.minute_changed.connect(_on_minute_changed)
	WeatherManager.weather_changed.connect(func(_w): _update_clock())
	EventBus.game_paused.connect(_on_game_paused)
	EventBus.debug_mode_toggled.connect(_on_debug_mode_toggled)
	EventBus.noise_emitted.connect(_on_noise_emitted)
	EventBus.player_floor_changed.connect(_on_player_floor_changed)
	EventBus.notification_pushed.connect(_on_notification_pushed)

	_update_clock()
	_update_status()
	_debug_label.visible = GameState.debug_mode
	_set_legacy_text_visible(GameState.debug_mode)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false
	var player: PlayerController = _world.get_player()
	if player != null and not GameState.ui_modal_open:
		var prompt: String = player.get_active_prompt()
		_prompt_label.visible = not prompt.is_empty()
		_prompt_label.text = prompt
	else:
		_prompt_label.visible = false
	if GameState.debug_mode:
		_update_debug_hud()
	_update_needs_hud()


func _on_minute_changed(_minute: int, _hour: int) -> void:
	_update_clock()


func _on_game_paused(is_paused: bool) -> void:
	_update_status()
	if _pause_menu != null:
		if is_paused:
			_pause_menu.show_menu()
		else:
			_pause_menu.hide_menu()


func _on_debug_mode_toggled(enabled: bool) -> void:
	_debug_label.visible = enabled
	_set_legacy_text_visible(enabled)
	_update_status()


## El bloque de texto clásico (título, fecha, estado, necesidades y controles)
## solo se muestra en modo debug F3. El HUD nuevo es la interfaz normal.
func _set_legacy_text_visible(enabled: bool) -> void:
	var box: Node = get_node_or_null("UI/MarginContainer/VBoxContainer")
	if box == null:
		return
	for child: Node in box.get_children():
		if child is Label:
			(child as Label).visible = enabled


func _on_player_floor_changed(_new_floor: int) -> void:
	_update_status()


func _on_noise_emitted(_pos: Vector2, _floor_level: int, radius: float, _source_id: int) -> void:
	_last_noise_radius = radius


func _on_notification_pushed(message: String, _severity: StringName) -> void:
	_toast_label.text = message
	_toast_label.visible = true
	_toast_timer = 3.0


func _update_clock() -> void:
	_clock_label.text = "Fecha: %s | Hora: %s (x%.0f) | Estación: %s | Tiempo: %s" % [
		GameTime.get_date_string(),
		GameTime.get_time_string(),
		GameTime.time_scale,
		String(GameTime.get_season_name()),
		WeatherManager.get_weather_name(),
	]


func _update_status() -> void:
	var pause_text: String = "PAUSADO" if GameState.is_paused else "EN EJECUCIÓN"
	var debug_text: String = "ON" if GameState.debug_mode else "OFF"
	_status_label.text = "Planta: %d | Estado: %s | Debug (F3): %s | Pausa: Esc" % [
		GameState.current_floor,
		pause_text,
		debug_text,
	]


func _update_debug_hud() -> void:
	var player: PlayerController = _world.get_player()
	if player == null:
		return
	var tile_coords: Vector2i = _world.get_player_tile_coords()
	var dir_name: String = String(IsoMath.get_direction_name(player.facing_index))
	var weight_text: String = "—"
	var inventory: Inventory = player.get_inventory()
	if inventory != null:
		weight_text = "%.1f/%.1f kg" % [inventory.get_total_weight(), inventory.max_weight_kg]
	# Active visual systems overlay (K1 integration status).
	var wall_mode: String = "legacy"
	if _world != null and _world.has_method("get_wall_rendering_mode"):
		wall_mode = _world.get_wall_rendering_mode()
	var collision_mode: String = "EdgeCollision" if wall_mode == "aristas" else "LegacyCollision"
	var systems: String = "GroundTextures: ON | EdgeGrid: ON (F3+6)\nWalls: %s (7) | Movement: %s | Path: AStar2D\nLOS: EdgeGrid + occluders | RoomGrid: ON | LightGrid: OFF\nCharacterViewport: OFF | PostFX: OFF | New HUD: OFF" % [wall_mode, collision_mode]
	var dbg: String = "macro=%s sobredib=%s details=%s colorvar=%s" % [
		"ON" if VisualDebug.macro_enabled else "OFF",
		"ON" if VisualDebug.sobredibujado_enabled else "OFF",
		"ON" if VisualDebug.details_enabled else "OFF",
		"ON" if VisualDebug.color_by_variant else "OFF",
	]
	# Edge counts from test world.
	var edge_info: String = ""
	if _world != null and _world.has_method("get_edge_counts"):
		var ec: Dictionary = _world.get_edge_counts()
		edge_info = "Edges: N=%d W=%d doorN=%d doorW=%d winN=%d winW=%d" % [
			ec.get("N", 0), ec.get("W", 0), ec.get("doorN", 0), ec.get("doorW", 0),
			ec.get("winN", 0), ec.get("winW", 0),
		]
	# Wrap systems line to avoid overflow.
	var cache_status: String = "cache" if TextureCache.last_load_from_cache else "REGEN"
	var systems_lines: String = systems + "\n  [1]macro ON/OFF  [0]borrar cache | macro=" + ("ON" if VisualDebug.macro_enabled else "OFF") + " | tex=" + cache_status
	if edge_info != "":
		systems_lines += "\n  " + edge_info
	_debug_label.text = "Pos: (%.0f, %.0f) | Tile: %s | Planta: %d | Chunks: %d | Dir: %s | Mov: %s | Ruido: %.0f px | Peso: %s\n[Sistemas]\n%s" % [
		player.global_position.x,
		player.global_position.y,
		str(tile_coords),
		player.current_floor,
		_world.get_loaded_chunk_count(),
		dir_name,
		player.get_move_state_name(),
		_last_noise_radius,
		weight_text,
		systems_lines,
	]


func _update_needs_hud() -> void:
	var player: PlayerController = _world.get_player()
	if player == null:
		return
	var needs: Needs = player.get_needs()
	var health: BodyHealth = player.get_body_health()
	if needs == null:
		return
	var flags: Array[String] = needs.get_status_flags()
	var status_text: String = ""
	if not flags.is_empty():
		status_text = " | " + ", ".join(flags)
	var health_text: String = ""
	if health != null:
		health_text = " | Salud: %d%%" % int(health.get_overall_health() * 100.0)
	_needs_label.text = "Hambre: %d  Sed: %d  Fatiga: %d  Temp: %.1fC  Estres: %d  Moral: %d%s%s" % [
		int(needs.hunger),
		int(needs.thirst),
		int(needs.fatigue),
		needs.body_temperature,
		int(needs.stress),
		int(needs.morale),
		status_text,
		health_text,
	]
