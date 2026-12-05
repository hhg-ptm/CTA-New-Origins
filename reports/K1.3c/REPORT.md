# K1.3c — Colisión, navegación y visión por aristas

Fecha: 2026-12-01. Godot 4.7.2 estable.

## Criterios

La fase conecta al mundo principal colisión fina, rutas sin diagonales basadas en EdgeGrid, visión por arista y estados E/C en puertas, ventanas y cortinas. El modo `legacy` permanece disponible. Cada estado de una apertura debe actualizar colisión/ruta/visión según corresponda y superar pruebas de mutación.

## Cambios realizados

- `EdgeGrid` emite `edge_changed`; las puertas, ventanas y cortinas notifican el estado con la celda, cara N/W y planta asignadas por el adaptador.
- Las ventanas cerradas bloquean el paso y dejan ver. Abrirlas permite el paso. Las cortinas bloquean la vista sin cerrar el paso. Los bits de estado N/W son independientes.
- `EdgeCollisionLayer` crea cuerpos finos en los bordes N/W. La tecla 7 desactiva colisión de casillas legacy y activa esas aristas; al volver, restaura TileMap. Solo la planta activa tiene estos cuerpos habilitados.
- Corrección tras el reporte del usuario: las aberturas ya no se quedan sin collider fino. Puertas y ventanas usan cuerpos centrados en su arista, sincronizados con `EdgeGrid`; al abrir se deshabilita el collider de esa arista y al cerrar se reactiva. Los bloqueadores legacy de esos nodos se desactivan solo en modo aristas y vuelven con legacy.
- `EdgePathfinder` genera grafo AStar2D cardinal a partir de `is_blocked`. No incluye diagonales. Al cambiar una arista, desconecta y reconstruye los enlaces que tocan su bloque 16×16, incluidos los enlaces del perímetro.
- `FieldOfView` calcula las celdas visibles mediante `blocks_sight`; `VisionComponent` lo consulta al ver objetivos y conserva las consultas físicas a otros oclusores. Se actualiza al cambiar de celda o de estado de arista.
- La pieza de puerta del renderer ahora cambia entre abierta y cerrada al interactuar. El HUD F3 muestra EdgeGrid, AStar2D, la modalidad de colisión y la línea de visión.
- Se añadieron `src/tests/phaseK1_3c_test.gd`, su escena runner y la suite al verificador.

## Verificación de esta ejecución

- Godot 4.7.2 compila el proyecto y carga los scripts.
- Suite K1.3c actualizada: **66 aprobadas, 0 fallidas**. `CharacterBody2D.test_move` comprueba choque real contra pared, puerta y ventana cerradas, paso al abrir, y re-bloqueo al cerrar. Incluye cambios E/C, renderer y mutaciones. Resultado: `reports/K1.3c/evidence/collision_test.txt`.
- `tools/verify.ps1`: **24 runners aprobados** y smoke del menú principal de **300 fotogramas**. Salida: `VERIFY: ALL PASS`; evidencia actual: `reports/K1.3c/evidence/verify_collision_fix.txt`.
- La ejecución detallada no dejó errores, avisos de script ni objetos retenidos.
- La escena principal se ejecutó con renderizado Vulkan. `StartupProfiler` registró `test_world_ready_done` en **1,206 ms** en este entorno. GPU observada: NVIDIA RTX 5070; no se extrapola a la máquina del usuario y no se midieron FPS sostenidos.
- Captura real inspeccionada: `work/capture_k13c_edge_mode.png`, fuera del repo para no versionar binarios generados. Se ven la escena, el HUD con `Walls: aristas`, EdgeGrid y el cono de visión; la captura no está negra. La salida final no registra errores de motor o audio.
- `AStar2D.disconnect_points` se contrastó con la [documentación oficial de Godot 4.x](https://docs.godotengine.org/en/stable/classes/class_astar2d.html). La primera implementación intentó `clear_connections`, API que el motor no ofrece; se sustituyó por la desconexión individual de enlaces y la suite verificó la ruta recalculada.

## Límites

- La suite mueve el cuerpo del jugador de prueba a través de las tres aristas principales; sigue pendiente que el usuario repita la comprobación en su equipo y confirme que no encuentra otros huecos en la casa.
- La suite integra E/C de puerta y ventana en el mundo principal; para la ventana, el test registra el objetivo por su manejador de área antes de simular la tecla. El alcance real queda pendiente de confirmación en V2.
- `VisionComponent` filtra objetivos que consultan `can_see_point`; no hay todavía NPC que use ese método para detección. La capa de visión se puede inspeccionar en el cono debug.
- La ciudad usa arte procedural placeholder. Las juntas de materiales del suelo siguen visibles y sin diagnosticar.
- Los cinco PNG LFS modificados y `reports/K1.3b_test_first.txt` son residuos locales ajenos a esta tarea y no se incluyeron.

## Puerta V2

Las preguntas e instrucciones para la comprobación manual están en `reports/LATEST.md`. La implementación permanece en modo reversible; no se eliminó el legacy.

