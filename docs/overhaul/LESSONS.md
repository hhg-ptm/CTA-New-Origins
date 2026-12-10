# Lecciones aprendidas (CTA: New Origins)

## Reglas de "terminado"
- "Tests en verde" ≠ "visible en el juego". Una tarea no está terminada hasta estar conectada a la escena principal y ser comprobable.
- No usar "completo", "verificado" o "arreglado" sin evidencia de ejecución real.

## Render / proyección
- El ruido en espacio de pantalla (FRAGCOORD) "nada" al mover la cámara: los efectos del suelo van en espacio mundo (world_pos = (MODEL_MATRIX * vec4(VERTEX,0,1)).xy).
- Ruido independiente por loseta crea rejilla por discontinuidad: usar bloques seamless muestreados con continuidad.
- use_texture_padding es propiedad de TileSetAtlasSource (no de TileSet) y es true por defecto. Verificar API antes de afirmar que "no existe".
- Las aristas S/E de un edificio son la arista N de la celda (x,y+1) y la arista W de la celda (x+1,y) del exterior. Un contorno doble indica fallo. Los tabiques reciben UNA arista.
- Las cachés deben invalidarse con cualquier parámetro que cambie los píxeles, incluidos los interruptores de depuración.
- Las contribuciones dinámicas a EdgeGrid deben tener dueño (fuente identificada): al descargar un chunk, reemplazar o retirar solo esa fuente, sin copiar bits agregados al estado manual ni borrar una arista coincidente de otro sistema.

## Escena y flujo
- La escena principal es main_menu.tscn: una captura debe abrir main.tscn directamente.
- Los volcados ASCII los genera código. Los conteos, los volcados y el HUD deben coincidir; cualquier discrepancia es un fallo.
- No inventar IDs de assets externos (ej. ambientCG llevan 3 dígitos). Registrar solo lo descargado.
- Un texto largo en el HUD debe dividirse en líneas.
- Los pasos de alto riesgo (muros, ordenación en profundidad, colisión) se hacen en subpasos con interruptor entre sistema nuevo y legacy, sin borrar el legacy sin aprobación.
- Las funciones de depuración no recargan la escena ni dejan pantalla negra; si hay generación asíncrona, se mantiene el mundo anterior y la UI de progreso vive en un autoload.
- Una función de depuración nunca puede dejar la pantalla en negro ni congelar el juego. Si hay espera, se muestra el juego anterior con etiqueta de progreso visible. No se recarga la escena para aplicar un interruptor de depuración.

## Rendimiento
- Generación por píxel en GDScript (set_pixel) es lenta: usar caché en disco (TextureCache) con clave por hash de todos los parámetros.
- Primer arranque sin caché: etiqueta de progreso y generación por fotograma (await process_frame).
## Checkout y procedencia
- Antes de auditar cambios atribuidos a un agente, comprobar la copia de trabajo y su rama: un informe o una lista de archivos indicada en otra máquina no demuestra que esos cambios estén en el remoto actual.
- Si el checkout local indicado no existe y el entorno de ejecución obligatorio no está instalado, no simular la verificación ni completar la tarea con supuestos; dejar evidencia concreta, actualizar el estado de reanudación y parar por la acción que requiere el usuario.

## Auditoría K1.3a-ter
- En una prueba de estanqueidad, comprobar primero si la arista bloquea el paso y solo después clasificar el vecino como exterior; el orden inverso declara falsamente cualquier perímetro como abierto.
- Un `git status` que no pueda iniciar el filtro LFS no equivale a contenido binario distinto. Comparar SHA-256 y tamaño contra el OID LFS, excluir esos archivos del stage y registrar el fallo del filtro.
- Una captura generada por Godot real y vista es evidencia distinta de un test headless; guardar la imagen de inspección fuera del repositorio y anotar qué se aprecia realmente.

