# Estado del overhaul visual

## Tarea actual

K1.4-V3-R7: tras probar R6, el usuario detectó dos fallos concretos: entrar directamente en el tercer escalón teletransportaba arriba y la caída desde la ventana superior seguía siendo instantánea. R7 convierte la rampa en una subida/bajada gradual con altura visual continua (sprite, luces y cámara) y raíles físicos que obligan a entrar por la base; la caída ahora se anima con gravedad, bloquea el control y cambia de planta al aterrizar en la misma posición de pantalla. Suite K1.4 **81/0** (incluye recorrido real con `Input.action_press`, entrada lateral sin teletransporte, altura progresiva y caída de más de 10 fotogramas), K1.3b **25/0** y `tools/verify.ps1` **VERIFY: ALL PASS**. Capturas inspeccionadas en `C:\Users\cerbe\AppData\Local\Temp\opencode\r8_*.png` (fuera del repo). V3 sigue pendiente de validación del usuario; no iniciar K1.5 antes de `OK V3`.

## Hecho y evidencia

- T0/K1.3a-ter: adaptador legacy, metadatos de aberturas, puerta este del bar, `DOOR_OPEN`, reinicio KEY_0 y test de teclado. Casa 6×5, N=10/W=10; bar 6×6, N=12/W=11; tejado de prueba 8×7, N=16/W=14. Oráculos y mutaciones en `reports/T0/`.
- K1.3b: fábricas/renderer de muros, modo legacy/aristas (7), planta 192 px, prueba de ordenación. Puerta V1 aprobada por el usuario. Evidencia histórica: `reports/K1.3b/REPORT.md`.
- K1.3c: EdgeGrid sincroniza puertas, ventanas y cortinas por cara; `EdgeCollisionLayer` reemplaza la colisión de TileMap solo en modo aristas; `EdgePathfinder` genera enlaces cardinales de AStar2D y reconstruye el bloque afectado; `FieldOfView` y `VisionComponent` consumen `blocks_sight`; E/C propagan el estado a la cuadrícula y renderer.
- Corrección posterior a K1.3c: `EdgeCollisionLayer` crea y actualiza colliders alineados también para puertas y ventanas; apertura desactiva únicamente el collider de su arista. En modo aristas se apagan los bloqueadores legacy desplazados; modo legacy los restaura.
- K1.3c: el usuario confirmó V2 con **4/4 sí**; colisión, puertas/ventanas, cortina y cambio de modo aceptados en su instalación.
- K1.3e en curso: `InteriorGenerator` escribe directamente particiones/puertas; `generate_chunks.py` rasteriza huellas y serializa caras canónicas; `ChunkStreamer` carga contribuciones por fuente identificada, actualiza el mundo activo y respeta el rectángulo protegido. Un test de integración fuerza superposición con una arista manual para comprobar que la descarga no la elimina.
- K1.3e aceptada: integración **14/0**, oráculo K1.3a-ter **53/0** y `tools/verify.ps1` **25 runners + smoke de 300 fotogramas, VERIFY: ALL PASS**. Publicada en fork `main` como `4efc179`.
- K1.4: RoomGrid propaga regiones a partir de aristas estructurales; abrir/cerrar puertas no fuerza recomputación. Tejado de casa/bar con zona interior validada por RoomGrid; cutaway aplicado a las piezas individuales WallsN/W; el nodo de tejado se separa de la visibilidad de interiores de planta superior. Suite específica **15/0**; ver `reports/K1.4/evidence/k14_test.txt`.
- K1.4-V3-R2: el primer solapamiento puede llegar antes de que el centro entre en la habitación. R2 mantiene seguimiento hasta que el centro cruza a exterior, y zonas de plantas inactivas no revierten el estado. Suite histórica **24/0**; mutación de salida prematura **23/1**. Informe en `reports/K1.4-V3-R2/REPORT.md`.
- K1.4-V3-R3: se sincroniza el caché del objetivo de fundido con el alfa efectivo cuando una planta restablece el tejado a blanco. Suite actual **32/0**, con transiciones físicas; mutación de reset **31/1**. Ver `reports/K1.4-V3-R3/REPORT.md` y `evidence/`. La ejecución general actual es **24/26** por las restricciones de escritura `user://` de P14/K1.3e; smoke del menú pasa.
- K1.4-V3-R4: el manager reevalúa las zonas interiores después de cambiar de planta; cada zona comprueba `overlaps_body()` para recuperar una entrada que no produjo señal. Suite K1.4 **34/0** y mutación del manager **33/1**. Requiere validación visual posterior a actualizar PR #5.
- K1.4-V3-R5: tejado una planta por encima de su suelo (y=-192) y `z_index` entre los muros de su planta y los de la siguiente (`floor_index*10+5`); las piezas de muro ya no duplican el z de su capa. `FloorManager` oculta plantas superiores solo si el edificio ocupado continúa en esa planta (`InteriorZone.is_occupied` + huella), deja intactas las casas vecinas y no toca el tejado al cambiar de planta. Modo aristas por defecto; legacy sigue en la tecla 7 como comparación. Suite K1.4 **46/0** (incluye altura de tejado y orden z), K1.3b **25/0**, K1.3a-ter **53/0** y `tools/verify.ps1` **ALL PASS**. Capturas inspeccionadas: exterior, planta baja, planta 1, interior del bar y legacy, en `C:\Users\cerbe\AppData\Local\Temp\opencode\r5_*.png` (no versionadas). Informe: `reports/K1.4-V3-R5/REPORT.md`.
- K1.4-V3-R6: el suelo de la planta 1 se separa en su propia banda de `z` (`floor_index * 1000`, suelo `-1`, contenido `+0`) para que los muros de 192 px de la planta baja no lo tapen. `StairsInteractable` pasa de `[E]` a rampa física: área que cubre tres celdas, seguimiento por solape en `_physics_process` y disparo al llegar al extremo con la posición global actual; `switch_player_to_floor` conserva la posición local. El cutaway se apaga fuera (`occupied == null`) y solo se activa en la planta activa del edificio ocupado. Suite K1.4 **67/0**, incluida una prueba de recorrido real con `Input.action_press` en ambos sentidos; `tools/verify.ps1` **ALL PASS**. Capturas `r6_outside`, `r6_inside_ground`, `r6_upstairs`, `r6_stairs_mid` y `r6_bar` inspeccionadas. Informe: `reports/K1.4-V3-R6/REPORT.md`.
- K1.4-V3-R7: `PlayerController` gana `set_visual_height_offset()` (mueve sprite, luces y cámara sin tocar la posición lógica) y una sombra anclada al plano que se encoge/atenúa con la altura. `StairsInteractable` aplica una altura proporcional al avance (`0..1`), dispara el cambio al 97 % del tramo, rechaza entradas laterales por encima del 35 % y crea raíles físicos laterales y un tope en la salida para que solo se entre por la base. `FloorManager` anima la caída con `fall_gravity_px=2400` (≈0,4 s por planta), bloquea el movimiento, desplaza la altura visual hasta el suelo y cambia de planta al aterrizar reiniciando el offset en el mismo fotograma. Suite K1.4 **81/0**, K1.3b **25/0**, `tools/verify.ps1` **ALL PASS**. Capturas `r8_ramp_mid` (h=-96), `r8_ramp_down_mid` (h=+96), `r8_fall_mid` (h=85,3, `falling=true`), `r8_inside_ground` y `r8_outside` inspeccionadas. Informe: `reports/K1.4-V3-R7/REPORT.md`.
- `tools/verify.ps1` tras K1.4: **26 runners + smoke de menú de 300 fotogramas, VERIFY: ALL PASS**; ver `reports/K1.4/evidence/verify.txt`.
- RoomGrid de ambas plantas tarda inicialmente **17,53 ms** y **0,46 ms**; al ampliar el mapa tras cambiar de chunk, la planta 0 tarda ~**31 ms** en esta ejecución headless. No es una medición en la PC/GPU del usuario ni una garantía de FPS.
- Captura renderizada Vulkan inspeccionada: no negra, RoomGrid ON y tejado presente; `src/.godot/k14_visual.png` (ignorada). El audio no inició por WASAPI y usó driver dummy.
- No se pudieron ejecutar los tests Python del pipeline: Windows bloqueó el alias `python.exe` de `WindowsApps`; se conserva como no verificado.
- Suite K1.3c actualizada: **66 aprobadas, 0 fallidas**, incluyendo `CharacterBody2D.test_move` contra pared, puerta y ventana cerradas/abiertas. `tools/verify.ps1`: **24 runners y smoke de menú de 300 fotogramas, todos aprobados**. Evidencias `reports/K1.3c/evidence/collision_test.txt` y `verify_collision_fix.txt`.
- Ejecución renderizada real con Godot 4.7.2 y Vulkan: mundo jugable listo en **1,21 s** en este entorno (GPU NVIDIA RTX 5070; no representa la máquina del usuario). Captura inspeccionada: modo aristas, HUD, casa y mundo visibles; no negra. PNG guardado fuera del repo en `work/capture_k13c_edge_mode.png` para no versionar binarios generados. La captura final no registra errores de motor o audio.

