class_name FloorManager
extends Node2D
## Coordinates multi-floor visibility, physics isolation, and stair transitions.
##
## Floors and their interactables can be created at any time (hand-authored test
## world, procedural interiors, streamed chunks). Instead of wiring stairs once at
## startup, every FloorLevel reports new children and the manager wires them
## automatically. This is what makes dynamic interiors safe.

var _floors: Dictionary = {} # int -> FloorLevel
var _active_floor: int = 0
var _player: PlayerController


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


func _process(_delta: float) -> void:
	if _player != null and _floors.has(_active_floor):
		var active_level: FloorLevel = _floors[_active_floor]
		active_level.update_player_cutaway(_player.global_position)


func switch_player_to_floor(target_floor: int, world_pos: Vector2) -> void:
	if not _floors.has(target_floor):
		push_warning("FloorManager: Target floor %d does not exist." % target_floor)
		return

	var target_level: FloorLevel = _floors[target_floor]
	var prev_floor: int = _active_floor
	_active_floor = target_floor

	if _player != null:
		var old_parent: Node = _player.get_parent()
		if old_parent != null and old_parent != target_level.y_sort_root:
			old_parent.remove_child(_player)
		if _player.get_parent() != target_level.y_sort_root:
			target_level.y_sort_root.add_child(_player)

		# Target stair coordinates originate on the source floor; shift them by the
		# full configured floor height after reparenting to the destination level.
		var floor_delta: int = target_floor - prev_floor
		_player.global_position = Vector2(world_pos.x, world_pos.y - float(floor_delta) * IsoConfig.LEVEL_HEIGHT_PX)
		_player.current_floor = target_floor

	for idx: int in _floors.keys():
		var lvl: FloorLevel = _floors[idx]
		lvl.set_active_floor(_active_floor)
	if _player != null:
		for zone: Node in get_tree().get_nodes_in_group(&"interior_zones"):
			if zone.has_method("refresh_for_player"):
				zone.call("refresh_for_player", _player)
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