## Profundidad y tejados (K1.4-V3-R5)
- En Godot, el `z_index` de un `CanvasItem` es relativo al padre por defecto. Si la capa y sus hijos asignan `floor_index*10`, el z efectivo se duplica (20×planta) y los muros adelantan a cualquier tejado calculado solo con la capa. Un solo dueño del z por capa evita el desfase.
- Un tejado es el techo de su planta: hay que dibujarlo una altura de planta por encima (`-LEVEL_HEIGHT_PX`), no en el plano del suelo. Si queda en el suelo, tapa la habitación y parece flotar sobre muros más altos.
- La visibilidad no puede decidirse por índice de planta de forma global: desde fuera deben verse todas las plantas y tejados; dentro de un edificio solo se oculta lo que está por encima del jugador, y solo si el edificio continúa en esa planta. Las casas vecinas se quedan intactas.
- `set_active_floor` debe limitarse a tinte/colisión/cutaway. Mezclar visibilidad y reset de alfa ahí provoca que un cambio de planta despierte tejados que el jugador acababa de ocultar.
- Las capturas de validación necesitan cámara determinista: `IsoCamera` recupera el zoom objetivo y aplica look-ahead; fijar `_target_zoom`, `offset`, desactivar suavizado y look-ahead antes de capturar.

## Rampas y cutaway (K1.4-V3-R6)
- Un suelo de planta superior "invisible" puede ser un problema de banda `z`, no de alfa: si el suelo de la planta N comparte z con los muros de N-1 (o queda por debajo), los muros de 192 px lo tapan. Asignar a cada planta una banda propia (`floor_index * 1000`) y dejar el contenido dentro de ella.
- `input.get_vector` en isométrico se compensa dividiendo la componente vertical a la mitad; para recorrer una columna del mapa hay que pulsar la diagonal de pantalla (arriba+derecha o abajo+izquierda), no una sola flecha. La prueba de recorrido debe usar esa entrada real, no solo teleportes.
- Al disparar el cambio de planta desde `_physics_process`, `body_exited` puede llegar antes y perder el cruce del extremo. Recuperar el solape con `overlaps_body()` cada frame y disparar por distancia al extremo evita el fallo intermitente.
- El cambio de planta no debe saltar en el plano: pasar la posición global actual y dejar que `switch_player_to_floor` compense la altura de la planta hace que la posición local se conserve. Verificarlo comparando `player.position` antes/después, no solo el índice de planta.
- No basta un radio adaptativo para el cutaway: fuera del edificio hay que poner `cutaway_enabled=false` de forma explícita. Si solo se reduce el radio, las paredes siguen fundiéndose en la calle.

## Rampas graduales y caídas animadas (K1.4-V3-R7)
- Un disparador por proximidad al extremo se activa también al entrar en la celda final desde un lateral. Para que la rampa solo se recorra desde la base hacen falta dos cosas: raíles físicos en los lados y el tope de salida, y validar que la entrada ocurrió por debajo del 35 % del tramo. Sin lo primero, el jugador puede seguir colándose en el tercer escalón.
- En `RectangleShape2D` con `rotation = direction.angle()`, el eje local X es la dirección; el eje Y es perpendicular. Un raíl largo debe usar `size = (longitud, grosor)` y el tope transversal `size = (grosor, anchura)`. Invertir el orden convierte los raíles en barrotes que cruzan la rampa y bloquean el avance.
- La altura de una rampa no debe mover el `CharacterBody2D`: solo sprite, luces y cámara. Al cambiar de planta hay que reiniciar el offset en el mismo fotograma en que `switch_player_to_floor` compensa la altura; así la posición de pantalla no salta. Una sombra fija en el plano hace legible la altura.
- Una caída instantánea se percibe como teletransporte aunque el resultado sea correcto. Animar un offset visual con gravedad, bloquear el control y cambiar de planta al final (misma posición de pantalla) conserva la lógica y da lectura visual. La prueba debe exigir varios fotogramas y altura intermedia, no solo el índice final.

