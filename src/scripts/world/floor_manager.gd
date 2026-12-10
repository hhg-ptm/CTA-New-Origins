class_name FloorManager
extends Node2D
## Coordinates multi-floor visibility, physics isolation, fall gravity, and stair transitions.
##
## Floors and their interactables can be created at any time (hand-authored test
## world, procedural interiors, streamed chunks). Instead of wiring stairs once at
## startup, every FloorLevel reports new children and the manager wires them
## automatically. This is what makes dynamic interiors safe.

@export var auto_fall_enabled: bool = true
## Gravedad visual de la caída, en píxeles por segundo al cuadrado. La altura
## de planta son 192 px, así que una caída de una planta dura ~0,4 s.
@export var fall_gravity_px: float = 2400.0

var _floors: Dictionary = {} # int -> FloorLevel
var _active_floor: int = 0
var _player: PlayerController
var _cutaway_signature: int = -2147483648
var _is_player_indoors: bool = false
## Edificio que se muestra en corte desde fuera: cuando tapa al jugador o
## cuando el jugador está lo bastante cerca de cualquiera de sus caras (D15).
## Mientras exista, se aplica el cutaway estilo Project Zomboid: tejado fuera,
## plantas superiores ocultas y muros cortados por encima de la línea de los
## pies; suelo y muebles se quedan.
var _occluding_zone: InteriorZone = null
## Edificio en el que está el jugador. Su interior también se considera
## conocido para que el mobiliario no parpadee con el cono de visión.
var _occupied_zone: InteriorZone = null
## Primera planta del edificio oclusor cuyos muros se cruzan de verdad con el
## sprite del jugador. Si solo lo tapa la planta alta, esta vale la planta
## superior y la baja se queda entera (D16).
var _occlusion_from: int = -1
## Huella revelada a PerceptionSystem; vacía si la planta baja sigue cerrada.
var _reveal_footprint: Rect2i = Rect2i()
## Píxeles por debajo de los pies del jugador donde corta el modo legacy
## (TileMapLayer). Las piezas de arista usan un plano horizontal fijo.
const OCCLUSION_CUT_OFFSET: float = 12.0
## Plantas que participan en el tránsito de la escalera (-1 si no hay ninguna).
## `_climb_target` es la que entra; `_climb_source` la que sale.
var _climb_target: int = -1
var _climb_source: int = -1

var _falling: bool = false
var _fall_from_floor: int = 0
var _fall_to_floor: int = 0
var _fall_drop_px: float = 0.0
var _fall_elapsed: float = 0.0


func register_floor(level: FloorLevel) -> void:
	_floors[level.floor_index] = level
	if not level.is_inside_tree():
		add_child(level)
	if level.y_sort_root != null:
		if not level.y_sort_root.child_entered_tree.is_connected(_on_floor_child_entered):
			level.y_sort_root.child_entered_tree.connect(_on_floor_child_entered.bind(level))
		_wire_floor_children(level)


func bind_player(player: PlayerController, initial_floor: int = 0) -> void:
	_player = player
	switch_player_to_floor(initial_floor, _player.global_position)


func get_floor(index: int) -> FloorLevel:
	return _floors.get(index, null)


func get_active_floor_index() -> int:
	return _active_floor


func get_floor_indices() -> Array:
	return _floors.keys()


func get_climb_target() -> int:
	return _climb_target


func _process(_delta: float) -> void:
	_update_climb_reveal()
	_refresh_interior_visibility()
	if _player != null and _floors.has(_active_floor):
		var active_level: FloorLevel = _floors[_active_floor]
		var radius: float = 280.0 if _is_player_indoors else 145.0
		active_level.update_player_cutaway(_player.global_position, radius)
		# El corte de muros sigue al jugador mientras camina detrás del edificio.
		if _occluding_zone != null:
			active_level.update_occlusion_cut(_occlusion_cut_y())


