extends Node
## Manages crime reporting, wanted levels, and decay.

signal wanted_changed(level: int)
signal crime_reported(crime_type: String, severity: int)
signal crime_witnessed(crime_type: String, witness_count: int)
signal crime_unwitnessed(crime_type: String)

enum CrimeType {
	THEFT,
	TRESPASS,
	ASSAULT,
	VANDALISM,
}

var wanted_level: int = 0
var _decay_timer: float = 0.0
const DECAY_INTERVAL: float = 30.0  # seconds per level decay
const MAX_WANTED: int = 5
## Radio en píxeles dentro del cual un NPC puede ver un delito. Más allá no
## cuenta como testigo, aunque tenga línea de visión.
var witness_radius: float = 320.0
## Proveedor de línea de visión instalado por el mundo (mundo -> celdas ->
## EdgeGrid). Sin él, los tests básicos funcionan solo por distancia.
var _los_provider: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	EventBus.minute_changed.connect(_on_minute_changed)


func _on_minute_changed(_minute: int, _hour: int) -> void:
	# Decay wanted level slowly over in-game minutes.
	if wanted_level <= 0:
		return
	_decay_timer += 1.0
	if _decay_timer >= 60.0:  # 1 game hour
		_decay_timer = 0.0
		wanted_level = maxi(0, wanted_level - 1)
		wanted_changed.emit(wanted_level)
		if wanted_level == 0:
			EventBus.notification_pushed.emit("Has perdido a la policía.", &"info")


func report_crime(crime_type: CrimeType, severity: int = 1) -> void:
	var added: int = clampi(severity, 1, MAX_WANTED)
	wanted_level = clampi(wanted_level + added, 0, MAX_WANTED)
	crime_reported.emit(_crime_name(crime_type), severity)
	wanted_changed.emit(wanted_level)
	EventBus.notification_pushed.emit("¡Delito reportado! Nivel de búsqueda: %d" % wanted_level, &"warning")


## Instala el comprobador de línea de visión del mundo. El proveedor recibe
## (from_global, to_global, floor_index) y devuelve true si no hay muro entre
## ambos. Sin proveedor, los testigos se deciden solo por distancia.
func set_witness_line_of_sight(provider: Callable) -> void:
	_los_provider = provider


## Delito con testigos: solo sube la búsqueda si algún NPC lo ve. Devuelve true
## si fue denunciado. `source_id` permite excluir al propio delincuente.
func commit_crime(
	crime_type: CrimeType,
	severity: int,
	world_position: Vector2,
	floor_index: int = 0,
	source_id: int = 0
) -> bool:
	var witnesses: Array[Node] = find_witnesses(world_position, floor_index, source_id)
	var crime_name: String = _crime_name(crime_type)
	if witnesses.is_empty():
		crime_unwitnessed.emit(crime_name)
		EventBus.notification_pushed.emit("Nadie te ha visto.", &"info")
		return false
	report_crime(crime_type, severity)
	crime_witnessed.emit(crime_name, witnesses.size())
	EventBus.notification_pushed.emit(
		"Un testigo te ha visto (%d)." % witnesses.size(), &"warning"
	)
	return true


## NPCs del grupo `npc` que están en la misma planta, dentro del radio y con
## línea de visión al punto del delito.
func find_witnesses(
	world_position: Vector2,
	floor_index: int = 0,
	source_id: int = 0
) -> Array[Node]:
	var witnesses: Array[Node] = []
	var tree: SceneTree = get_tree()
	if tree == null:
		return witnesses
	for node: Node in tree.get_nodes_in_group(&"npc"):
		if node == null or not is_instance_valid(node):
			continue
		if node.get_instance_id() == source_id:
			continue
		var body: Node2D = node as Node2D
		if body == null:
			continue
		if _floor_index_of(body) != floor_index:
			continue
		if body.global_position.distance_to(world_position) > witness_radius:
			continue
		if not _has_line_of_sight(body.global_position, world_position, floor_index):
			continue
		witnesses.append(body)
	return witnesses


## Planta a la que pertenece un nodo, subiendo por sus ancestros. Los NPCs sin
## FloorLevel (tests sueltos) cuentan como planta 0.
func _floor_index_of(node: Node) -> int:
	var current: Node = node
	while current != null:
		if current is FloorLevel:
			return (current as FloorLevel).floor_index
		current = current.get_parent()
	return 0


func _has_line_of_sight(from_global: Vector2, to_global: Vector2, floor_index: int) -> bool:
	if not _los_provider.is_valid():
		return true
	return bool(_los_provider.call(from_global, to_global, floor_index))


func _crime_name(t: CrimeType) -> String:
	match t:
		CrimeType.THEFT:
			return "Robo"
		CrimeType.TRESPASS:
			return "Allanamiento"
		CrimeType.ASSAULT:
			return "Agresión"
		CrimeType.VANDALISM:
			return "Vandalismo"
	return "Delito"


func get_wanted_level() -> int:
	return wanted_level


func is_wanted() -> bool:
	return wanted_level > 0


func pay_fine(amount: float) -> bool:
	if not GameState.spend(amount):
		return false
	var reduction: int = int(amount / 50.0)
	wanted_level = maxi(0, wanted_level - maxi(1, reduction))
	wanted_changed.emit(wanted_level)
	EventBus.notification_pushed.emit("Multa pagada. Nivel de búsqueda: %d" % wanted_level, &"info")
	return true


func serialize() -> Dictionary:
	return {"wanted_level": wanted_level}


func deserialize(data: Dictionary) -> void:
	wanted_level = clampi(int(data.get("wanted_level", 0)), 0, MAX_WANTED)