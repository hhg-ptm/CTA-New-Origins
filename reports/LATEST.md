# Última actualización: K1.5-D14 CERRADO — cutaway aprobado

Fecha: 2026-12-10
HEAD: `188b42c` (D14)
Informe detallado: `reports/K1.5-D14-cutaway-puertas/REPORT.md`

---

## Validación D14 (respuesta del usuario)

1. Detrás de la casa, hueco de la puerta dentro del zócalo — **sí**
   (aclaración: se ve la puerta cortada a la altura del zócalo, no un hueco
   vacío; el usuario lo acepta como correcto).
2. La ventana ya no flota sobre el muro bajo — **sí**
3. Dentro de la casa, puerta y ventanas se funden con la pared — **sí**
4. Al salir recuperan su opacidad — **sí**
5. Fluidez y resto del cutaway como en D13 — **sí**

**D14 cerrado. El cutaway queda aprobado** (casa cerrada por cuatro paredes
bajas, jugador visible, puertas/ventanas sin flotar). No se abre D15.

## Decisión de diseño registrada

La puerta del edificio cortado se dibuja **cortada a la altura del zócalo**, no
como hueco negro. Es el comportamiento esperado y aceptado: el sprite de puerta
es de altura completa y quedaría flotando; ocultarlo del todo dejaba un hueco
sin lectura. Queda anotado en `docs/overhaul/LESSONS.md` para no tratarlo como
defecto en el futuro.

## Evidencia de esta ejecución (D14)

- `phaseK1_4_test_runner`: **141 passed, 0 failed** (antes 137).
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS** (27 runners + smoke).
- Mutación (quitar los dos arreglos): **139 passed, 2 failed** con los FAIL
  esperados.
- Sonda `_occlusion_probe`: sin ventana flotante detrás; puerta/ventanas
  translúcidas dentro; bar y fachada sin regresiones.

## Siguiente bloque (elegir)

- **A. Diseño definitivo de personajes** (aplazado por el usuario): modelo/arte
  final del jugador y NPCs, variantes de ropa y LOD 8-dir.
- **B. K2.1 — CrimeManager + Economía**: delitos, testigos, dinero y precios
  dinámicos.

Sin respuesta del usuario no se toca código nuevo.

## Pendiente / no verificado

- Input físico real de teclado/ratón (las capturas usan teletransporte).
- Fluidez caminando en tiempo real (la sonda da ~60 FPS).
- Puertas/ventanas con `wall_side = AUTO` fuera del mundo de prueba.
- Limpieza legacy K1.3d: sigue condicionada a aprobación explícita de V3.