func _physics_process(delta: float) -> void:
	if _falling:
		_update_fall(delta)
	elif auto_fall_enabled:
		_check_unsupported_floor_fall()


func is_falling() -> bool:
	return _falling


func get_fall_height() -> float:
	return _player.get_visual_height_offset() if _player != null else 0.0


## Drops the player down to the highest supported floor below whenever they step
## off an upper floor (for example, exiting through an upper-story window).
func _check_unsupported_floor_fall() -> void:
	if _player == null or _active_floor <= 0 or _player.in_vehicle():
		return
	var active_level: FloorLevel = _floors.get(_active_floor, null)
	if active_level == null or active_level.ground_layer == null:
		return
	if active_level.ground_layer.get_used_cells().is_empty():
		return

	var cell: Vector2i = active_level.ground_layer.local_to_map(
		active_level.ground_layer.to_local(_player.global_position)
	)
	if active_level.ground_layer.get_cell_source_id(cell) != -1:
		return
	# El hueco de la escalera no tiene baldosa a propósito. Si el jugador está
	# sobre el pasillo de una rampa activa, la escalera lo sostiene y no debe
	# dispararse una caída por el hueco.
	if _is_supported_by_stairs(active_level):
		return

	var fallen_from: int = _active_floor
	var landing_floor: int = 0
	for candidate: int in range(_active_floor - 1, -1, -1):
		var lower_level: FloorLevel = _floors.get(candidate, null)
		if lower_level != null and lower_level.ground_layer != null:
			if candidate == 0 or lower_level.ground_layer.get_cell_source_id(cell) != -1:
				landing_floor = candidate
				break

	_start_fall(fallen_from, landing_floor)


func _is_supported_by_stairs(level: FloorLevel) -> bool:
	if _player == null or level.y_sort_root == null:
		return false
	for child: Node in level.y_sort_root.get_children():
		if child is StairsInteractable:
			var stairs: StairsInteractable = child as StairsInteractable
			if stairs.supports_world_position(_player.global_position):
				return true
	return false


## Inicia una caída visual: el jugador sigue perteneciendo a la planta alta,
## pero su sprite, luces y cámara descienden con gravedad hasta el suelo.
## Al terminar se cambia de planta en la misma posición de pantalla.
func _start_fall(from_floor: int, to_floor: int) -> void:
	if _player == null or _falling:
		return
	_falling = true
	_fall_from_floor = from_floor
	_fall_to_floor = to_floor
	_fall_drop_px = maxf(1.0, float(from_floor - to_floor) * IsoConfig.LEVEL_HEIGHT_PX)
	_fall_elapsed = 0.0
	_player.set_visual_height_offset(0.0)
	_player.set_movement_locked(true)


func _update_fall(delta: float) -> void:
	if _player == null:
		_falling = false
		return
	_fall_elapsed += delta
	var height: float = 0.5 * fall_gravity_px * _fall_elapsed * _fall_elapsed
	if height >= _fall_drop_px:
		_player.set_visual_height_offset(_fall_drop_px)
		_finish_fall()
		return
	_player.set_visual_height_offset(height)


func _finish_fall() -> void:
	var fallen_from: int = _fall_from_floor
	var landing_floor: int = _fall_to_floor
	_falling = false
	# `switch_player_to_floor` compensa la altura de planta y reinicia el
	# offset visual, así que no hay salto de posición en pantalla.
	switch_player_to_floor(landing_floor, _player.global_position)
	_player.set_movement_locked(false)
	_player.velocity *= 0.25
	EventBus.noise_emitted.emit(_player.global_position, landing_floor, 260.0, _player.get_instance_id())
	EventBus.notification_pushed.emit(
		"¡Has caído desde la Planta %d a la Planta %d!" % [fallen_from, landing_floor],
		&"warning"
	)
	var health: BodyHealth = _player.get_body_health()
	if health != null:
		var floors_fallen: int = fallen_from - landing_floor
		var dmg: float = 6.0 * float(floors_fallen)
		var injury: BodyHealth.Injury = BodyHealth.Injury.FRACTURE if floors_fallen >= 2 else BodyHealth.Injury.BRUISE
		health.apply_damage(BodyHealth.Part.LEFT_LEG, dmg, injury)
		health.apply_damage(BodyHealth.Part.RIGHT_LEG, dmg, injury)


