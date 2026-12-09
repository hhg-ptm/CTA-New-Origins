# K1.5-D11 — Oclusión total del edificio

> **SUPERADO por K1.5-D12** (`reports/K1.5-D12-cutaway/REPORT.md`). Este enfoque
> (la casa desaparece entera) fue rechazado por el usuario: «se tiene que ver
> donde estaba la casa». Se conserva como registro histórico.

Fecha: 2026-12-09
HEAD previo: `1df0282` (primera versión con agujero de pantalla, rechazada)
Defecto que cierra: al pasar por detrás de una casa o del bar, el edificio tapaba
al jugador. Se pide que el edificio desaparezca **entero** (incluido su interior)
y que se vea lo que el jugador vería, sin fundidos parciales.

## Decisiones del usuario que gobiernan el diseño

- Se rechaza el agujero suave en pantalla: «la casa debe desaparecer, no debe
  desvanecerse parte de ella».
- Se elige explícitamente **«Casa entera y también su interior»**: desaparecen
  muros, tejado, suelo interior, mobiliario y puertas/ventanas.
- El cambio debe ser instantáneo (sin fundido) y no introducir coste por frame.

## Solución

La ocultación se hace por **huella de celda** (no por pantalla) y es total:

- `src/shaders/wall_cutaway.gdshader`: uniforms `occlusion_mask_enabled`,
  `occlusion_visible`, `occlusion_mask_min/max/origin`, `occlusion_mask_half_w/h`.
  El bloque de `fragment()` pone `alpha = 0` cuando el píxel (o la base de la
  pieza de muro) cae dentro de la huella. Sin degradado.
- `src/shaders/ground_macro.gdshader`: misma máscara para el suelo de plantas
  superiores.
- `src/scripts/world/floor_level.gd`:
  - `set_occlusion_mask(enabled, footprint)` activa/desactiva la máscara y
    restaura el estado anterior antes de aplicar uno nuevo.
  - `_apply_occlusion_params()` fija los uniforms de los tres materiales (muro,
    tejado, suelo). Para la planta baja, el suelo **no** se enmascara: se
    sustituye por la calle.
  - `_fill_occlusion_ground()` / `_restore_occlusion_ground()`: en la planta
    baja, cada celda de la huella se reemplaza temporalmente por el material de
    una celda contigua fuera de la huella (norte, oeste, este, sur). Así el
    edificio desaparece y se ve la calle, no un hueco negro. Al terminar se
    restauran las celdas originales.
  - `_apply_occlusion_content_alpha(0.0)`: oculta mobiliario, puertas y ventanas
    cuya base cae en la huella, guardando el alfa original para restaurarlo.
- `src/scripts/world/floor_manager.gd`: al detectar una zona oclusora, aplica la
  máscara a todas las plantas del edificio (`level.floor_index >=
  occluding.floor_index`). La firma de estado ya existente evita recalcular en
  cada frame.
- Sin fundido: la ocultación es inmediata al entrar/salir del estado.

## Causa raíz del fallo de la primera versión con máscara

La primera máscara ocultaba una huella **desplazada una celda en X**. En Godot,
`TileMapLayer.map_to_local(Vector2i(0, 0))` devuelve `(HALF_W, HALF_H)` (es
decir, `(64, 32)` en este proyecto), no `(0, 0)`. El shader restaba un origen
calculado con `to_global(Vector2.ZERO)`, sin ese desfase; al convertir píxel a
celda, todo caía en `celda + (1, 0)`. Por eso quedaban restos: una banda de suelo
marrón y el alero rojo del bar. La corrección es usar
`layer.to_global(layer.map_to_local(Vector2i.ZERO))` como origen. El tejado
además amplía la huella una celda para cubrir el vuelo de la textura.

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **133 passed, 0 failed**.
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- 28 runners ejecutados: **0 `SCRIPT ERROR`**.
- Sonda `_occlusion_probe.tscn` (escena principal real, ventana 1280×720):

```
front        cell=(3, 0)    mask(wall=false/1.0 roof=false/1.0 upper_ground=false/1.0)
behind_north cell=(3, -6)   mask(wall=true/0.0  roof=true/0.0  upper_ground=true/0.0)
behind_west  cell=(-1, -3)  mask(wall=true/0.0  roof=true/0.0  upper_ground=true/0.0)
behind_ne    cell=(8, -6)   mask(wall=false/1.0 roof=false/1.0 upper_ground=false/1.0)
bar_behind   cell=(-11, -8) mask(wall=true/0.0  roof=true/0.0  upper_ground=true/0.0)
inside       cell=(3, -3)   occ=true, mask(wall=false/1.0 roof=false/1.0 upper_ground=false/1.0)
```

- Rendimiento medido en la sonda (2 s por posición): `front = 39–47 FPS`,
  `behind_north = 42–51 FPS`. La ocultación no baja los FPS en este entorno; el
  tirón del usuario no se reproduce aquí.

- Capturas revisadas:
  - `occlusion_behind_north.png`: casa desaparecida por completo; sin muros,
    tejado, suelo de madera ni muebles; el jugador se ve sobre la calle.
  - `occlusion_bar_behind.png`: bar desaparecido; se ve la calle. La banda
    oscura es el asfalto, no un hueco.
  - `occlusion_front.png` y `occlusion_inside.png`: sin ocultación; cutaway
    interior intacto.
  - `occlusion_behind_ne.png`: sin ocultación desde el este.

## Pendiente / no verificado

- **Diseño definitivo de personajes**: aplazado por el usuario.
- **Input físico real de teclado/ratón**: no verificado (sondas sintéticas).
- **Sensación de lag caminando en tiempo real**: no reproducida en la sonda;
  requiere la prueba del usuario.
- **Material del relleno en la planta baja**: se toma de la calle contigua; en
  la esquina que solapa con hierba puede mostrar acera. Detalle menor.