## Decisiones

- Preservar el interruptor 7 y la colisión legacy; V2 no autoriza borrar legacy.
- Las conexiones AStar son solo cardinales; cada cambio de estado en una arista recalcula enlaces que tocan el bloque 16×16 correspondiente. API `AStar2D.disconnect_points` comprobada en documentación oficial de Godot 4.x.
- Puertas, ventanas y cortinas guardan estados N/W separados para que dos aperturas que compartan celda no se pisen.
- La línea de visión usa tanto el bloqueo físico existente como el recorrido por `EdgeGrid.blocks_sight`; las ventanas dejan ver y las cortinas opacas bloquean.
- Los cuerpos de colisión nuevos usan aristas como segmentos estrechos por cara; los nodos de puerta/ventana mantienen sus bloqueadores dinámicos.

## Problemas conocidos

- Aún se aprecian juntas tenues entre materiales del suelo; no se diagnosticaron en esta tarea.
- Arte y paredes continúan como placeholder procedural, no arte final.
- No se midieron 60 FPS sostenidos ni el rendimiento en la GPU/RAM del usuario.
- El checkout R2 contiene punteros LFS en lugar de cinco PNG; las imágenes locales de otra copia coinciden con sus OID SHA-256. No stagear los PNG ni las importaciones generadas.
- El archivo viejo `reports/K1.3b_test_first.txt` permanece sin seguimiento; no forma parte de K1.3c.
- La captura visual automática muestra el mundo en ejecución y modo aristas; el usuario debe repetir V2 en su instalación y confirmar que no quedan puntos de paso indebido.

## Puertas y siguiente tarea

- **V1 aprobada por el usuario (`OK V1`).**
- **V1 y V2 aprobadas por el usuario** (V2: cuatro respuestas sí).
- V1 y V2 aceptadas por el usuario. PR #4 (R2) está fusionada; PR #5 (R3/R4) está abierta contra `hhg-ptm:main`, sin conflictos. Validación visual de R3: el usuario confirma que el tejado aún depende del cambio de planta y no se desvanece al reentrar por la ventana; visibilidad y alternancia funcionan. Probar V3 de nuevo con R4; no iniciar K1.5 hasta `OK V3`.
- Borrar cubos legacy solo después de aprobación explícita para K1.3d. K1.3d no está autorizada por V2.
- Después de V3: K1.5 V4, K1.6 V5, K1.7, K1.8 V6, K1.9 e informe global. No empezar backlog GTA sin aprobación posterior al informe global.

