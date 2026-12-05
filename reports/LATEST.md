# Última actualización: K1.5 + K1.6 COMPLETADOS — Luz global + CharacterViewport 3D; se pasa a K1.7

## K1.5: LightGrid + DayNightCycle + PerceptionSystem conectados ✅

**Nuevos archivos:**
- `src/shaders/light_grid.gdshader` — Shader iluminación global (1px/tile, world space, blend_mix)
- `src/scripts/systems/light_renderer.gd` — Node2D overlay full-screen z=3900, gestiona LightGrid por planta

**Cambios:**
- **LightGrid** propagado por BFS cardinal en cada planta. Fuentes: farolas (0.9 intensidad, falloff 0.08), ventanas (0.5, falloff 0.1). Bloqueado por paredes/puertas cerradas vía EdgeGrid.
- **DayNightCycle** (CanvasModulate) = única luz ambiente. Gradiente 10 stops 00:00→24:00. `PerceptionSystem` lee luminancia real y ajusta `unseen_darkness` (día 0.10, noche 0.50).
- **PerceptionSystem** (overlay z=4000): cono FOV 105° + shadowcasting EdgeGrid + radio cercano 110px + memoria 2.5s hold / 1.8s fade / nivel 0.42.
- **Retirado** `AmbientGlow` (PointLight2D radial provisional, energía 0.4) del jugador. `Flashlight` (PointLight2D cono, toggle E) permanece.

**Tests:** `tools/verify.ps1` **ALL PASS** (26 runners + smoke menú 300 frames).

---

## K1.6: CharacterViewport — pipeline 3D→2D para jugador ✅

**Nuevos archivos:**
- `src/scripts/render/character_viewport.gd` — SubViewport con cámara ortográfica 30°/45°, renderiza modelo 3D (cápsula 1.75m) a textura 128×256. 8 direcciones, estados idle/walk/run vía AnimationPlayer + AnimationLibrary.
- `src/scripts/render/character_viewport_pool.gd` — Pool de viewports (Node, máx 16) para reutilizar entre jugador y NPCs. NPCs lejanos usan sprites pre-renderizados 8-dir (fallback LOD).

**Cambios:**
- **PlayerController** integra viewport: adquiere del pool en `_ready` (salvo headless), sincroniza estado animación (idle/walk/run) y dirección (8-dir) cada frame, actualiza textura del Sprite2D.
- **Retirado** sprite 2D estático 8-dir y `AmbientGlow` radial. `Flashlight` (cono, toggle E) permanece.
- TestWorld.tscn incluye ViewportPool node; test_world.gd lo crea en `_ready` (salvo headless).

**Tests:** `tools/verify.ps1` **ALL PASS** (27 runners + smoke menú 300 frames).

---

## K1.4-V3-R12 FALLADO (documentado)

El *occlusion cutaway* estilo PZ no se logró tras 3 intentos (silueta x-ray, shader dy<0, shader tile coords). El shader no distingue fiablemente caras N/O vs S/E ni muros exteriores vs muebles. Tests pasan pero solo verifican flags lógicos, no resultado visual. **Bloqueado — requiere rediseño (máscara CPU, segundo pass, o separar shaders).**

---

## PRÓXIMA TAREA: K1.7 — Post-proceso CanvasLayer (PUERTA V6)

**Objetivo:** Post-proceso en CanvasLayer con parámetros expuestos (viñeta, grano, color grading, bloom sutil).

**Validación visual V6 (cuando llegue):** 3–5 preguntas sí/no en `reports/LATEST.md`.