## Durante el tránsito por la escalera se funden las dos plantas implicadas:
## la que se deja y la que se entra. Al subir, la superior aparece; al bajar,
## la inferior. El fundido de la planta 0 se limita al rectángulo de la
## vivienda para que la calle y las casas vecinas sigan visibles.
func _update_climb_reveal() -> void:
	var target: int = -1
	var source: int = -1
	var reveal: float = 1.0
	var footprint: Rect2i = Rect2i()
	if _player != null and not _falling:
		var h: float = _player.get_visual_height_offset()
		if absf(h) > 1.0:
			var progress: float = clampf(absf(h) / IsoConfig.LEVEL_HEIGHT_PX, 0.0, 1.0)
			source = _active_floor
			target = _active_floor + 1 if h < 0.0 else _active_floor - 1
			if not _floors.has(target):
				target = -1
				source = -1
			else:
				# Aparición tardía: al principio se ve sobre todo la escalera;
				# cerca del final la planta nueva ya está completa.
				reveal = smoothstep(0.12, 1.0, progress)
				var zone: InteriorZone = _get_zone_at_player()
				if zone != null:
					footprint = zone.footprint
				else:
					# Salvaguarda: sin zona interior no se puede fundir la planta
					# entera (la calle de la planta 0 desaparecería). Se limita a
					# un rectángulo alrededor del jugador.
					footprint = _fallback_footprint()
	if target == -1:
		if _climb_target != -1 or _climb_source != -1:
			_reset_climb_reveal(_climb_target)
			_reset_climb_reveal(_climb_source)
		_climb_target = -1
		_climb_source = -1
		return
	if target != _climb_target or source != _climb_source:
		_climb_target = target
		_climb_source = source
		_refresh_interior_visibility(true)
	var destination: FloorLevel = _floors.get(target, null)
	if destination != null:
		destination.set_floor_hidden(false)
		destination.set_climb_transition(reveal, footprint)
	var origin: FloorLevel = _floors.get(source, null)
	if origin != null:
		origin.set_climb_transition(1.0 - reveal, footprint)


func _reset_climb_reveal(floor_index: int) -> void:
	if floor_index == -1:
		return
	var level: FloorLevel = _floors.get(floor_index, null)
	if level != null:
		level.set_climb_reveal(1.0)


## Rectángulo de emergencia cuando la escalera no está dentro de una zona
## interior conocida: evita fundir toda la capa de suelo (calle incluida).
func _fallback_footprint() -> Rect2i:
	if _player == null:
		return Rect2i()
	var level: FloorLevel = _floors.get(_active_floor, null)
	if level == null or level.ground_layer == null:
		return Rect2i()
	var cell: Vector2i = level.ground_layer.local_to_map(
		level.ground_layer.to_local(_player.global_position)
	)
	return Rect2i(cell - Vector2i(4, 4), Vector2i(9, 9))


## Zona interior de la planta activa que contiene al jugador. Se usa para
## limitar el fundido a la vivienda aunque la zona aún no esté "ocupada" en el
## fotograma exacto del tránsito.
func _get_zone_at_player() -> InteriorZone:
	if _player == null:
		return null
	for node: Node in get_tree().get_nodes_in_group(&"interior_zones"):
		var zone: InteriorZone = node as InteriorZone
		if zone == null or zone.floor_index != _active_floor or zone.ground_layer == null:
			continue
		var cell: Vector2i = zone.ground_layer.local_to_map(zone.ground_layer.to_local(_player.global_position))
		if zone.footprint.has_point(cell):
			return zone
	return null


