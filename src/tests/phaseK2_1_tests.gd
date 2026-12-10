extends Node
## Tests permanentes K2.1: economía centralizada, testigos y precios dinámicos.
## Se amplía por subtareas; cada comprobación falla si se rompe su mecanismo.

var _passes: int = 0
var _failures: int = 0


func _ready() -> void:
	_test_money_signal_and_rounding()
	_test_spend_rejects_invalid_or_insufficient()
	_test_spend_and_earn()
	await _test_shop_uses_central_money()
	await _test_hud_shows_money_and_wanted()
	_test_witness_rules()

	print("[TESTS K2.1] %d passed, %d failed" % [_passes, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		_passes += 1
	else:
		_failures += 1
		printerr("[FAIL] " + message)


func _approx(a: float, b: float, epsilon: float = 0.001) -> bool:
	return absf(a - b) <= epsilon


## El dinero redondea a céntimos y avisa una sola vez por cambio real.
func _test_money_signal_and_rounding() -> void:
	GameState.money = 10.0
	var events: Array = []
	var cb: Callable = func(amount: float, delta: float) -> void:
		events.append([amount, delta])
	GameState.money_changed.connect(cb)

	GameState.money = 12.345
	_check(events.size() == 1, "Un cambio de dinero emite money_changed una vez")
	_check(_approx(GameState.money, 12.35), "El dinero se redondea a céntimos (12.35)")
	_check(events.size() == 1 and _approx(float(events[0][0]), 12.35), "La señal trae el saldo nuevo")
	_check(events.size() == 1 and _approx(float(events[0][1]), 2.35), "La señal trae el delta del cambio")

	GameState.money = 12.35
	_check(events.size() == 1, "Reasignar el mismo saldo no emite otra señal")

	GameState.money_changed.disconnect(cb)
	GameState.money = 50.0


## Gastar sin saldo debe fallar sin tocar el dinero ni emitir señal.
func _test_spend_rejects_invalid_or_insufficient() -> void:
	GameState.money = 2.0
	var events: int = 0
	var cb: Callable = func(_amount: float, _delta: float) -> void:
		events += 1
	GameState.money_changed.connect(cb)

	_check(not GameState.spend(5.0), "No se puede gastar más de lo disponible")
	_check(_approx(GameState.money, 2.0), "Un gasto rechazado deja el saldo intacto")
	_check(events == 0, "Un gasto rechazado no emite señal")

	_check(not GameState.spend(-1.0), "Un gasto negativo se rechaza")
	_check(_approx(GameState.money, 2.0), "El gasto negativo no altera el saldo")

	GameState.money_changed.disconnect(cb)


func _test_spend_and_earn() -> void:
	GameState.money = 10.0
	_check(GameState.can_afford(10.0), "Hay saldo justo para el importe exacto")
	_check(GameState.spend(1.5), "Gastar un importe válido devuelve true")
	_check(_approx(GameState.money, 8.5), "El gasto descuenta el importe (8.5)")
	_check(GameState.earn(2.0), "Ingresar un importe válido devuelve true")
	_check(_approx(GameState.money, 10.5), "El ingreso suma el importe (10.5)")
	_check(not GameState.earn(0.0), "Ingresar cero se rechaza")
	_check(_approx(GameState.money, 10.5), "El ingreso cero no altera el saldo")
	GameState.money = 50.0


## La tienda real cobra/paga por GameState y no deja compras sin cobrar.
func _test_shop_uses_central_money() -> void:
	var ui_scene: PackedScene = load("res://scenes/ui/shop_ui.tscn") as PackedScene
	var player_scene: PackedScene = load("res://scenes/entities/player.tscn") as PackedScene
	_check(ui_scene != null and player_scene != null, "Escenas de tienda y jugador se cargan")
	if ui_scene == null or player_scene == null:
		return

	var ui: ShopUI = ui_scene.instantiate() as ShopUI
	add_child(ui)
	var player: PlayerController = player_scene.instantiate() as PlayerController
	add_child(player)
	var shop: Shop = Shop.new()
	shop.shop_name = "Tienda K2.1"
	shop.stock = [{"item_id": "water_bottle", "price": 0.6, "quantity": 2}]
	add_child(shop)
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.money = 10.0
	ui.open(shop, player)
	ui._selected_stock_index = 0
	var before: int = player.get_inventory().count_item("water_bottle")
	ui._on_buy_pressed()
	_check(_approx(GameState.money, 9.4), "Comprar descuenta el precio exacto (9.40)")
	_check(player.get_inventory().count_item("water_bottle") == before + 1, "Comprar entrega el artículo")
	_check(int(shop.stock[0].get("quantity", 0)) == 1, "Comprar rebaja el stock de la tienda")

	# Sin saldo: ni artículo ni stock ni dinero cambian.
	GameState.money = 0.05
	ui._selected_stock_index = 0
	ui._on_buy_pressed()
	_check(_approx(GameState.money, 0.05), "Comprar sin saldo no descuenta nada")
	_check(int(shop.stock[0].get("quantity", 0)) == 1, "Comprar sin saldo no rebaja el stock")
	_check(player.get_inventory().count_item("water_bottle") == before + 1, "Comprar sin saldo no entrega el artículo")

	# Vender devuelve el 50 % del valor base por GameState.
	ui._selected_inv_index = 0
	ui._on_sell_pressed()
	_check(_approx(GameState.money, 0.35), "Vender ingresa el 50 % del valor (0.35)")
	_check(player.get_inventory().count_item("water_bottle") == before, "Vender retira el artículo")

	ui.close()
	ui.queue_free()
	player.queue_free()
	shop.queue_free()
	GameState.money = 50.0
	await get_tree().process_frame


## El HUD muestra el dinero siempre y el nivel de búsqueda cuando hay delito.
func _test_hud_shows_money_and_wanted() -> void:
	GameState.money = 50.0
	var hud: HUD = HUD.new()
	add_child(hud)
	await get_tree().process_frame
	var money_label: Label = hud.get_node_or_null("StatusPanel/MoneyLabel") as Label
	var wanted_label: Label = hud.get_node_or_null("StatusPanel/WantedLabel") as Label
	_check(money_label != null, "El HUD crea el indicador de dinero")
	_check(wanted_label != null, "El HUD crea el indicador de búsqueda")
	_check(money_label != null and money_label.text.contains("50.00"), "El HUD muestra el saldo inicial")

	GameState.money = 12.5
	_check(money_label != null and money_label.text.contains("12.50"), "El HUD reacciona al cambio de dinero")

	CrimeManager.wanted_level = 2
	CrimeManager.wanted_changed.emit(2)
	_check(wanted_label != null and wanted_label.visible, "El HUD muestra la búsqueda al haber delito")
	_check(wanted_label != null and wanted_label.text.contains("★★"), "El HUD dibuja una marca por nivel")

	CrimeManager.wanted_level = 0
	CrimeManager.wanted_changed.emit(0)
	_check(wanted_label != null and not wanted_label.visible, "El HUD oculta la búsqueda sin delito")

	hud.queue_free()
	GameState.money = 50.0
	await get_tree().process_frame


## K2.1b: un delito solo sube la búsqueda si un NPC lo ve (distancia + LoS).
func _test_witness_rules() -> void:
	CrimeManager.wanted_level = 0
	CrimeManager.set_witness_line_of_sight(Callable())
	var witnessed: Array = []
	var unwitnessed: Array = []
	var on_witnessed: Callable = func(crime: String, count: int) -> void:
		witnessed.append([crime, count])
	var on_unwitnessed: Callable = func(crime: String) -> void:
		unwitnessed.append(crime)
	CrimeManager.crime_witnessed.connect(on_witnessed)
	CrimeManager.crime_unwitnessed.connect(on_unwitnessed)

	# 1. Sin nadie cerca: el delito no se denuncia.
	var reported: bool = CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, Vector2(1000.0, 1000.0)
	)
	_check(not reported, "Sin testigos el delito no se denuncia")
	_check(CrimeManager.get_wanted_level() == 0, "Sin testigos no sube la búsqueda")
	_check(unwitnessed.size() == 1 and witnessed.is_empty(), "Se emite crime_unwitnessed")
	_check(unwitnessed.size() == 1 and str(unwitnessed[0]) == "Robo", "El aviso de no visto nombra el delito")

	# 2. Un NPC cerca: hay testigo y sube la búsqueda.
	var npc: NPC = NPC.new()
	npc.npc_name = "Testigo"
	add_child(npc)
	npc.global_position = Vector2.ZERO
	CrimeManager.wanted_level = 0
	reported = CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, Vector2(50.0, 0.0)
	)
	_check(reported, "Un NPC cercano denuncia el delito")
	_check(CrimeManager.get_wanted_level() == 1, "Con testigo sube la búsqueda")
	_check(witnessed.size() == 1 and int(witnessed[0][1]) == 1, "Se cuenta un testigo")

	# 3. Fuera del radio: no cuenta aunque no haya muros.
	npc.global_position = Vector2(1000.0, 0.0)
	CrimeManager.wanted_level = 0
	reported = CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, Vector2.ZERO
	)
	_check(not reported, "Un NPC fuera del radio no es testigo")
	_check(CrimeManager.get_wanted_level() == 0, "Sin testigo en radio no sube la búsqueda")

	# 4. Dos NPCs cerca: se cuentan los dos.
	npc.global_position = Vector2(40.0, 0.0)
	var npc2: NPC = NPC.new()
	npc2.npc_name = "Testigo 2"
	add_child(npc2)
	npc2.global_position = Vector2(-40.0, 0.0)
	CrimeManager.wanted_level = 0
	reported = CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, Vector2.ZERO
	)
	_check(reported, "Dos NPCs cercanos denuncian el delito")
	_check(witnessed.size() == 2 and int(witnessed[1][1]) == 2, "Se cuentan dos testigos")

	# 5. Línea de visión bloqueada: el NPC está cerca pero no ve.
	CrimeManager.set_witness_line_of_sight(func(_from: Vector2, _to: Vector2, _floor: int) -> bool:
		return false)
	CrimeManager.wanted_level = 0
	reported = CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, Vector2.ZERO
	)
	_check(not reported, "Sin línea de visión el NPC no es testigo")
	_check(CrimeManager.get_wanted_level() == 0, "LoS bloqueada no sube la búsqueda")

	# 6. El proveedor recibe la planta del delito.
	var seen_floor: Array = [-1]
	CrimeManager.set_witness_line_of_sight(func(_from: Vector2, _to: Vector2, floor_index: int) -> bool:
		seen_floor[0] = floor_index
		return true)
	CrimeManager.wanted_level = 0
	CrimeManager.commit_crime(CrimeManager.CrimeType.THEFT, 1, Vector2.ZERO, 0)
	_check(int(seen_floor[0]) == 0, "El proveedor de LoS recibe la planta del delito")
	CrimeManager.set_witness_line_of_sight(Callable())

	# 7. El propio delincuente no cuenta como testigo.
	CrimeManager.wanted_level = 0
	reported = CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, Vector2.ZERO, 0, npc.get_instance_id()
	)
	_check(reported, "Otro NPC sigue siendo testigo al excluir al actor")
	_check(int(witnessed[witnessed.size() - 1][1]) == 1, "El actor excluido no se cuenta")
	npc2.global_position = Vector2(1000.0, 0.0)
	CrimeManager.wanted_level = 0
	reported = CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, Vector2.ZERO, 0, npc.get_instance_id()
	)
	_check(not reported, "Con solo el actor cerca no hay testigos")
	remove_child(npc)
	npc.queue_free()
	remove_child(npc2)
	npc2.queue_free()

	# 8. Un NPC en otra planta no ve el delito.
	var upper: FloorLevel = FloorLevel.new(1)
	add_child(upper)
	var npc_upper: NPC = NPC.new()
	npc_upper.npc_name = "Testigo de arriba"
	upper.add_child(npc_upper)
	npc_upper.global_position = Vector2.ZERO
	CrimeManager.wanted_level = 0
	reported = CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, Vector2.ZERO, 0
	)
	_check(not reported, "Un NPC de otra planta no ve el delito de la planta 0")
	reported = CrimeManager.commit_crime(
		CrimeManager.CrimeType.THEFT, 1, Vector2.ZERO, 1
	)
	_check(reported, "El NPC de la planta 1 sí ve un delito en la planta 1")
	_check(CrimeManager.get_wanted_level() == 1, "El delito visto en la planta 1 sube la búsqueda")
	upper.queue_free()
	CrimeManager.wanted_level = 0

	CrimeManager.crime_witnessed.disconnect(on_witnessed)
	CrimeManager.crime_unwitnessed.disconnect(on_unwitnessed)
	CrimeManager.set_witness_line_of_sight(Callable())
