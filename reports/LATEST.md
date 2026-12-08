# Última actualización: K1.5-D9 — menú contextual (D6) conectado

Fecha: 2026-12-08
HEAD previo: `c821788` (K1.5-D8b)
Informe detallado: `reports/K1.5-D9-context-menu/REPORT.md`

---

## Qué se corrigió en esta ejecución

- **D6 · menú contextual sin disparador**: ahora el **clic derecho** abre un menú sobre
  el objeto o NPC bajo el cursor, siempre dentro del alcance de interacción.
- **Ventanas**: dos acciones, abrir/cerrar ventana y abrir/cerrar cortinas. Elegir una
  ejecuta la misma lógica que `[E]`/`[C]`, con barra de progreso cuando corresponde.
- **NPC**: «Hablar con <nombre>» reutiliza su interacción y muestra el saludo.
- **Sin objetivos lejanos**: clic derecho en el vacío o sobre algo fuera de alcance
  (≤ 64 px interactables, ≤ 96 px NPC) no abre nada.
- Corregida la firma de `HUD._on_context_action_selected`: antes llamaba
  `interact(player, action)`, que la clase base no acepta; ahora usa
  `perform_context_action`.

## Evidencia de esta ejecución

- `phaseK1_5_test_runner`: **40 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- Sonda de integración sobre la escena principal (`_context_menu_probe.tscn`):
  - Ventana: `menu_visible=true items=2 texts=["Abrir ventana", "Cerrar cortinas"]`;
    tras elegir cortinas, `curtains false→true`.
  - NPC: `menu_visible=true texts=["Hablar con María"]`.
- Captura: `C:\Users\cerbe\AppData\Local\Temp\opencode\k15_D6_context_menu.png`.

## Validación visual (responder sí/no)

1. ¿Al hacer **clic derecho** sobre una ventana cercana aparece un menú con «Abrir/Cerrar
   ventana» y «Abrir/Cerrar cortinas»?
2. ¿Al hacer clic derecho sobre un NPC cercano aparece «Hablar con <nombre>» y al elegirlo
   se muestra su saludo?
3. ¿Elegir una acción del menú ejecuta lo mismo que `[E]`/`[C]`, con la barra de progreso
   cuando corresponde, y el menú se cierra?
4. ¿El clic derecho en el vacío o sobre un objeto fuera de alcance **no** abre ningún menú?
5. ¿El menú aparece junto al objeto/cursor sin bloquear el movimiento ni el resto del HUD?

## Cómo validar

1. Ejecutar `godot --path src res://scenes/main/main.tscn` (o F5).
2. Acercarse a la ventana de la casa (x≈5, y≈-1, planta 0) y hacer clic derecho sobre ella.
3. Elegir «Cerrar cortinas» y comprobar que la ventana se oscurece.
4. Acercarse a María o Carlos y hacer clic derecho sobre su cuerpo.
5. Hacer clic derecho lejos de todo y comprobar que no aparece nada.
6. Responder las 5 preguntas anteriores.

## Pendiente / no verificado

- **LOD/fallback 8-dir de NPC**: el fallback pre-renderizado existe pero no se activa por
  distancia; sigue pendiente.
- **Diseño definitivo de personajes**: aplazado expresamente por el usuario.
- **Input físico real de teclado/ratón**: la sonda usa eventos sintéticos; el ratón real
  queda **no verificado** en esta ejecución.

---

Cuando el usuario responda «sí» a las 5 preguntas, se cierra esta puerta y se pasa al
**LOD/fallback 8-dir** de NPC.
