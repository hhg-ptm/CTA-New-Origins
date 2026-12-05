# Última actualización: K1.5 COMPLETADO — Luz global + día/noche + visión; se pasa a K1.6

## K1.5: LightGrid + DayNightCycle + PerceptionSystem conectados ✅

**Nuevos archivos:**
- `src/shaders/light_grid.gdshader` — Shader de iluminación global (1px/tile, world space, blend_mix)
- `src/scripts/systems/light_renderer.gd` — Node2D overlay full-screen z=3900, gestiona LightGrid por planta

**Cambios:**
- **LightGrid** propagado por BFS cardinal en cada planta. Fuentes: farolas (intensidad 0.9, falloff 0.08), ventanas (0.5, falloff 0.1). Bloqueado por paredes/puertas cerradas vía EdgeGrid.
- **DayNightCycle** (CanvasModulate) = única luz ambiente. Gradiente 10 stops 00:00→24:00. `PerceptionSystem` lee su luminancia real y ajusta `unseen_darkness` (día 0.10, noche 0.50).
- **PerceptionSystem** (overlay z=4000): cono FOV 105° + shadowcasting EdgeGrid + radio cercano 110px + memoria 2.5s hold / 1.8s fade / nivel 0.42.
- **Retirado** `AmbientGlow` (PointLight2D radial provisional, energía 0.4) del jugador. `Flashlight` (PointLight2D cono, toggle E) permanece.

**Tests:** `tools/verify.ps1` **ALL PASS** (26 runners + smoke menú 300 frames).

---

## K1.4-V3-R12 FALLADO (documentado)

El *occlusion cutaway* estilo PZ no se logró tras 3 intentos (silueta x-ray, shader dy<0, shader tile coords). El shader no distingue fiablemente caras N/O vs S/E ni muros exteriores vs muebles. Tests pasan pero solo verifican flags lógicos, no resultado visual. **Bloqueado — requiere rediseño (máscara CPU, segundo pass, o separar shaders).**

---

## PRÓXIMA TAREA: K1.6 — CharacterViewport (PUERTA V5)

**Objetivo:** Jugador con modelo 3D provisional en SubViewport (cámara ortográfica 30°/45°) mostrado via Sprite2D (CharacterViewport). Pipeline real: 8 direcciones, animaciones idle/walk/run, pool limitado + suplentes pre-render 8 dir para NPCs lejanos.

**Validación visual V5 (cuando llegue):** 3–5 preguntas sí/no en `reports/LATEST.md`.