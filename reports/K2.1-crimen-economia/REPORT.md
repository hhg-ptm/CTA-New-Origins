# K2.1 — Crimen, testigos y economía

Fecha de inicio: 2026-12-10
HEAD de partida: `64509cc` (cierre de K1.5-D14)
Estado: en curso. K2.1a implementado; K2.1b–d pendientes.

## Alcance

Delitos, testigos, dinero y precios dinámicos, conectados a la escena principal
y comprobables con tests que fallan si se rompe el mecanismo.

| Subtarea | Estado | Commit |
|---|---|---|
| K2.1a — Dinero centralizado + HUD | implementado | pendiente |
| K2.1b — Testigos y denuncia | pendiente | — |
| K2.1c — Precios dinámicos | pendiente | — |
| K2.1d — Integración visible | pendiente | — |

---

## K2.1a — Dinero centralizado + HUD

### Objetivo

Una sola fuente de dinero (`GameState`) con señal de cambio, para que tienda,
multas, HUD y policía no descuadren el saldo. Indicador visible de dinero y de
nivel de búsqueda en el HUD.

### Cambios

| Archivo | Cambio |
|---|---|
| `src/scripts/autoload/game_state.gd` | `_money` con setter que redondea a céntimos y emite `money_changed(amount, delta)`; `can_afford()`, `spend()`, `earn()` (rechazan importes inválidos o sin saldo). |
| `src/scripts/ui/shop_ui.gd` | Comprar cobra con `GameState.spend()` (y deshace la entrega si el cargo fallara); vender ingresa con `earn()`. Notificaciones con nombre visible del artículo. |
| `src/scripts/autoload/crime_manager.gd` | `pay_fine()` cobra con `spend()`. |
| `src/scripts/entities/police_npc.gd` | El arresto cobra `min(multa, saldo)` con `spend()`; nunca deja saldo negativo. |
| `src/scripts/ui/hud.gd` | Panel de estado arriba-centro (bajo los avisos): `Dinero` siempre y `Buscado: ★…` cuando hay delito; contorno para legibilidad. |
| `src/tests/phaseK2_1_tests.gd` + runner | 33 comprobaciones de saldo, redondeo, rechazos, compra/venta real y HUD. |
| `tools/verify.ps1` | Añadido `phaseK2_1_test_runner`. |

### Evidencia de esta ejecución

```
phaseK2_1_test_runner : [TESTS K2.1] 33 passed, 0 failed
phase11_test_runner   : 9/0
phase12_test_runner   : 11/0
phaseK1_5_test_runner : 44/0
tools/verify.ps1      : VERIFY: ALL PASS (28 runners + smoke)
```

Mutación: quitar la comprobación de saldo en `spend()` produjo **30/3** (fallan
«no se puede gastar más de lo disponible», «comprar sin saldo no descuenta
nada» y «…no rebaja el stock»). Restaurado.

Sonda visual `_economy_probe.tscn` en la escena principal:

```
inicio | money=50.00 | HUD='Dinero: 50.00' | wanted=0 visible=false
status | money=12.50 | HUD='Dinero: 12.50' | wanted=3 HUD='Buscado: ★★★' visible=true
compra: dinero 12.50 -> 11.70 | stock[1] 6 -> 5 | HUD='Dinero: 11.70'
```

Capturas (`user://`): `economy_hud_default.png`, `economy_hud_status.png`,
`economy_shop_after_buy.png`. Se ve el panel bajo los avisos, sin tapar salud ni
moodles, y la tienda con su propio saldo actualizado.

### No verificado

- El HUD se comprueba con teletransporte/sonda; no con una partida caminando.
- Las multas de policía se validan por tests headless, no persiguiendo en juego.