## Decide qué plantas se ven. Fuera de cualquier edificio se ven todas (la
## superior con su tejado). Dentro del edificio ocupado se oculta el contenido
## de las plantas por encima del jugador, pero solo si ese edificio continúa
## arriba; las casas vecinas conservan sus plantas y tejados.
func _refresh_interior_visibility(force: bool = false) -> void:
	var occupied: InteriorZone = null
	var occluding: InteriorZone = null
	for node: Node in get_tree().get_nodes_in_group(&"interior_zones"):
		var zone: InteriorZone = node as InteriorZone
		if zone == null or zone.floor_index != _active_floor:
			continue
		if occupied == null and zone.is_occupied():
			occupied = zone
		if occupied == null and occluding == null and _player != null:
			# D17: el edificio solo se abre si de verdad se interpone entre la
			# cámara y el jugador. Ya no se abre por proximidad: desde la calle
			# la casa se ve cerrada y su interior no se muestra.
			if zone.is_occluding_player(_player):
				occluding = zone
	var cell: Vector2i = Vector2i.ZERO
	if occupied != null and _player != null and occupied.ground_layer != null:
		cell = occupied.ground_layer.local_to_map(occupied.ground_layer.to_local(_player.global_position))
	# D16: solo se cortan las plantas cuyos muros se cruzan con el sprite. Si la
	# planta baja no llega a taparlo (el jugador está por encima de sus muros),
	# solo desaparece la parte de arriba; la baja se queda cerrada.
	var occlusion_from: int = -1
	if occluding != null and _player != null:
		occlusion_from = _lowest_covering_floor(occluding)
	var signature: int = (1 if occupied != null else 0) * 3 + (1 if occluding != null else 0)
	signature = signature * 131 + _active_floor
	signature = signature * 131 + cell.x
	signature = signature * 131 + cell.y
	signature = signature * 131 + occlusion_from + 1
	# El sprite se mueve de forma continua: bucket vertical para que el cambio de
	# planta que lo tapa no espere a cruzar una celda entera.
	if _player != null:
		signature = signature * 131 + int(floor(_player.global_position.y / 16.0))
	if occupied != null:
		signature = signature * 131 + occupied.footprint.position.x
		signature = signature * 131 + occupied.footprint.position.y
	if occluding != null:
		signature = signature * 131 + occluding.footprint.position.x
		signature = signature * 131 + occluding.footprint.position.y
	if not force and signature == _cutaway_signature:
		return
	_cutaway_signature = signature
	_is_player_indoors = (occupied != null)
	_occupied_zone = occupied
	_occluding_zone = occluding
	_occlusion_from = occlusion_from
	_reveal_footprint = Rect2i()
	if occupied != null:
		_reveal_footprint = occupied.footprint
	# D17: desde fuera no se revela nada. El interior solo cuenta como conocido
	# cuando el jugador está dentro; si el edificio se corta por oclusión, el
	# mobiliario no se «ilumina» desde la calle.
	for idx: int in _floors.keys():
		var level: FloorLevel = _floors[idx]
		# ¿Esta planta forma parte del edificio que tapa al jugador, desde la
		# primera planta que de verdad se cruza con él? La planta del oclusor
		# siempre; las de encima solo si el edificio continúa en ellas (el
		# tejado/planta alta de la casa tapa muchísimo más que un bar de una
		# sola planta, que no debe tocar la casa vecina).
		var occluding_here: bool = false
		if occluding != null and occlusion_from != -1 and level.floor_index >= occlusion_from:
			if level.floor_index == occluding.floor_index:
				occluding_here = true
			elif level.room_grid != null:
				occluding_here = _building_continues_on_floor(level, occluding)
		var hidden: bool = false
		if level.floor_index > _active_floor and level.room_grid != null:
			if occupied != null:
				hidden = _building_continues_on_floor(level, occupied)
			elif occluding_here:
				# PZ no dibuja las plantas por encima de la del jugador: sin esto
				# la losa de la planta alta seguiría tapándolo aunque se corte el
				# muro de la planta baja.
				hidden = true
		# La planta que se está revelando al subir debe permanecer visible aunque
		# el jugador siga dentro de la planta inferior.
		if level.floor_index == _climb_target:
			hidden = false
		# D17: cuando solo desaparece la parte de arriba, el tejado de la primera
		# planta oculta baja hasta el techo de la planta de abajo. Así el edificio
		# sigue cerrado (no se ve el interior) y el jugador queda por encima.
		var roof_cap: bool = hidden and occupied == null and level.floor_index == occlusion_from
		level.set_floor_hidden(hidden)
		# Recorte interior: solo dentro del edificio ocupado y en la planta activa
		level.set_cutaway_enabled(occupied != null and level.floor_index == _active_floor)
		# Cutaway desde fuera: el tejado desaparece y los muros se cortan con un
		# plano horizontal; el suelo y el mobiliario se conservan.
		if roof_cap:
			# El tejado no se oculta: se baja para hacer de techo. Sin máscara,
			# para que quede opaco sobre toda la huella.
			level.set_occlusion_mask(false)
			level.set_roof_cap(true)
		elif occluding_here:
			level.set_occlusion_mask(true, occluding.footprint, _occlusion_cut_y())
			level.set_roof_cap(false)
		else:
			level.set_occlusion_mask(false)
			level.set_roof_cap(false)