## Escalera real, revelación y visión (K1.4-V3-R8)
- Una "escalera" dibujada como baldosa nunca se lee como escalera. Hacen falta huellas y contrahuellas con altura; en isométrico, el lateral cercano a la cámara tapa las huellas y convierte el tramo en un poste. Dibujar huellas, contrahuellas y solo el perfil lejano da volumen sin ocultar los peldaños.
- Revelar la planta superior con alfa mientras el jugador sigue abajo hace que su suelo translúcido tape al jugador y la mitad inferior de la escalera. Durante el tránsito hay que subir el `z` de escalera y jugador por encima de esa planta y devolverlos a su orden normal al cambiar de planta o salir del tramo.
- El hueco de escalera debe ser real (borrar las celdas del suelo superior); si solo se cambia el tile por otro, los peldaños siguen bajo una baldosa. Pero un hueco sin soporte dispara la caída automática: la rampa debe exponer `supports_world_position()` y el manager consultarlo antes de caer.
- El fundido de revelación debe tener en cuenta el sentido del tránsito: al subir entra la planta superior y sale la inferior; al bajar, al revés. Fundir solo el destino deja la otra planta congelada y se percibe como un cambio a medias.
- En una máscara de visión por celdas, la marca de tiempo no basta para distinguir "visible ahora" de "memoria": entre actualizaciones, una celda recién vista puede devolver el valor de recuerdo. Mantener un conjunto `_visible_now` separado hace que la API coincida con la textura que muestrea el shader.
- El velo de percepción va en espacio mundo y por encima del mundo, pero por debajo de la UI. Un `Polygon2D` con `top_level` y UV de mundo permite invertir la proyección 2:1 en el shader sin depender de la cámara.
- Para documentar un fundido, capturar la misma cámara y el mismo punto cambiando solo el valor de revelación; mover al jugador entre capturas mezcla el cambio de cámara con el alfa y no demuestra nada.
- La referencia a Project Zomboid se queda en el comportamiento (cono, memoria, fundido). El código, el shader y los parámetros deben ser propios y originales.

## Fundido bidireccional y visión ambiental (K1.4-V3-R9)
- Un velo de oscuridad fijo convierte el día en noche aunque el `CanvasModulate` esté iluminado. La intensidad debe derivarse de la luminancia ambiental: casi nula de día y oscura pero legible de noche. Un `DAY/NIGHT` de referencia no es un cono negro; conserva el mundo visible y añade luz local.
- No se puede atenuar el `YSortRoot` entero de una planta: contiene al jugador, la escalera y también NPC/objetos de la calle. Fundir el nodo completo hace desaparecer cosas que no pertenecen al edificio.
- Para fundir una planta que comparte capa con la calle (planta 0) hay que enmascarar por huella de vivienda en el shader del suelo y de los muros. Si la máscara queda vacía, usar una huella de emergencia alrededor del jugador; nunca dejar que el fundido caiga sobre toda la capa.
- El mobiliario/puertas/ventanas se funden por hijo directo y solo si su celda cae dentro de la huella. Excluir jugador, escalera y capas de muro evita dobles alfas y que la escalera desaparezca en pleno tránsito.
- La revelación se calcula en `_process`; una prueba que solo espera `physics_frame` puede leer el estado anterior. Esperar también fotogramas de proceso hace determinista la comprobación sin cambiar el comportamiento del juego.


## Escalera exterior y cámara al cambiar de planta (K1.4-V3-R10)
- Dos copias visuales del mismo tramo, una por planta, no son equivalentes si cada una vive en una banda `z` distinta: la copia de la planta alta se pinta sobre la fachada de la planta baja aunque esté físicamente dentro. La oclusión de la planta baja no basta; el tramo debe dibujarse solo cuando su planta está activa.
- Reparentar al jugador lo saca y lo vuelve a meter en el árbol, y con él a todos sus hijos. Una `Camera2D` hija reinicia su suavizado en ese reenganche: el retraso acumulado durante una rampa vertical se resuelve de golpe y se ve como tirón. Sacar la cámara a un padre estable y seguirla en `_process` (posición del jugador + offset base + altura visual) evita el reinicio.
- Si la cámara pasa a colgar del `YSortRoot`, hay que excluirla del fundido de mobiliario: es un `CanvasItem` más y, si no, su alfa entra en la lista de contenido interior.
- Para medir continuidad de cámara no se deben guardar PNG dentro del bucle de medición. Guardar la imagen alarga algunos fotogramas y el suavizado resuelve más retraso del normal, produciendo un salto falso (se midieron 31 px que desaparecieron al medir sin capturas y con `--fixed-fps`).

## Oclusión del edificio por detrás (K1.4-V3-R11 → R12)
- Que un edificio tape al jugador no se arregla ocultando muros y tejado: la losa del piso superior vive en una banda `z` más alta y se pinta por encima del jugador de planta 0. Pero ocultar esa planta para verlo abre la casa y enseña el interior desde la calle; R11 lo hizo y el usuario lo rechazó.
- La solución que mantiene la casa cerrada es una silueta del jugador por encima del edificio (z 3999, bajo el velo de percepción en 4000). No se abre el edificio y no se sube el `z` del jugador: flotaría sobre el tejado.
- Para decidir si un edificio tapa al jugador no sirve comparar la profundidad `x+y` con la esquina trasera: en `(3,-6)` da -3 frente a -4 y no detecta el lado norte. Hay que usar las caras: norte (`y < min_y`) u oeste (`x < min_x`), y después la columna de pantalla `x-y` con una celda de margen para el alero y la altura proyectada.
- La silueta solo resuelve el síntoma visual; el recorte interior y el fundido de tejado deben seguir dependiendo exclusivamente de estar dentro del edificio.
- Validar con capturas en varios puntos del camino, no una sola: centro del lado norte, lateral oeste y esquina noreste, además del estado contrario delante de la fachada.

