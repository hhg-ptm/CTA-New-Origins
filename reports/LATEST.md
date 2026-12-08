# Última actualización: K1.5-D10 — LOD/fallback 8-dir de NPC

Fecha: 2026-12-08
HEAD previo: `a8f0467` (K1.5-D9)
Informe detallado: `reports/K1.5-D10-lod-npc/REPORT.md`

---

## Qué se corrigió en esta ejecución

- **LOD real por distancia**: los NPC cercanos usan su viewport 3D en vivo; al alejarse más
  de 680 px cambian a **sprites 8-dir pre-renderizados** y **devuelven el viewport al pool**.
  Al acercarse por debajo de 560 px recuperan el viewport y la animación (histéresis para
  evitar parpadeo).
- **Zancada en el fallback (D10b)**: el fallback guardaba una sola pose; ahora `walk`/`run`
  tienen **4 fotogramas por dirección** muestreados del ciclo real y se reproducen a la misma
  velocidad. Los NPC lejanos ya no se deslizan con una pierna fija.
- La pre-renderización ocurre una sola vez por NPC y de forma perezosa cuando ya está lejos,
  así no cuesta nada al arrancar ni gira al personaje delante del jugador.
- **Bug de base corregido**: `OS.has_feature("headless")` devuelve `false` en Godot 4.7.2 con
  `--headless`; se sustituyó por `DisplayServer.get_name() == "headless"` en 11 puntos. Los
  tests ya no crean SubViewports/overlays inútiles y desaparece el error de textura dummy.

## Evidencia de esta ejecución

- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- Sonda de LOD sobre la escena principal (`_npc_lod_probe.tscn`):
  - Inicio: `pool in_use=4` (jugador + 3 NPC).
  - Lejos: los 3 NPC con `fallback=true`, `live=false`, `tex=ImageTexture`, `pool in_use=1, available=3`.
  - Zancada: `walk_frames=4`, `npcs_animados=3/3`, `texturas=[4, 4, 4]` (la textura cambia al caminar).
  - Cerca de María: `fallback=false`, `live=true`, `tex=ViewportTexture`, `pool in_use=4`.
- Captura: `C:\Users\cerbe\AppData\Local\Temp\opencode\k15_lod_npc_near.png`.

## Validación visual (responder sí/no)

1. ¿Al alejarte de un NPC hasta que quede fuera de la vista y volver, reaparece caminando **dando pasos** (piernas alternando), sin deslizarse con una pierna fija?
2. ¿Al acercarte recupera la animación 3D (caminar/girar) sin un salto visible de tamaño o pose?
3. ¿De lejos se distinguen las 8 direcciones sin que el personaje cambie de tamaño ni se superponga con el escenario?
4. ¿La entrada/salida del radio de LOD no provoca tirones perceptibles?
5. ¿Las variantes se conservan de cerca y de lejos (María con bolso, policía con gorra y placa)?

## Cómo validar

1. Ejecutar `godot --path src res://scenes/main/main.tscn` (o F5).
2. Alejarse de María o Carlos hasta que salgan de pantalla y volver.
3. Repetir con el policía para comprobar gorra/placa en ambos modos.
4. Responder las 5 preguntas anteriores.

## Pendiente / no verificado

- **Diseño definitivo de personajes**: aplazado expresamente por el usuario.
- **Input físico real de teclado/ratón**: las sondas usan teleport/eventos sintéticos; el ratón
  real queda **no verificado**.
- El ocultado del sprite durante la primera pre-renderización (~1,2 s, 72 fotogramas) no se ha
  medido en todas las resoluciones/zooms (no verificado).

---

Cuando el usuario responda «sí» a las 5 preguntas, se cierra esta puerta y queda pendiente el
**diseño definitivo de personajes**, que el usuario aplazó.