## Huella cuya interior se está mostrando en corte. PerceptionSystem la usa en
## D15 para que las celdas interiores no se oscurezcan por el cono/memoria: el
## mobiliario debe leerse desde fuera sin haber entrado. Si el corte se limita a
## la planta alta (D16), la planta baja sigue cerrada y no se revela nada.
func get_reveal_footprint() -> Rect2i:
	return _reveal_footprint


## Planta desde la que se está cortando el edificio oclusor (-1 si ninguna).
## Las comprobaciones de cutaway la usan para distinguir «corte completo» de
## «solo desaparece la parte de arriba» (D16).
func get_occlusion_from() -> int:
	return _occlusion_from


## Primera planta del edificio oclusor cuyos muros se dibujan por delante del
## jugador y se cruzan con su sprite. Devuelve la planta más alta del edificio
## si ninguna pared lo tapa (solo el tejado o el alero), para ocultar únicamente
## la parte de arriba.
func _lowest_covering_floor(zone: InteriorZone) -> int:
	var from: int = -1
	var top: int = zone.floor_index
	for idx: int in _floors.keys():
		var level: FloorLevel = _floors[idx]
		if level.floor_index < zone.floor_index or level.room_grid == null:
			continue
		if level.floor_index > zone.floor_index and not _building_continues_on_floor(level, zone):
			continue
		top = maxi(top, level.floor_index)
		if level.wall_covers_player(_player, zone.footprint):
			from = level.floor_index if from == -1 else mini(from, level.floor_index)
	return top if from == -1 else from


## Altura de mundo del corte legacy: los pies del jugador algo más abajo para
## que el zócalo del muro no le tape el calzado.
func _occlusion_cut_y() -> float:
	if _player == null:
		return -100000.0
	return _player.global_position.y + OCCLUSION_CUT_OFFSET


## ¿El edificio ocupado tiene contenido en esta planta superior? Se comprueba
## su huella completa, no solo la celda del jugador: si arriba hay un tabique
## justo encima, la planta sigue siendo del edificio y debe ocultarse al mirar
## desde abajo.
func _building_continues_on_floor(level: FloorLevel, occupied: InteriorZone) -> bool:
	var rect: Rect2i = occupied.footprint
	if rect.size == Vector2i.ZERO:
		if _player == null or occupied.ground_layer == null:
			return false
		var cell: Vector2i = occupied.ground_layer.local_to_map(occupied.ground_layer.to_local(_player.global_position))
		return level.room_grid.is_interior_world_cell(cell)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if level.room_grid.is_interior_world_cell(Vector2i(x, y)):
				return true
	return false