## Pantalla negra por overlay de luz (K1.5-fix)
- Un shader de iluminación con `blend_mix` no multiplica la escena: la tapa. Si el `Polygon2D` cubre la cámara y el color sale de `max(luz, ambiente)`, un `ambient_min` bajo pinta un gris opaco sobre todo el mundo (0.15 × 255 ≈ 38) y deja solo la UI visible. Para oscurecer hay que usar `blend_mul` y devolver `vec4(light, light, light, 1.0)`; el ambiente debe venir del ciclo día/noche (1.0 de día), no de una constante baja.
- El síntoma se diagnostica midiendo el color plano de una captura: si todo el mundo es el mismo valor y el HUD se dibuja, no es la cámara ni el velo de percepción. Desactivar solo el overlay sospechoso y volver a capturar aísla la causa en un paso.
- Un `load("uid://...")` inventado no rompe el arranque, pero ensucia cada log con `Invalid UID`; usar el recurso real o dejar que el tema del motor aporte la fuente.
- Las pruebas de blend no pueden ser solo lógicas: leer el `render_mode` del shader y mutarlo a `blend_mix` demuestra que la prueba falla cuando vuelve el bug.

## HUD, post-proceso y NPC (K1.5-K1.9)
- Un `Polygon2D` de post-proceso en un `CanvasLayer` usa coordenadas de pantalla: el polígono debe medir `get_visible_rect().size`, no 2×2. Si el shader funciona al forzarlo a pantalla completa, el bug es la geometría, no el shader.
- Anclar un `Control` con `anchors_preset` sin offsets puede dejarlo en (0,0) o fuera de pantalla según el crecimiento mínimo. Para arriba-derecha y centro-abajo, fijar `anchor_*` y `offset_*` explícitos y comprobar posición/tamaño en ejecución, no solo que el nodo exista.
- Un `SubViewport` de personaje debe estar en el árbol antes de leer su textura: si no, `_ready` no crea la cámara/escena 3D y la textura sale vacía aunque tenga el tamaño correcto. El pool debe añadirlo como hijo y desactivar `render_target_update_mode` al liberarlo.
- Las animaciones de `AnimationPlayer` en bibliotecas con nombre necesitan el prefijo (`default/walk`); para `play("walk")` la biblioteca debe llamarse `""`. Las pistas se resuelven contra `root_node`, así que no repitas el nombre del nodo raíz en la ruta.
- Los NPC sin hijos visuales existen y se mueven, pero no se ven; conviene probar el pool con una captura centrada en un NPC, no solo comprobar que el nodo está en el árbol.

