# Última actualización: K1.8 COMPLETADO — HUD nuevo; se pasa a K1.9

## K1.8: HUD nuevo (MoodlePanel, HealthPanel, GameContextMenu, ActionProgress, Theme) ✅

**Nuevos archivos:**
- `src/scripts/ui/hud.gd` — CanvasLayer principal que agrupa todos los componentes.
- `src/scripts/ui/hud_theme.gd` — Resource con colores, fuentes y estilos unificados.

**Componentes integrados (ya existían, ahora unificados):**
- **MoodlePanel**: Iconos de necesidades (hambre, sed, fatiga, temperatura, estrés, dolor) con visibilidad por umbrales.
- **HealthPanel**: Salud por partes del cuerpo con porcentaje, sangrado e infección.
- **GameContextMenu**: PopupMenu con clic derecho, acciones dinámicas por objetivo.
- **ActionProgress**: Barra de progreso para acciones temporizadas con cancelación.

**Nuevo:**
- **HUDTheme** (`src/scripts/ui/hud_theme.gd`): Resource con colores, fuentes y estilos unificados:
  - Colores por estado: ok/warn/danger (moodles), healthy/hurt/critical (salud).
  - Estilos de panel, progreso, menú contextual, barra de acción.
  - Fuentes, sombras, radios de esquina, márgenes.
- **HUD** (`src/scripts/ui/hud.gd`): CanvasLayer (layer 10) que instancia y gestiona todos los componentes.
  - Bindea al PlayerController, actualiza moodles/salud vía señales (`needs_changed`, `health_changed`).
  - Muestra menú contextual en clic derecho (`show_context_menu`).
  - Mueve barra de progreso de acciones (`start_action`, `cancel_action`).
  - HUD legacy de texto solo en F3 (`GameState.debug_mode`).

**Tests:** `tools/verify.ps1` **ALL PASS** (28 runners + smoke menú 300 frames).

---

## K1.4-V3-R12 FALLADO (documentado)

El *occlusion cutaway* estilo PZ no se logró tras 3 intentos. El shader no distingue fiablemente caras N/O vs S/E ni muros exteriores vs muebles. Tests pasan pero solo verifican flags lógicos. **Bloqueado.**

---

## PRÓXIMA TAREA: K1.9 — TimedAction en acciones reales (recoger, comer, equipar, abrir) y bloqueo de sprint por agotamiento.

**Objetivo:** Integrar ActionProgress en acciones reales (recoger item, comer, equipar, abrir puerta/ventana). Bloquear sprint si fatiga > 90. El HUD de texto legacy solo en F3.

**Validación visual (cuando llegue):** 3–5 preguntas sí/no en `reports/LATEST.md`.