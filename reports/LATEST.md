# Última actualización: K1.5-D8b — accesorios de personaje corregidos

Fecha: 2026-12-08
HEAD previo: `ec0b1ec` (K1.5-D8 modelo Blender y escaleras)
Informe detallado: `reports/K1.5-D8-personajes-blender/REPORT.md`

---

## Qué se corrigió en esta ejecución

- **Cajas extrañas en cabeza y torso**: los accesorios del modelo (gorra, visera, delantal, placa, bolso, correa) se mostraban todos por defecto, así que cada personaje parecía llevar placas rosadas pegadas. Ahora **nacen ocultos** y solo se activan para la variante que los pide: jugador y Carlos sin accesorios, María con bolso + correa, policía con gorra + visera + placa.
- **Accesorios rediseñados** en Blender 5.2.3: la gorra es una cúpula achatada con visera (antes una tapa plana), la placa es una pieza metálica fina, el bolso es cuero con correa y el delantal queda oculto. Se eliminó la banda frontal que sobresalía de la cara y se integraron ojos oscuros en la cabeza.
- **Variantes siguen diferenciadas**: María (camisa marrón + bolso), Carlos (verde, sin accesorios), policía (uniforme azul oscuro + gorra y placa), jugador (azul, sin accesorios).

## Evidencia de esta ejecución

- `phaseK1_5_test_runner`: **31 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- Sonda de variantes (`_npc_variants_probe.tscn`):
  - María visibles = `["BagStrap", "Bag"]`.
  - Carlos visibles = `[]`.
  - Policía visibles = `["Badge", "CapBrim", "Cap"]`.
  - Jugador visibles = `[]`; 10 materiales por instancia.
- Sonda de modelo (`_model_probe.tscn`): jerarquía sin `FaceBand`; nuevos materiales `CapCloth`, `Metal`, `Leather`, `ApronCloth`, `Eyes`; AABB pies en y=0, altura 1,72 m.
- Capturas: `C:\Users\cerbe\AppData\Local\Temp\opencode\k15b_blender_fixed.png` (escena general) y `...\k15b_lineup.png` (primer plano de los cuatro personajes).

## Validación visual (responder sí/no)

1. ¿Los personajes se ven como humanoides con cabeza, torso, brazos y piernas separados, y proporciones humanas (no cilindro, no piernas desproporcionadas)?
2. ¿Han desaparecido las cajas extrañas de la cabeza y el pecho (sin placas rosadas pegadas)?
3. ¿Se distingue a María (bolso), Carlos (civil) y el policía (gorra y placa) sin que parezcan accesorios rotos?
4. ¿Subir las escaleras sigue siendo una subida caminando, sin quedarse pillado ni con la animación congelada?
5. ¿El tamaño sigue siendo coherente con el mundo (≈1,5 baldosas de alto, sin gigantes)?

## Cómo validar

1. Ejecutar `godot --path src res://scenes/main/main.tscn` (o F5).
2. Esperar 10-15 s y acercarse con WASD a los NPC para verlos de cerca.
3. Subir la escalera de la casa (x≈2, y≈-2) y comprobar que no se bloquea.
4. Responder las 5 preguntas anteriores.

## Pendiente / no verificado

- **D6** (menú contextual) sigue abierto.
- **LOD/fallback 8-dir**: los NPC usan el viewport 3D en vivo; el fallback pre-renderizado existe pero no se activa por distancia.
- Input físico real de teclado/ratón: **no verificado** (solo sondas con `Input.action_*` y capturas automáticas).
- El informe global anterior queda en `reports/GLOBAL-2026-12-06.md`.

---

Cuando el usuario responda "sí" a las 5 preguntas, se cierra esta puerta y se pasa a **D6 (menú contextual)** y al **LOD/fallback 8-dir** de NPC.