- En Godot 3D, `Y` es el eje vertical y `X/Z` el plano horizontal. Intercambiar `y` y `z` al posicionar la `Camera3D` isométrica y apuntar a `(0,0,0)` en vez de a la cintura (`y = 0.88`) recorta la mitad superior del personaje y rompe el ángulo azimutal. Con `ortho_size = 2.0` en `128×256` la cápsula medía 75 px de ancho (más que una puerta); `ortho_size = 3.3` mantiene ~`78 px/m` coherentes con `IsoConfig.PPM_V`.
- Los NPCs de prueba que nacen dentro de edificios cerrados sin puertas abiertas ni navegación interior quedan atascados contra los muros y aparentan estar congelados; sus rutas iniciales de patrulla deben situarse en aceras/plazas despejadas.
- El `SubViewport` del personaje mide 128×256, pero el cuerpo humanoide solo ocupa ~120 px de alto. Dibujar la textura a escala 1.0 hace que el personaje mida 120 px y parezca enorme; `SPRITE_SCALE=0.85` lo deja en ~102 px (1,5 baldosas). El offset de pies escala con el nodo, así que anclar con `FEET_SPRITE_OFFSET` sigue siendo correcto a cualquier escala.
- Una captura no demuestra que un NPC se mueve: puede estar en la pausa de 1 s del waypoint. Para verificarlo, imprimir posición cada 3 s, índice de waypoint y animación activa; así se distingue «quieto por pausa» de «atascado».
- El GLB de Blender importa materiales compartidos entre todas las instancias del modelo. Al teñir con `set_appearance`, hay que duplicar cada material por instancia (`base_mat.duplicate()` como `material_override`) y agrupar por intención ("Shirt", "Pants", "Hair", "Skin"); si no, cambiar el color de un personaje tiñe a todos los que usen el GLB.
- Los accesorios del modelo Blender (Cap, Badge, Bag, Apron) se activan/desactivan por nombre de nodo con `set_accessory()`; así se diferencian variantes de NPC (policía con gorra y placa, civil con bolso) sin duplicar modelos.
- Al cambiar de planta el jugador se reparenta y `_exit_tree()` libera su `CharacterViewport`; como `_ready()` no se vuelve a ejecutar, el sprite se queda con la última textura y la animación congelada. `_enter_tree()` debe volver a pedir un viewport al pool con `call_deferred("_ensure_viewport")`.
- Un GLB con accesorios (gorra, visera, delantal, placa, bolso) conserva la visibilidad que tuvieran en Blender al importarse. Si todos vienen visibles, cada personaje luce cajas pegadas en cabeza y torso. Hay que ocultarlos en `_capture_materials_and_accessories` y activarlos por variante con `set_accessory`; conviene que "Cap" active también "CapBrim" y "Bag" active "BagStrap" para que la variante se vea completa.
- Un `PopupMenu` espera coordenadas de pantalla: hay que convertir el punto de mundo con `get_viewport().get_canvas_transform()`. Para el clic derecho conviene usar la posición del evento y no `get_global_mouse_position()`, así el mismo camino funciona con eventos sintéticos y capturas. El menú debe limitarse al alcance de interacción (48–64 px) para que no permita abrir ventanas o hablar con NPC desde lejos.
- En Godot 4.7.2, `OS.has_feature("headless")` devuelve `false` al arrancar con `--headless` (el renderer sí es dummy). La comprobación fiable es `DisplayServer.get_name() == "headless"`. Los guardas basados en la feature creaban SubViewports y overlays inútiles en tests y provocaban errores al leer texturas con el renderer dummy.
- Para el LOD 8-dir de NPC: pre-renderizar los fotogramas necesarios (3 estados × 8 direcciones × 4 fotogramas en walk/run) solo cuando el personaje ya está lejos, copiar las `ImageTexture` al NPC y limpiar las del viewport antes de devolverlo al pool. La histéresis (p. ej. 560 px para volver a vivo y 680 px para pasar a fallback) evita el parpadeo al cruzar el umbral.
- Un fallback de una sola pose por estado se ve como deslizamiento con la pierna fija. Hay que muestrear el ciclo con `AnimationPlayer.seek(t, true)` y guardar varios fotogramas por dirección; para reproducirlos, avanzar el índice con `get_physics_process_delta_time()` y la duración real de la animación dividida entre fotogramas.
- `move_and_slide()` usa el delta de física real. Saltarse llamadas para «optimizar» NPC lejanos (p. ej. 2 de cada 3 frames) los deja a un tercio de velocidad: efecto cámara lenta. Para LOD de simulación hay que compensar velocidad y delta con `move_and_collide(velocity * delta * n)` o, mejor con pocos NPC, simular todos los frames.

## Oclusión total de edificios (K1.5-D11, enfoque rechazado por el usuario)
- El usuario rechazó el agujero suave: debía desaparecer la casa entera, no una parte. La solución es ocultar por huella de celda (alfa 0 instantáneo) muros, tejado y suelo de plantas superiores, sustituir el suelo de la planta baja por el material de la calle contigua y ocultar mobiliario/puertas/ventanas por alfa. Sin fundido.
- `TileMapLayer.map_to_local(Vector2i(0,0))` no es `(0,0)` en isométrico: devuelve `(HALF_W, HALF_H)`. Si el shader resta un origen `to_global(Vector2.ZERO)`, la máscara se desplaza una celda en X y deja restos (suelo y alero). Usar `layer.to_global(layer.map_to_local(Vector2i.ZERO))`.
- El tejado necesita una celda de margen: el vuelo del alero y `texture_origin` sobresalen del rombo lógico; con huella exacta queda una banda visible.
- Para no dejar un hueco negro al ocultar el suelo de la planta baja, sustituir las celdas de la huella por el material de una celda contigua de la calle y restaurarlas al terminar; no basta con poner alfa 0.
- No recalcular uniforms de ocultación por frame: basta con la firma (edificio/planta/celda). El coste del shader es una comparación de celda por píxel solo cuando la máscara está activa.
- Medido en la sonda: ocultar el edificio no baja los FPS (front 39–47, detrás 42–51). Antes de optimizar el shader, medir; el tirón puede venir de otro sistema o no reproducirse.

