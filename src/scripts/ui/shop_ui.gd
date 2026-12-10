class_name ShopUI
extends CanvasLayer
## Shop interface for buying and selling items.

var _shop: Shop = null
var _actor: Node2D = null
var _player_inventory: Inventory = null
var _open: bool = false
var _selected_stock_index: int = -1
var _selected_inv_index: int = -1

@onready var _root: Control = $Root
@onready var _title: Label = %TitleLabel
@onready var _money_label: Label = %MoneyLabel
@onready var _stock_list: ItemList = %StockList
@onready var _inv_list: ItemList = %InvList
@onready var _buy_button: Button = %BuyButton
@onready var _sell_button: Button = %SellButton
@onready var _close_button: Button = %CloseButton
@onready var _steal_button: Button = %StealButton
@onready var _status: Label = %StatusLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.visible = false
	add_to_group(&"shop_ui")

	_buy_button.pressed.connect(_on_buy_pressed)
	_sell_button.pressed.connect(_on_sell_pressed)
	_close_button.pressed.connect(close)
	_steal_button.pressed.connect(_on_steal_pressed)
	_stock_list.item_selected.connect(func(i): _selected_stock_index = i; _update_status())
	_inv_list.item_selected.connect(func(i): _selected_inv_index = i; _update_status())

	EventBus.ui_modal_close_requested.connect(_on_modal_close)


func _on_modal_close() -> void:
	if _open:
		close()


func open(shop: Shop, actor: Node2D) -> void:
	_shop = shop
	_actor = actor
	if actor != null and actor.has_method("get_inventory"):
		_player_inventory = actor.get_inventory()
	_open = true
	_root.visible = true
	GameState.ui_modal_open = true
	_refresh()


func close() -> void:
	_open = false
	_root.visible = false
	GameState.ui_modal_open = false
	_shop = null


func _refresh() -> void:
	if _title != null and _shop != null:
		_title.text = _shop.shop_name
	_update_money()
	_refresh_stock()
	_refresh_inv()


func _update_money() -> void:
	if _money_label != null:
		_money_label.text = "Dinero: %.2f" % GameState.money


func _refresh_stock() -> void:
	_stock_list.clear()
	if _shop == null:
		return
	for entry: Dictionary in _shop.stock:
		var id: String = str(entry.get("item_id", ""))
		var price: float = float(entry.get("price", 0.0))
		var qty: int = int(entry.get("quantity", 0))
		var item: ItemData = ItemDatabase.get_item(id)
		var name: String = item.display_name if item != null else id
		_stock_list.add_item("%s x%d - %.2f" % [name, qty, price])
		_stock_list.set_item_metadata(_stock_list.item_count - 1, entry)


func _refresh_inv() -> void:
	_inv_list.clear()
	if _player_inventory == null:
		return
	for i: int in range(_player_inventory.max_slots):
		var stack: ItemStack = _player_inventory.get_slot(i)
		if stack == null:
			continue
		var item: ItemData = stack.get_item()
		var name: String = item.display_name if item != null else stack.item_id
		var sell_price: float = 0.0
		if item != null:
			sell_price = item.base_value * 0.5
		_inv_list.add_item("%s x%d (venta %.2f)" % [name, stack.quantity, sell_price])
		_inv_list.set_item_metadata(_inv_list.item_count - 1, i)


func _update_status() -> void:
	if _status == null:
		return
	_status.text = "Selecciona un artículo."


func _on_buy_pressed() -> void:
	if _shop == null or _player_inventory == null or _selected_stock_index < 0:
		return
	if _selected_stock_index >= _stock_list.item_count:
		return
	var entry: Variant = _stock_list.get_item_metadata(_selected_stock_index)
	if not entry is Dictionary:
		return
	var d: Dictionary = entry
	var id: String = str(d.get("item_id", ""))
	var price: float = float(d.get("price", 0.0))
	var bought_item: ItemData = ItemDatabase.get_item(id)
	var bought_name: String = bought_item.display_name if bought_item != null else id
	if not GameState.can_afford(price):
		EventBus.notification_pushed.emit("No tienes suficiente dinero.", &"warning")
		return
	# Check stock quantity.
	var qty: int = int(d.get("quantity", 0))
	if qty <= 0:
		EventBus.notification_pushed.emit("Sin stock.", &"warning")
		return
	var now: int = GameTime.get_elapsed_minutes()
	var leftover: int = _player_inventory.add_item(id, 1, now)
	if leftover > 0:
		EventBus.notification_pushed.emit("No cabe en el inventario.", &"warning")
		return
	# El cobro va por GameState para que HUD y multas compartan el mismo saldo;
	# si el cargo fallara, se deshace la entrega para no regalar el artículo.
	if not GameState.spend(price):
		_player_inventory.remove_item(id, 1)
		EventBus.notification_pushed.emit("No tienes suficiente dinero.", &"warning")
		return
	d["quantity"] = qty - 1
	EventBus.notification_pushed.emit("Comprado: %s" % bought_name, &"info")
	_refresh()


func _on_sell_pressed() -> void:
	if _player_inventory == null or _selected_inv_index < 0:
		return
	if _selected_inv_index >= _inv_list.item_count:
		return
	var slot_idx: Variant = _inv_list.get_item_metadata(_selected_inv_index)
	if not (slot_idx is int):
		return
	var idx: int = int(slot_idx)
	var stack: ItemStack = _player_inventory.get_slot(idx)
	if stack == null:
		return
	var item: ItemData = stack.get_item()
	if item == null:
		return
	var price: float = item.base_value * 0.5
	if _player_inventory.remove_at(idx, 1) == null:
		return
	GameState.earn(price)
	EventBus.notification_pushed.emit("Vendido: %s" % item.display_name, &"info")
	_refresh()


func _on_steal_pressed() -> void:
	if _shop == null or _player_inventory == null or _selected_stock_index < 0:
		return
	if _selected_stock_index >= _stock_list.item_count:
		return
	var entry: Variant = _stock_list.get_item_metadata(_selected_stock_index)
	if not entry is Dictionary:
		return
	var d: Dictionary = entry
	var id: String = str(d.get("item_id", ""))
	var stolen_item: ItemData = ItemDatabase.get_item(id)
	var stolen_name: String = stolen_item.display_name if stolen_item != null else id
	var qty: int = int(d.get("quantity", 0))
	if qty <= 0:
		EventBus.notification_pushed.emit("Sin stock.", &"warning")
		return
	var now: int = GameTime.get_elapsed_minutes()
	var leftover: int = _player_inventory.add_item(id, 1, now)
	if leftover > 0:
		EventBus.notification_pushed.emit("No cabe en el inventario.", &"warning")
		return
	d["quantity"] = qty - 1
	EventBus.notification_pushed.emit("Robado: %s" % stolen_name, &"warning")
	# El robo solo alerta a la policía si un NPC lo ve; sin testigos queda
	# impune y se avisa al jugador. El propio actor no cuenta como testigo.
	var crime_position: Vector2 = _shop.global_position
	var source_id: int = 0
	if _actor != null:
		crime_position = _actor.global_position
		source_id = _actor.get_instance_id()
	CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, crime_position, GameState.current_floor, source_id
	)
	_refresh()