func switch_player_to_floor(target_floor: int, world_pos: Vector2) -> void:
	if not _floors.has(target_floor):
		push_warning("FloorManager: Target floor %d does not exist." % target_floor)
		return

	# La rampa termina aquí: las plantas que se estaban fundiendo vuelven a su
	# opacidad normal antes de recalcular la visibilidad de la nueva planta.
	if _climb_target != -1:
		var previous_reveal: FloorLevel = _floors.get(_climb_target, null)
		if previous_reveal != null:
			previous_reveal.set_climb_reveal(1.0)
	if _climb_source != -1:
		var source_reveal: FloorLevel = _floors.get(_climb_source, null)
		if source_reveal != null:
			source_reveal.set_climb_reveal(1.0)
	_climb_target = -1
	_climb_source = -1

	var was_falling: bool = _falling
	_falling = false
	var target_level: FloorLevel = _floors[target_floor]
	var prev_floor: int = _active_floor
	_active_floor = target_floor

	if _player != null:
		var old_parent: Node = _player.get_parent()
		if old_parent != null and old_parent != target_level.y_sort_root:
			old_parent.remove_child(_player)
		if _player.get_parent() != target_level.y_sort_root:
			target_level.y_sort_root.add_child(_player)

		# Target coordinates originate on the source floor; shift them by the
		# full configured floor height after reparenting to the destination level.
		var floor_delta: int = target_floor - prev_floor
		_player.global_position = Vector2(world_pos.x, world_pos.y - float(floor_delta) * IsoConfig.LEVEL_HEIGHT_PX)
		_player.current_floor = target_floor
		# Una rampa o caída deja un offset visual; al cambiar de planta la
		# geometría ya compensa esa altura y el offset debe volver a cero.
		_player.set_visual_height_offset(0.0)
		# La rampa pudo elevar el z del jugador para no quedar bajo el suelo
		# translúcido de la planta superior; dentro de su nueva planta vuelve al
		# orden normal de Y-sort.
		_player.z_index = 0
		if was_falling:
			_player.set_movement_locked(false)

	for idx: int in _floors.keys():
		var lvl: FloorLevel = _floors[idx]
		lvl.set_active_floor(_active_floor)
	if _player != null:
		for zone: Node in get_tree().get_nodes_in_group(&"interior_zones"):
			if zone.has_method("refresh_for_player"):
				zone.call("refresh_for_player", _player)
	# Las zonas acaban de reasignar al jugador; recalcular visibilidad con ese
	# estado antes de emitir el cambio de planta.
	_refresh_interior_visibility(true)
	GameState.current_floor = _active_floor
	EventBus.player_floor_changed.emit(_active_floor)


func _wire_floor_children(level: FloorLevel) -> void:
	for child: Node in level.y_sort_root.get_children():
		_wire_child(child, level)


func _on_floor_child_entered(child: Node, level: FloorLevel) -> void:
	# Defer one frame so the child's own _ready() has cached its @onready nodes.
	call_deferred("_wire_child", child, level)


func _wire_child(child: Node, level: FloorLevel) -> void:
	if not is_instance_valid(child) or not child.is_inside_tree():
		return
	if child is StairsInteractable:
		_connect_stairs_signal(child as StairsInteractable)
	if child is Interactable:
		(child as Interactable).set_floor_active(level.floor_index == _active_floor)


func _connect_stairs_signal(stairs: StairsInteractable) -> void:
	if not stairs.floor_transition_requested.is_connected(_on_stairs_transition):
		stairs.floor_transition_requested.connect(_on_stairs_transition)


func _on_stairs_transition(actor: Node2D, target_floor: int, target_world_pos: Vector2) -> void:
	if actor == _player:
		switch_player_to_floor(target_floor, target_world_pos)
