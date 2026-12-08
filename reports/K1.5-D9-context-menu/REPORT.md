# K1.5-D9 — Menú contextual (D6) conectado al juego

Fecha: 2026-12-08
HEAD previo: `c821788` (K1.5-D8b, accesorios de personaje)
Defecto: **D6 · Menú contextual sin disparador** (`reports/auditoria-V3-K1.9/REPORT.md`).

## Diagnóstico

- `HUD.show_context_menu()` y `GameContextMenu` existían, pero **nadie los llamaba**.
- `_on_context_action_selected` invocaba `target.interact(player, action)`, una firma que
  `Interactable.interact(actor)` no acepta, así que las acciones con nombre fallaban.
- `PlayerController` no escuchaba ningún botón para abrir el menú.
- Los interactables no exponían una lista de acciones; solo el texto del prompt `[E] …`.

## Cambios

### `src/scripts/world/interactable.gd`
- `get_context_actions()`: acción principal derivada del prompt, sin prefijo de tecla.
- `perform_context_action(actor, action)`: la primera acción ejecuta `interact` y la
  segunda `interact_alt` (útil para ventanas).

### `src/scripts/world/window.gd`
- `get_context_actions()` devuelve dos acciones: abrir/cerrar ventana y cortinas.

### `src/scripts/entities/npc.gd`
- `get_context_actions()` devuelve «Hablar con <nombre>» y `perform_context_action`
  reutiliza `interact`.

### `src/scripts/ui/hud.gd`
- `_on_context_action_selected` usa `perform_context_action` cuando existe y mantiene
  `interact` como respaldo.

### `src/scripts/entities/player.gd`
- Clic derecho en `_unhandled_input`: convierte la posición del evento con
  `get_viewport().get_canvas_transform().affine_inverse()` (no usa el ratón actual).
- `_open_context_menu(world_pos)`: pide acciones al objetivo y muestra el `PopupMenu`
  del HUD.
- `get_context_target_at(world_pos)`:
  - Interactables: consulta física por punto en la capa 5 y respaldo por cercanía al
    ancla; exige ≤ 64 px del jugador.
  - NPC: distancia al segmento vertical pies→cabeza, ≤ 28 px del clic y ≤ 96 px del
    jugador.
  - Sin objetivo válido no se abre nada.

### Tests
- `src/tests/phaseK1_5_tests.gd`: nueva `_test_context_menu` con `DummyInteractable` y
  `MockHud`. Comprueba acciones, despacho principal/alternativo, ejecución desde el HUD,
  apertura sobre el objetivo bajo el cursor, menú vacío y objeto fuera de alcance.

## Evidencia de esta ejecución

- `phaseK1_5_test_runner`: **40 passed, 0 failed** (antes 31; +9 comprobaciones).
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- Sonda de integración `_context_menu_probe.tscn` (escena principal real):
  - `window=Window player_dist=40.0 menu_visible=true items=2 texts=["Abrir ventana", "Cerrar cortinas"]`
  - `curtains before=false after=true` tras elegir la segunda acción.
  - `npc=María menu_visible=true texts=["Hablar con María"]`.
- Captura del menú abierto sobre la ventana:
  `C:\Users\cerbe\AppData\Local\Temp\opencode\k15_D6_context_menu.png`.

## Cómo validar a mano

1. `godot --path src res://scenes/main/main.tscn` (o F5).
2. Acercarse a la ventana de la casa (x≈5, y≈-1 en planta 0) y hacer **clic derecho**
   sobre ella: debe aparecer el menú con dos acciones.
3. Elegir «Cerrar cortinas»: la ventana se oscurece y la barra de progreso aparece.
4. Acercarse a María o Carlos y hacer clic derecho sobre el cuerpo: «Hablar con …».
5. Hacer clic derecho lejos de todo: no debe aparecer el menú.

## Pendiente / no verificado

- **LOD/fallback 8-dir de NPC**: sigue pendiente.
- **Diseño definitivo de personajes**: aplazado por el usuario.
- **Input físico real de teclado/ratón**: la sonda usa eventos sintéticos; el ratón real
  no se ha probado en esta ejecución (no verificado).
