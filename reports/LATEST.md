# Última actualización: revisión K1.4-V3-R4 del fundido del tejado

Al probar R3, el usuario confirmó que el tejado solo se desvanece después de subir a la planta 1; al bajar sigue desvanecido, pero sin subir primero permanece visible. También indicó que reaparece al salir por la ventana superior y no se desvanece al volver a entrar. La visibilidad de plantas y la alternancia de modo funcionan. V3 **no está aprobada**.

R4 añade dos recuperaciones: `FloorManager` pide a las zonas interiores que reevalúen al jugador inmediatamente después de cambiar de planta; `InteriorZone` comprueba solapamientos activos si el jugador no está siendo seguido, para recuperarse cuando falta `body_entered`. K1.4: **34 aprobadas, 0 fallidas**. Mutación sin resincronización del manager: **33 aprobadas, 1 fallida** en la aserción correspondiente. Evidencias: `reports/K1.4-V3-R4/evidence/`.

La PR #5 (`codex/k14-v3-r3`) está abierta contra `hhg-ptm:main`, contiene R3 y R4 y no tiene conflictos. V1/V2 están aceptadas. Revalidar V3 con la rama actualizada; no iniciar K1.5 antes de `OK V3`.

## QUÉ DEBES COMPROBAR TÚ

En GitHub Desktop cambia a `codex/k14-v3-r3` y pulsa **Pull origin**, abre ese proyecto en Godot, pulsa **▶** y elige **Nueva partida**. Entra en la casa pequeña del tejado rojo (puerta verde al sur), sube por las escaleras interiores, baja y sal/entra por la ventana sur de la planta 1. Espera un segundo en cada punto.

1. **Sí/No:** sin subir primero, ¿el tejado se desvanece al entrar en planta baja y reaparece al salir?
2. **Sí/No:** ¿la planta superior queda oculta desde abajo y visible al subir?
3. **Sí/No:** ¿al bajar mientras sigues dentro el tejado permanece desvanecido?
4. **Sí/No:** al salir por la ventana superior y reentrar, ¿el tejado reaparece fuera y vuelve a desvanecerse dentro?
5. **Sí/No:** ¿el cutaway y el interruptor **7** funcionan sin pantalla negra ni perder la cámara?

Responde `OK V3` solo si las cinco son sí. Si falla alguna, indica el número y qué viste. No continúes con K1.5 antes de la aceptación visual.
