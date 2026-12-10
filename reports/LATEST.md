# Última actualización: K2.1a — Dinero centralizado + HUD

Fecha: 2026-12-10
HEAD: `64509cc` (cierre K1.5-D14) + K2.1a sin commitear
Informe: `reports/K2.1-crimen-economia/REPORT.md`

---

## Qué se está haciendo

**K2.1 — Crimen, testigos y economía**, en 4 subtareas:
K2.1a dinero + HUD (hecha) → K2.1b testigos → K2.1c precios dinámicos →
K2.1d integración visible.

## Qué cambió en K2.1a

- `GameState` es la única fuente de dinero: redondeo a céntimos y señal
  `money_changed`. `spend()`/`earn()` rechazan importes inválidos o sin saldo.
- Tienda, multa y arresto usan esa vía; una compra sin saldo no entrega el
  artículo ni rebaja el stock.
- HUD: panel arriba-centro (bajo los avisos) con **Dinero** siempre y
  **Buscado: ★★★** cuando hay delito. No tapa salud ni moodles.
- 33 tests nuevos y runner añadido a `verify.ps1`.

## Evidencia de esta ejecución

- `phaseK2_1_test_runner`: **33 passed, 0 failed**.
- `phase11` 9/0, `phase12` 11/0, `phaseK1_5` 44/0.
- `tools/verify.ps1`: **VERIFY: ALL PASS** (28 runners + smoke).
- Mutación de `spend()`: **30/3** con los 3 FAIL esperados.
- Sonda en la escena principal: HUD 50.00 → 12.50 + ★★★; compra de pan
  12.50 → 11.70 y stock 6 → 5. Capturas: `economy_hud_default.png`,
  `economy_hud_status.png`, `economy_shop_after_buy.png` (`user://`).

## Cómo verlo

1. Abrir el proyecto y F5 (Nueva partida).
2. Arriba-centro se ve `Dinero: 50.00`.
3. Acercarse a la tienda, comprar o vender: el saldo del HUD y el de la tienda
   cambian a la vez.
4. Provocar un delito (p. ej. «Robar» en la tienda): aparece `Buscado: ★`.

## Siguiente

K2.1b — testigos: el delito solo sube la búsqueda si un NPC lo ve (distancia +
línea de visión); sin testigos queda sin denunciar. Sin gate de usuario todavía;
seguiré con esta subtarea salvo indicación contraria.

## Pendiente / no verificado

- HUD y tienda comprobados por sonda/teletransporte, no caminando.
- Persecución y arresto reales en juego (solo tests headless).
