class_name WorldItem
extends Interactable
## A pickup lying on the ground. Uses the shared Interactable contract so the
## player's existing [E] prompt works without special-casing.

@export var item_id: String = ""
@export var quantity: int = 1
## -1 means "use the current game time when the node enters the tree".
@export var created_at_minutes: int = -1
## Optional full stack snapshot (preserves nested container contents on drop).
var stack_data: Dictionary = {}

var _bob_time: float = 0.0

@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()
	if created_at_minutes < 0:
		created_at_minutes = GameTime.get_elapsed_minutes()
	_refresh_visual()


func _process(delta: float) -> void:
	_bob_time += delta
	if _sprite != null:
		_sprite.position.y = -14.0 + sin(_bob_time * 3.0) * 2.0


func get_prompt_text() -> String:
	var item: ItemData = ItemDatabase.get_item(item_id)
	if item == null:
		return ""
	var suffix: String = " x%d" % quantity if quantity > 1 else ""
	return "[E] Recoger %s%s" % [item.display_name, suffix]


func interact(actor: Node2D) -> void:
	var inventory: Inventory = _resolve_inventory(actor)
	if inventory == null:
		return

	var item: ItemData = ItemDatabase.get_item(item_id)
	if item == null:
		return

	# En headless (tests) o si no hay HUD con ActionProgress, acción instantánea.
	if DisplayServer.get_name() == "headless" or not _has_action_progress(actor):
		_do_pickup(inventory, item, item.display_name, actor)
		return

	# Duración base: 0.5s por unidad, mínimo 0.8s, máximo 3s.
	var duration: float = clampf(quantity * 0.5, 0.8, 3.0)
	var display_name: String = item.display_name
	var suffix: String = " x%d" % quantity if quantity > 1 else ""
	var label: String = "Recogiendo %s%s" % [display_name, suffix]

	# Usar acción temporizada si el actor tiene el método (PlayerController).
	if actor.has_method("start_timed_action"):
		actor.start_timed_action(duration, label, Callable(self, "_do_pickup").bind(inventory, item, display_name, actor))
	else:
		# Fallback instantáneo (NPCs, etc.).
		_do_pickup(inventory, item, display_name, actor)


func _do_pickup(inventory: Inventory, item: ItemData, display_name: String, actor: Node2D) -> void:
	var stack: ItemStack = _build_stack()
	var leftover: int = inventory.add_stack(stack)
	var taken: int = quantity - leftover

	if taken <= 0:
		EventBus.notification_pushed.emit("No puedes cargar más peso.", &"warning")
		return

	quantity = leftover
	if quantity <= 0:
		EventBus.notification_pushed.emit("Recogido: %s x%d" % [display_name, taken], &"info")
		queue_free()
	else:
		stack.quantity = quantity
		stack_data = stack.serialize()
		EventBus.notification_pushed.emit("Recogido parcialmente: %d unidad(es)." % taken, &"warning")


func _build_stack() -> ItemStack:
	if not stack_data.is_empty():
		var restored: ItemStack = ItemStack.new()
		restored.deserialize(stack_data)
		if not restored.item_id.is_empty():
			restored.quantity = quantity
			return restored
	return ItemStack.create(item_id, quantity, created_at_minutes)


func _refresh_visual() -> void:
	var item: ItemData = ItemDatabase.get_item(item_id)
	if item == null:
		push_warning("[WorldItem] Objeto desconocido: %s" % item_id)
		queue_free()
		return
	_sprite.texture = ItemIconFactory.get_icon(item)
	prompt_label = item.display_name


func _resolve_inventory(actor: Node2D) -> Inventory:
	if actor == null or not actor.has_method("get_inventory"):
		return null
	var candidate: Variant = actor.get_inventory()
	if candidate is Inventory:
		return candidate
	return null


func _has_action_progress(actor: Node2D) -> bool:
	if not actor.has_method("start_timed_action"):
		return false
	var hud: Node = actor.get("_hud")
	return hud != null and hud.has_node("ActionProgress")