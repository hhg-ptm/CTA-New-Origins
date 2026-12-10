extends Node
## Manages crime reporting, wanted levels, and decay.

signal wanted_changed(level: int)
signal crime_reported(crime_type: String, severity: int)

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