# Última actualización: K1.4-V3-R12 FALLADO — occlusion cutaway no funciona; se pasa a K1.5

**K1.4-V3-R12 NO SUPERADO.** El occlusion cutaway estilo PZ (funde paredes traseras y tejado al pasar detrás) no se ha logrado implementar correctamente tras 3 intentos:

1. **Silueta x-ray** (commits `589a7aa`, `b3d9e33`): Sprite copia a z=3999. No se veía por Y-sort del jugador.
2. **Occlusion cutaway v1** (`0aee562`): Shader con `dy < -threshold`. Fundía toda la casa, no solo caras N/O.
3. **Occlusion cutaway v2** (`dad0003`): Shader detecta caras por tile coords (`tile.y==min_y`, `tile.x==min_x`). Fundía planta baja completa (fachada incluida) según aim del personaje.

**Causa:** El shader no puede distinguir fiablemente "cara norte del edificio" vs "cara sur" ni "muro exterior" vs "mueble interior" solo con coordenadas de tile por píxel. El cutaway interior (jugador DENTRO) y occlusion cutaway (jugador FUERA detrás) comparten shader y radio, y sus condiciones entran en conflicto.

**Tests:** `tools/verify.ps1` ALL PASS (129/0 K1.4) pero **solo verifican flags lógicos**, no el resultado visual real. La captura del usuario confirma el fallo visual.

**Decisión del usuario:** Documentar el fallo y continuar con **K1.5** (LightGrid + DayNightCanvas + FieldOfView).

---

## PRÓXIMA TAREA: K1.5 — LightGrid + DayNightCanvas + FieldOfView (PUERTA V4)

**Objetivo:** Conectar iluminación y visión al render real:
- `LightGrid`: BFS por tile en 3D → textura 1px/tile → composición shader
- `DayNightCanvas`: `CanvasModulate` + ciclo día/noche sincronizado con `GameTime`
- `FieldOfView`: Shadowcasting simétrico sobre aristas (EdgeGrid.blocks_sight), cono frontal + radio periférico
- Retirar `PointLight2D` con degradado radial (luz provisional)
- Interiores oscuros sin luz artificial

**Validación visual V4 (cuando llegue):** 3–5 preguntas sí/no en `reports/LATEST.md` tras implementación.