## Cutaway estilo Project Zomboid (K1.5-D12)
- El usuario rechazó que la casa desapareciera: «se tiene que ver donde estaba la casa… detrás de la tienes que saber que estás detrás de ella». El patrón que funciona es el de Project Zomboid: no borrar el edificio, sino **cortarlo por la altura del jugador**.
- Se oculta el tejado entero sobre su huella (con margen de una celda por el alero) y se ocultan las plantas superiores del edificio oclusor. Su losa vive en una banda `z` superior y taparía al jugador aunque se corten los muros de la planta baja.
- Los muros se cortan con un plano horizontal: se descarta el píxel si `v_world_pos.y < slice_cut_y` (pies del jugador + 12 px). Se conservan el zócalo del muro, el suelo y el mobiliario; la casa sigue leyéndose como casa.
- Clave: una pieza de muro se extruye ~208 px hacia arriba, así que sus píxeles altos caen en celdas al norte/oeste de la huella. Si el shader decide solo por la celda del píxel, no corta justo lo que tapa al jugador. Hay que probar también `v_piece_base` (base de la pieza) y ocultar si cualquiera de las dos cae en la huella ampliada.
- El suelo no se toca: ni máscara ni sustitución por la calle. Muebles y escaleras se quedan; son la referencia de que allí había una casa.
- La cámara tiene `position_smoothing_enabled`; en sondas con teletransporte hay que llamar a `reset_smoothing()` o las capturas salen a medio encuadrar y parece que el jugador no está donde se pidió.
- El corte sigue al jugador cada frame con un único uniform `slice_cut_y`; no se recompila el material ni se recalcula la huella, así que el coste es despreciable (sonda: 53–58 FPS delante y detrás).
- En headless, `ViewportTexture` no admite `update()` ni hace falta: los NPC omiten el viewport. El guarda debe limitarse a configurar tamaño/modo y salir, sin tocar la textura.

## Cutaway con plano horizontal real (K1.5-D13)
- Cortar por una línea de pantalla (`v_world_pos.y < slice_cut_y`) **no** es un corte por altura: las paredes del fondo están más arriba en pantalla, así que todo su alto queda por encima de la línea y desaparecen. La casa se veía como una caja de dos paredes. Hay que cortar por la **altura real** del muro.
- En las piezas de arista (`Polygon2D` con UV 0..1) basta `UV.y >= 1.0 - keep_frac`: conserva el mismo porcentaje inferior en las cuatro caras, como un plano horizontal a ~1 m. `slice_keep_frac = 0.25` da un zócalo de ~56 px y deja ver suelo, muebles y jugador.
- En el `TileMapLayer` legacy la UV es de atlas y no 0..1: no sirve el corte por UV. Hay que mantener un material duplicado con el modo de línea de pantalla (`slice_height_mode = false`) para no romper la tecla 7.
- Al duplicar un `ShaderMaterial`, los uniforms dejan de estar sincronizados: hay que escribir todos los parámetros (cutaway interior, escalera, jugador, oclusión) en ambos materiales con un helper. Solo los parámetros propios del modo de corte pueden diferir.
- Los sprites de `DoorInteractable`/`WindowInteractable` no pasan por el shader de muro. La puerta mide ~96 px y el zócalo cortado ~48–52 px: sobresale y parece flotar. Se oculta su `Sprite2D` durante el corte; la pieza de muro ya dibuja el hueco. **La ventana también mide 96 px y NO cabe** (dato corregido en D14): se oculta igual.
- La decisión de cortar un muro debe tomarse por la **base de la pieza** (`v_piece_base`), no por la celda del píxel: si no, se cortan tramos altos de muros de edificios vecinos que invaden la huella.

