class_name PoliceNPC
extends NPC
## Fictional security/police officer that patrols and chases wanted players.

@export var chase_speed: float = 150.0
@export var arrest_distance: float = 24.0
@export var fine_amount: float = 100.0

var _target: Node2D = null
var _arresting: bool = false


func _ready() -> void:
	# Generic fictional security uniform (no real police badges or emblems).
	shirt_color = Color("#273549")
	pants_color = Color("#1c2430")
	hair_color = Color("#241e1a")
	super._ready()
	npc_name = "Policía"
	add_to_group(&"police")


func _physics_process(delta: float) -> void:
	if CrimeManager.get_wanted_level() <= 0:
		super._physics_process(delta)
		return
	if _target == null or not is_instance_valid(_target):
		var players: Array = get_tree().get_nodes_in_group(&"player")
		if not players.is_empty():
			_target = players[0] as Node2D
	if _target == null:
		super._physics_process(delta)
		return
	var to_player: Vector2 = _target.global_position - global_position
	var dist: float = to_player.length()
	if dist < arrest_distance:
		if not _arresting:
			_arresting = true
			_arrest(_target)
		velocity = Vector2.ZERO
		_update_visual()
		return
	velocity = to_player.normalized() * chase_speed
	move_and_slide()
	_update_visual()


func _arrest(player: Node2D) -> void:
	if CrimeManager.get_wanted_level() <= 0:
		_arresting = false
		return
	EventBus.notification_pushed.emit("¡Arrestado! Multa de %.2f." % fine_amount, &"error")
	CrimeManager.wanted_level = 0
	CrimeManager.wanted_changed.emit(0)
	# El arresto se lleva todo el dinero disponible, sin dejar saldo negativo.
	GameState.spend(minf(fine_amount, GameState.money))
	if player != null:
		player.global_position = Vector2(0.0, 0.0)
	_arresting = false
