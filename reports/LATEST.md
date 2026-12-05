# Última actualización: K1.7 COMPLETADO — PostProcess CanvasLayer; se pasa a K1.8

## K1.7: PostProcess CanvasLayer ✅

**Nuevos archivos:**
- `src/shaders/post_process.gdshader` — Shader post-proceso (viñeta, grano animado, color grading lift/gamma/gain, saturación, contraste, bloom umbralado)
- `src/scripts/systems/post_process.gd` — CanvasLayer (layer 10) con overlay full-screen y parámetros `@export`

**Parámetros expuestos (setters/getters con clamp):**
- **Viñeta:** strength 0.35, radius 0.75, smoothness 0.45
- **Grano (film grain):** strength 0.03, scale 1.0, animation_speed 8.0
- **Color grading:** lift/gamma/gain (Vector3 por canal), saturación 1.0, contraste 1.0
- **Bloom sutil:** threshold 0.85, intensity 0.15, radius 0.02

**Shader `post_process.gdshader`:**
- Viñeta suave con radio y suavidad configurables
- Grano animado via hash + TIME
- Color grading lift/gamma/gain + saturación + contraste
- Bloom umbralado (solo altas luces > threshold)

**Tests:** `tools/verify.ps1` **ALL PASS** (28 runners + smoke menú 300 frames).

---

## K1.4-V3-R12 FALLADO (documentado)

El *occlusion cutaway* estilo PZ no se logró tras 3 intentos. El shader no distingue fiablemente caras N/O vs S/E ni muros exteriores vs muebles. Tests pasan pero solo verifican flags lógicos. **Bloqueado.**

---

## PRÓXIMA TAREA: K1.8 — HUD nuevo (PUERTA V6)

**Objetivo:** HUD nuevo (MoodlePanel, HealthPanel, GameContextMenu, ActionProgress, Theme); el HUD de texto solo en F3.

**Validación visual V6 (cuando llegue):** 3–5 preguntas sí/no en `reports/LATEST.md`.