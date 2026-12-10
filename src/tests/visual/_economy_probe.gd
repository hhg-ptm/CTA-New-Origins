extends Node2D
## Sonda visual K2.1a: comprueba en la escena principal que el HUD muestra el
## dinero y la búsqueda, y que comprar en la tienda descuenta por GameState.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")

var _world: Node
var _player: PlayerController
var _floor_zero: FloorLevel
var _hud: HUD
var _shop_ui: ShopUI


func _ready() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child(main)
	_world = main.get_node_or_null("TestWorld")
	if _world == null:
		push_error("[EconomyProbe] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(900):
		if _world.has_method("get_player") and _world.get_player() != null:
			break
		await get_tree().process_frame
	_player = _world.get_player() as PlayerController
	_floor_zero = _world.get("_floor_0") as FloorLevel
	_hud = _world.get_node_or_null("HUD") as HUD
	_shop_ui = main.get_node_or_null("ShopUI") as ShopUI
	if _player == null or _floor_zero == null or _hud == null or _shop_ui == null:
		push_error("[EconomyProbe] falta jugador, planta, HUD o tienda")
		get_tree().quit(1)
		return

	_player.set_physics_process(false)
	GameState.money = 50.0
	CrimeManager.wanted_level = 0
	CrimeManager.wanted_changed.emit(0)
	await get_tree().create_timer(0.6).timeout
	_report("inicio")
	_shot("economy_hud_default")

	GameState.money = 12.5
	CrimeManager.wanted_level = 3
	CrimeManager.wanted_changed.emit(3)
	await get_tree().create_timer(0.3).timeout
	_report("status")
	_shot("economy_hud_status")

	CrimeManager.wanted_level = 0
	CrimeManager.wanted_changed.emit(0)
	var shop: Shop = null
	for child: Node in _floor_zero.y_sort_root.get_children():
		if child is Shop:
			shop = child as Shop
			break
	if shop == null:
		push_error("[EconomyProbe] no se encontró la tienda del mundo")
		get_tree().quit(1)
		return
	GameState.money = 12.5
	_shop_ui.open(shop, _player)
	_shop_ui._selected_stock_index = 1
	var before: float = GameState.money
	var before_qty: int = int(shop.stock[1].get("quantity", 0))
	_shop_ui._on_buy_pressed()
	await get_tree().create_timer(0.35).timeout
	print("[EconomyProbe] compra: dinero %.2f -> %.2f | stock[1] %d -> %d | HUD='%s'" % [
		before, GameState.money, before_qty, int(shop.stock[1].get("quantity", 0)),
		_hud.get_node("StatusPanel/MoneyLabel").text,
	])
	_shot("economy_shop_after_buy")
	_shop_ui.close()
	get_tree().quit()


func _report(label: String) -> void:
	print("[EconomyProbe] %s | money=%.2f | HUD='%s' | wanted=%d HUD='%s' visible=%s" % [
		label, GameState.money,
		_hud.get_node("StatusPanel/MoneyLabel").text,
		CrimeManager.get_wanted_level(),
		_hud.get_node("StatusPanel/WantedLabel").text,
		str(_hud.get_node("StatusPanel/WantedLabel").visible),
	])


func _shot(name: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("user://%s.png" % name)