## Sprites de puerta/ventana y cutaway interior (K1.5-D14)
- Una respuesta «no» a una pregunta de validación no identifica por sí sola el defecto: hay que medir la captura (runs de píxeles por columna) antes de tocar código. En D13 la puerta de la oclusión exterior ya estaba bien (hueco de 48 px sobre zócalo de 48 px); lo que flotaba era la ventana (sprite de 96 px) y, dentro, los sprites opacos.
- No dar por hecho que un sprite «cabe»: comparar su altura real con la banda conservada. `interactables_placeholder.png` es 256×96 (4 frames de 64×96); con `offset = (0,-34)` el sprite sobresale ~34 px de un zócalo de ~52 px.
- El cutaway interior funde el muro en el shader, pero las puertas/ventanas son `Sprite2D` hijos del `YSortRoot`: si no se les aplica la misma curva de alfa, quedan opacas sobre una pared casi transparente y parecen flotar. `self_modulate.a` permite fundirlos sin pisar `modulate` (tinte de cortinas) ni el frame.
- La curva debe usar la **base real de la pieza de muro** (N/W: centro + (±32,−16); S/E: centro + (±32,+16)), no el centro de la celda; así el sprite y su pared se funden a la vez.
- Al apagar el cutaway (salir o cambiar de planta) hay que restaurar la opacidad en el mismo sitio (`_sync_cutaway`), porque esa planta puede dejar de recibir actualizaciones del jugador.
- Los tests nuevos deben mutarse: quitar el fundido y la ocultación de la ventana produjo 139/2 con los FAIL esperados, lo que demuestra que las comprobaciones no son decorativas.
- Comportamiento **aceptado** en la validación D14: la puerta del edificio cortado se ve **cortada a la altura del zócalo**, no como un hueco vacío. No es un defecto: el sprite de altura completa flotaría y ocultarlo del todo dejaba un hueco sin lectura. No «arreglarlo» sin una decisión nueva del usuario.

## Economía y HUD (K2.1a)
- El dinero debe tener una sola vía de escritura. Si la tienda hace `GameState.money -= price` por su cuenta y otra pantalla también, aparecen saldos negativos y descuadres. Centralizar en `GameState.spend()/earn()` con señal `money_changed` obliga a pasar por la comprobación de saldo.
- Un setter de `money` que emite señal debe usar un campo de respaldo (`_money`) y comparar antes de asignar: asignarse a sí mismo dentro del setter recursa y reasignar el mismo valor emite señales falsas.
- En una compra, cobrar **después** de entregar el artículo exige deshacer la entrega si el cobro falla; es más simple comprobar saldo y capacidad, entregar y cobrar con `spend()`, y revertir solo en el caso raro de fallo.
- El HUD tiene avisos (`ToastLabel`) en la franja 24–56 px arriba-centro; el panel de dinero/búsqueda va debajo (64 px) para no solaparse. Añadir contorno al texto porque se dibuja sobre el mundo sin panel.
- `phaseK2_1_test_runner` se añade a `tools/verify.ps1`; si no, el suite pasa en local pero no en la verificación global.

## Testigos de delito (K2.1b)
- Un autoload no debe depender del mundo concreto: `CrimeManager` pide la línea de visión mediante un `Callable` que instala `TestWorld`. En tests headless sin mundo, la distancia basta y el proveedor se sustituye por uno falso.
- La planta de un NPC se deduce subiendo por sus ancestros hasta `FloorLevel`; así no hace falta registrar cada NPC ni duplicar `floor_index`. Los nodos sueltos de test cuentan como planta 0.
- El Bresenham de visión ya existía en `VisionComponent`; extraerlo a `static func line_of_sight()` evita dos implementaciones que se desincronicen.
- `queue_free()` no saca al nodo del grupo `npc` hasta el final del frame; en tests de testigos hay que `remove_child()` antes de liberar o el NPC «fantasma» sigue contando.
- Orden de avisos: el resultado del delito («Un testigo…» / «Nadie te ha visto.») debe emitirse el último; si no, el toast de «Robado: …» lo tapa y el jugador no sabe si le vieron.

