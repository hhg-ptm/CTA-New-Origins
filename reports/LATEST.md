# Última actualización: K1.5-D7b — escala y movimiento de personajes

Fecha: 2026-12-07
HEAD previo: `0d12901`
Informe detallado: `reports/K1.5-D7b-escala-movimiento/REPORT.md`

---

## Qué se corrigió

- **Personajes con volumen humano**: se mantiene el humanoide articulado
  (cabeza, pelo, torso, brazos y piernas) y ahora el `Sprite2D` lo dibuja a
  ~102 px de alto (antes ~120 px a escala 1.0), con los pies anclados al origen.
  Ya no se ve como un cilindro gigante.
- **Vecinos en movimiento**: María, Carlos y el policía patrullan por rutas
  exteriores y reproducen `walk`. En 9 s avanzaron 221, 187 y 563 px
  respectivamente y pasaron por 3 waypoints sin atascarse.
- **Sonda reproducible**: `src/tests/visual/_npc_probe.tscn` imprime posiciones,
  waypoint y animación cada 3 s; sirve para futuras regresiones.

## Evidencia de esta ejecución

- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- `phaseK1_5_test_runner`: **31/0** (incluye 2 comprobaciones nuevas de escala y
  anclaje de pies del sprite NPC).
- `res://scenes/main/main.tscn` en headless (`--quit-after 600`): **exit 0**, sin
  errores de script.
- Sonda en ejecución real (no headless):
  - Jugador: `scale=0.85`, `offset=(0,-59)`, textura 128×256; caja alfa 44×120
    → **102,0 px** de alto.
  - NPC: `scale=0.85`; caja alfa 68×118 → **100,3 px** de alto.
  - Los tres NPC: `anim=walk`, `vp=ok`, waypoint 1→2→3 en 3/6/9 s.
- Captura: `C:\Users\cerbe\AppData\Local\Temp\opencode\k15b_npc_scale.png`
  (jugador azul, María granate, Carlos verde y policía azul oscuro en la calle).

## Validación visual (responder sí/no)

1. ¿Los personajes se ven como humanoides completos (cabeza, torso, brazos y
   piernas) y no como un cilindro?
2. ¿El tamaño es coherente con el mundo (≈1,5 baldosas de alto, sin gigantes)?
3. ¿Se aprecia que María, Carlos y el policía caminan y cambian de posición?
4. ¿La animación de brazos y piernas al caminar se ve natural a simple vista?

## Cómo validar

1. Ejecutar `godot --path src res://scenes/main/main.tscn` (o F5 en el editor).
2. El jugador aparece en la calle junto a la plaza; esperar 10–15 s sin tocar
   nada para ver pasar a los tres NPC.
3. Acercarse con WASD y observar tamaño, ropa y animación.
4. Responder las 4 preguntas anteriores.

## Pendiente / no verificado

- **D6** (menú contextual sin disparador) sigue abierto.
- El **fallback 8-dir/LOD** de NPC existe pero no se activa: los NPC usan el
  viewport 3D en vivo. Falta probarlo con muchos NPC.
- No se ha probado input real de teclado/ratón en esta ejecución (solo capturas,
  sonda y llamadas directas).
- El informe global anterior queda en `reports/GLOBAL-2026-12-06.md`.
