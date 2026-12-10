# Última actualización: K2.1b — Testigos y denuncia

Fecha: 2026-12-10
HEAD: `ba18eb3` (K2.1a) + K2.1b sin commitear
Informe: `reports/K2.1-crimen-economia/REPORT.md`

---

## Qué se está haciendo

**K2.1 — Crimen, testigos y economía**: K2.1a dinero + HUD (hecha) →
**K2.1b testigos (hecha)** → K2.1c precios dinámicos → K2.1d integración.

## Qué cambió en K2.1b

- Un delito ya no alerta siempre: `CrimeManager.commit_crime()` busca NPCs del
  grupo `npc` en la misma planta, dentro de 320 px y con línea de visión real
  contra `EdgeGrid`.
- Sin testigos: aviso «Nadie te ha visto.» y la búsqueda no sube. Con testigo:
  sube la búsqueda y se avisa cuántos vieron el delito.
- El robo de tienda usa esta vía; el propio jugador no cuenta como testigo.
- `VisionComponent.line_of_sight()` es estático y reutilizable; el mundo instala
  el proveedor de LoS con las celdas de cada planta.
- 20 tests nuevos (53 en total).

## Evidencia de esta ejecución

- `phaseK2_1_test_runner`: **53 passed, 0 failed**.
- Mutación (denunciar siempre): **40/13** con los FAIL esperados.
- Sonda en escena principal: testigo cerca → `wanted=1`, HUD `Buscado: ★`;
  testigo lejos → `wanted=0`, HUD sin búsqueda. Avisos «Un testigo te ha visto
  (1).» / «Nadie te ha visto.».
- Capturas: `witness_reported.png`, `witness_unseen.png` (`user://`).

## Cómo verlo

1. F5 (Nueva partida).
2. Acercarse a la tienda y pulsar «Robar» cuando un NPC esté cerca: aparece
   `Buscado: ★`.
3. Repetir cuando no haya nadie cerca: «Nadie te ha visto.» y sin estrella.

## Siguiente

K2.1c — precios dinámicos: el precio sube al agotarse el stock y baja al
reponerse, visible en la tienda. Sin gate de usuario todavía.

## Límites conocidos

- Solo el robo usa testigos; las zonas restringidas siguen como alarma directa.
- Sin cono de orientación del NPC (distancia + línea de visión).
- Probado con teletransporte en sonda, no caminando.
