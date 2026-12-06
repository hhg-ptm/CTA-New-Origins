# Última actualización: INFORME GLOBAL — K1.9 completado; pendiente validación V3

---

## INFORME GLOBAL: Estado del proyecto CTA: New Origins

**Resumen:** Sistema base completado (K1.3–K1.9), 129 archivos GDScript, ~14k líneas, tests ALL PASS. Arquitectura modular, sin deuda técnica grave. Listo para fase K2+ (simulación urbana).

### Lo que YA funciona (validado en tests y ejecución real):
- Isométrico 2:1 multi-planta (192px altura), EdgeGrid, RoomGrid, escaleras con blending visual
- CharacterViewport pool (3D→2D, 128×256, 8-dir, idle/walk/run, LOD fallback sprites)
- LightGrid BFS + DayNightCycle + PerceptionSystem (FOV cono + memoria PZ-style)
- PostProcess (vignette, grain, lift/gamma/gain, bloom)
- HUD completo (Moodle, Health, ContextMenu, ActionProgress, Theme unificado)
- Inventario anidado, peso/huecos, crafting, necesidades, salud por partes, equipo, skills
- Vehículos (jugador + IA), NPCs, shops, zonas restringidas, world items, props supervivencia
- Chunk streaming, 100+ items JSON, save manager skeleton

### Bloqueado / Pendiente conocido:
- **Occlusion cutaway estilo PZ (K1.4-V3-R12)**: No resuelto tras 3 intentos. Workaround: silueta x-ray (z=3999) funciona. No invertir más tiempo.
- **Legacy K1.3d**: Interruptor `KEY_7` preservado. Borrar solo tras aprobación V3.
- **LightGrid shader usa textura planta 1** (bug menor, revisar en K2).

---

## VALIDACIÓN V3 REQUERIDA (responder sí/no)

### K1.9 — TimedAction en acciones reales:
1. **Recoger items**: Al pulsar [E] sobre objeto en suelo, ¿aparece barra "Recogiendo..." y completa en ~1-3s según cantidad?
2. **Abrir/cerrar puerta**: Al pulsar [E] en puerta, ¿aparece "Abriendo puerta" (0.8s) / "Cerrando puerta" (0.6s) y cambia estado visual?
3. **Abrir/cerrar ventana**: Al pulsar [E] en ventana, ¿aparece "Abriendo ventana" (0.7s) / "Cerrando ventana" (0.5s)?
4. **Cortinas**: Al pulsar [C] en ventana, ¿aparece "Abriendo/Cerrando cortinas" (0.4s)?
5. **Comer/beber**: ¿Método `consume_item` existe en PlayerController y emite `item_consumed` al completar?
6. **Equipar/desequipar**: ¿Métodos `equip_item` / `unequip_item` existen y usan `EquipmentComponent`?
7. **Sprint bloqueado**: Con fatiga > 90 (moodle rojo), ¿pulsar Shift **no** entra en sprint y se queda caminando?
8. **HUD legacy**: Al pulsar F3, ¿solo entonces aparece texto debug arriba-izquierda?

### Decisiones de alcance:
9. **Limpieza legacy K1.3d**: ¿Aprobar borrado de `walls_layer`, colliders legacy, `KEY_7` toggle, arrays legacy en test_world tras V3? (sí/no)
10. **Scope K2**: ¿MVP (3 misiones, 2 facciones, policía básica, save/load) o completo (economía dinámica, rutinas NPC completas, tráfico, quests ramificados)? (MVP/completo)
11. **Estrategia arte**: ¿Kit Blender propio (tú modelas), assets CC0/kitbash adaptados, o contratar artista? (propio/CC0/contratar)

---

## INSTRUCCIONES PARA VALIDAR

1. Ejecutar: `godot --path src main.tscn` (o F5 en editor)
2. Probar items cerca del spawn (agua, pan, martillo, judías, pilas)
3. Probar puertas (casa sur, bar este) y ventanas (casa sur, bar sur, casa planta 1)
4. Subir fatiga > 90 (esperar o editar `NeedsComponent`) y probar Shift
5. Pulsar F3 para ver/ocultar HUD legacy
6. Responder 11 preguntas arriba con sí/no

---

## PRÓXIMA TAREA TRAS V3

**K2.1: CrimeManager + Economy** (delitos, testigos, dinero, precios dinámicos) + **Kit arte Blender en paralelo** (tiles, muros, tejados, personaje base, props esenciales).

Ver `docs/overhaul/STATE.md` para tabla módulos completa, plan limpieza legacy, placeholder vs final art, y propuesta kit Blender detallada.