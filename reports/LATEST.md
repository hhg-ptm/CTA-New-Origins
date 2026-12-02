# Última actualización: revisión K1.4-V3-R3 del fundido del tejado

El usuario observó que el tejado de la casa no se desvanece en planta baja hasta después de subir a la primera planta. También reaparece al salir por la ventana superior, pero no se desvanece al reentrar. Cutaway/visibilidad y el interruptor 7 funcionan. La primera respuesta se interpreta como **V3-1: no**, por el detalle de que no se desvanece si no sube antes.

R3 corrige el caso en que `FloorLevel.set_active_floor()` restablece `roof_target.modulate` a blanco, aunque `InteriorZone` mantenga cacheado el destino transparente. El runner K1.4 ejercita entrada/salida/reentrada por solapamiento físico y un reset externo del alfa; **32 aprobadas, 0 fallidas**. Al mutar el guard para devolver sin comparar el alfa real, el runner da **31/1**, falla la aserción esperada. Evidencias: `reports/K1.4-V3-R3/evidence/`.

Verificación general equivalente a `tools/verify.ps1`: **24/26 runners pasan**, smoke del menú principal de 300 fotogramas pasa. Fallan P14 y K1.3e al escribir en `user://` (permisos del entorno). El error de log `user://logs/godot.log` también aparece, sin impedir K1.4. No se generó captura visual nueva. Las pruebas físicas headless no reproducen por sí solas el fallo visual informado; la causa concreta del comportamiento observado en la copia del usuario queda **no verificada**. Es posible que se ejecutara una copia anterior a la rama R2, pero es una hipótesis.

La PR #4 (R2) ya se fusionó en `main`. R3 requiere una rama nueva (`codex/k14-v3-r3`) y una PR aparte; no revalides hasta que esa PR esté publicada. **V3 sigue pendiente; no iniciar K1.5.**

## QUÉ DEBES COMPROBAR TÚ

Cuando la PR nueva de R3 esté publicada, cambia en GitHub Desktop a `codex/k14-v3-r3` y pulsa **Pull origin** si aparece. Abre esa copia en Godot, pulsa **▶**, elige **Nueva partida**, busca la casa pequeña del tejado rojo (puerta verde al sur). Entra y sal con **WASD** y **E**; sube por las escaleras interiores. En la planta superior, usa la ventana sur para salir y volver a entrar. Espera un segundo en cada posición.

1. **Sí/No:** entrando en planta baja, antes de subir, ¿el tejado se desvanece casi por completo y vuelve al salir?
2. **Sí/No:** en planta baja, ¿el interior de arriba queda oculto mientras se ve el tejado exterior; al subir, ¿se ve el interior superior?
3. **Sí/No:** al salir por la ventana superior, ¿reaparece el tejado fuera y vuelve a desvanecerse al entrar?
4. **Sí/No:** ¿el cutaway mantiene el orden visual y pulsar **7** dos veces alterna legacy/aristas sin pantalla negra ni perder la cámara?

Responde `OK V3` solo si las cuatro son sí. Si alguna falla, indica su número y qué viste. No continúes con K1.5 antes de la aceptación visual.