## Interior visible desde fuera (K1.5-D15)
- «No veo el interior hasta entrar» no se arregla solo con el shader: D13 cortaba únicamente cuando el edificio **tapaba** al jugador (caras norte/oeste). Desde la fachada o el este la casa seguía opaca. El requisito de conocer el interior exige abrir el corte por **proximidad** desde cualquier cara, no solo por oclusión.
- La distancia se mide desde el borde de la huella en celdas (`NEAR_REVEAL_CELLS = 2.5`), no desde el centro: una casa alargada debe abrirse igual de cerca por cualquier lado. Un radio excesivo abre edificios vecinos; con casa y bar separados por ~8 celdas, 2,5 no solapa.
- El cono de visión sigue tapando el contenido interior aunque el edificio esté cortado: las paredes bloquean `has_edge_line_of_sight` y las celdas quedan en memoria/negro. Hay que marcar la huella revelada como `_visible_now` en `PerceptionSystem`; `FloorManager.get_reveal_footprint()` devuelve la del edificio ocupado o del cortado.
- Revelar la huella entera (no solo lo que cae en el cono) es lo que hace legible la distribución desde la calle. Hay que limitarlo a la huella activa para no revelar casas lejanas ni romper la memoria del resto del mundo.
- Los tests de percepción que colocan al jugador en una esquina (p. ej. `(0,0)`) pueden caer ahora dentro del radio de revelado y alterar la memoria; mover la posición de prueba a una zona realmente lejana.
- Añadir `far` a las sondas: comprobar que al alejarse el corte se apaga, vuelven tejado y planta alta y la visibilidad baja a memoria evita un «cutaway pegado» permanente.

## Corte por planta, no por edificio (K1.5-D16)
- El corte exterior decidía con la **altura total** del edificio (`_total_building_height_px()`): si la casa tapaba, se desmontaba también la planta baja aunque sus muros quedaran por debajo del sprite. En un edificio de dos plantas eso sobra en cuanto el jugador se aleja una celda o dos.
- «¿Qué planta tapa?» no se puede deducir de la distancia ni de una banda teórica: depende del Y-sort real de cada pieza de muro. El criterio robusto es geométrico y por pieza: una pared cuenta si se dibuja **por delante** del jugador (su clave de orden supera los pies) y su polígono **interseca** la caja del sprite (110 px de alto, 52 de ancho). Las paredes traseras se dibujan antes y no lo ocultan.
- Hay que etiquetar cada pieza con su celda (`edge_cell`) o el barrido mezcla muros de edificios distintos que comparten planta.
- Medido antes de programar: a **1 celda detrás** la planta baja sí oculta al jugador entero (forzar «solo parte de arriba» lo hacía desaparecer); a **5 celdas detrás** solo la planta alta se cruza con su sprite. Sin esta comprobación se habría «arreglado» un caso que ya funcionaba.
- Aunque solo se oculte la planta alta, el interior de la baja queda a la vista desde arriba: debe seguir marcándose como conocido en `PerceptionSystem` o el mobiliario se apaga por el cono. Si el corte empieza en la planta del oclusor, la revelación es del edificio, no de la planta.
- La firma del cutaway necesita un *bucket* vertical (16 px) además de la celda: el cambio de planta que tapa ocurre entre celdas y si no, el corte llega tarde al caminar.

## El interior no se muestra desde fuera (K1.5-D17)
- D15 nació de leer «se sigue viendo el interior de la casa» como algo bueno: se abría el edificio por proximidad y se revelaba la huella en `PerceptionSystem`. El usuario quería lo contrario. **Ante un mensaje ambiguo sobre un defecto, preguntar antes de construir**: un «se sigue viendo X» suele ser una queja, no un requisito.
- Regla final: el edificio solo se abre desde fuera si de verdad **se interpone** entre la cámara y el jugador (`is_occluding_player`). Estar cerca no es motivo. Así el barrio se ve cerrado y el interior solo aparece cuando es la única forma de no tapar al personaje.
- No basta con ocultar los muros de la planta alta: su **losa** deja a la vista el suelo, la escalera y los muebles de abajo, y además tiene un agujero (el hueco de la escalera) que se lee como un boquete. Mal.
- La solución que funciona es **bajar el tejado real** de la primera planta oculta hasta `position.y = 0` (coronación de la planta de abajo) y desactivar su máscara de oclusión: el edificio queda como una casa de una planta con su tejado de tejas, cerrada, y el jugador se ve por encima del alero. Hay que devolver la altura cuando el corte cambia.
- Límite geométrico real: a una celda detrás, el techo que cerraría la casa (192 px) cae sobre la banda de pantalla del sprite del jugador, así que no se puede a la vez ocultar el interior y verlo. Ahí se mantiene el corte de D13. Es una decisión de diseño que hay que preguntar, no esconder.
- Cuidado con las pruebas que dependen del estado «cercano»: al retirar D15 hay que reescribir las comprobaciones de la fachada, el este y la acera del bar; si no, quedan verdes probando el comportamiento viejo.
