# S5-9 — Regresión por criterio y verificación de exportación

## Objetivo

Consolidar las pruebas de regresión del sprint y registrar la comprobación manual de la build exportada. Esta lista no sustituye la ejecución de las pruebas: cada resultado debe marcarse solo después de observarlo.

## Pruebas automatizadas

Ejecutar desde la raíz del proyecto con Godot 4.7.2:

```powershell
$godot = "G:\Descargas\Godot_Extraido\Godot_v4.7.2-stable_win64_console.exe"

& $godot --headless --path . -s tests/GameDataEventsTest.gd
& $godot --headless --path . -s tests/EventDialogTest.gd
& $godot --headless --path . -s tests/EventEffectsTest.gd
& $godot --headless --path . -s tests/TripSummaryTest.gd
& $godot --headless --path . -s tests/DebugPanelVisibilityTest.gd
& $godot --headless --path . -s scripts/GameDataSmokeTest.gd
& $godot --headless --path . -s scripts/Sprint4ARegressionTest.gd
```

Criterio de aprobación: cada prueba termina con código de salida 0 y su resultado PASS o mensaje de regresión completada, sin errores de script. Los warnings de escenarios negativos solo se aceptan cuando la prueba los provoca intencionalmente y termina aprobada.

## Matriz de criterios

| ID | Criterio | Evidencia esperada |
| --- | --- | --- |
| S5-9-01 | Carga y compatibilidad de datos | Datos cargados; esquema anterior compatible; selector excluye el puerto de origen. **PASS** — `GameDataSmokeTest.gd`, `GameDataEventsTest.gd` y `Sprint4ARegressionTest.gd` completados. |
| S5-9-02 | Selección de destino y economía | Ruta válida inicia; saldo insuficiente y distancia cero se rechazan sin cobro indebido. **PASS** — regresión S4A confirmó rechazo por saldo insuficiente y distancia cero, y selección válida de ruta. |
| S5-9-03 | Navegación y combustible | Pausa/reanudación conserva progreso; no hay doble cobro; saldo no baja de cero. **PASS** — `Sprint4ARegressionTest.gd` confirmó pausa/reanudación, consumo, y recuperación `ADRIFT` sin saldo negativo ni pérdida de progreso. |
| S5-9-04 | Eventos | Efectos se aplican según esquema; eventos de combate presentan opciones; el viaje se congela durante el evento y se reanuda al resolverlo. **PASS** — `GameDataEventsTest.gd`, `EventDialogTest.gd` y `EventEffectsTest.gd`, todos con 0 fallos. |
| S5-9-05 | Llegada y resumen | Puerto de origen se actualiza, destino se limpia y el resumen presenta duración, balance neto y daño al casco. **PASS** — `TripSummaryTest.gd` y `Sprint4ARegressionTest.gd`. |
| S5-9-06 | Visibilidad de depuración | Panel DEBUG FSM visible al ejecutar desde el editor y oculto en build exportada. **PASS** — comprobación visual: oculto en `PirateWorld.exe`; visible al ejecutar con F5 desde Godot. `DebugPanelVisibilityTest.gd`: PASS. |
| S5-9-07 | Exportación de Windows | El ejecutable exportado inicia y permite usar la navegación básica sin errores visibles. **PASS** — `PirateWorld.exe` se abrió directamente y mostró la interfaz de navegación con ruta, destino, ETA y controles. |

## Verificación manual de exportación

1. En Godot, confirma que el perfil de exportación **Windows Desktop (Executable)** usa la arquitectura prevista.
2. Para una prueba de distribución normal, desactiva la exportación de depuración si está disponible.
3. Exporta a una ruta nueva, por ejemplo `build/PirateWorld.exe`, para no ejecutar una build antigua.
4. Ejecuta ese archivo directamente desde el Explorador de Windows, con el editor cerrado o sin iniciar el juego desde el editor.
5. Confirma que la ventana abre y que el panel `DEBUG FSM` no aparece.
6. Ejecuta desde el editor y confirma que `DEBUG FSM` sí aparece.
7. Registra el resultado y cualquier error de ejecución.

Nota: el texto de la barra de título, como `PirateWorld (DEBUG)`, no demuestra por sí solo si la build está exportada en modo debug. La evidencia es la procedencia del ejecutable, la opción de exportación usada y la visibilidad real del panel.

## Registro de ejecución

Completar después de ejecutar las pruebas localmente:

- Fecha / versión de Godot: 2026-10-25 / Godot 4.7.2.stable.official.ed1daf0bf.
- Rama y commit probado: `feature-s5-9-regression-export-verification` / `1116b09b5e1940bb14c3ff416312a15b8a0c5253`.
- Pruebas automatizadas: **PASS** — `GameDataEventsTest.gd`, `EventDialogTest.gd`, `EventEffectsTest.gd`, `TripSummaryTest.gd`, `DebugPanelVisibilityTest.gd`, `GameDataSmokeTest.gd` y `Sprint4ARegressionTest.gd`. Las seis pruebas del bloque final terminaron con OK; las pruebas con PASS explícito reportaron 0 fallos.
- Build exportada ejecutada directamente: Sí — `PirateWorld.exe`.
- `DEBUG FSM` en editor: Visible — ejecución con F5.
- `DEBUG FSM` en ejecutable exportado: No visible — comprobación visual del ejecutable iniciado directamente.
- Navegación básica en ejecutable: PASS — ventana e interfaz de navegación visibles.
- Observaciones: Los warnings de escenarios negativos en las pruebas de eventos y regresión fueron intencionales y las pruebas finalizaron correctamente. El título de ventana `(DEBUG)` no se usó como criterio; se comprobó la visibilidad del panel.

No marcar S5-9 como completado mientras falte la ejecución local de las pruebas o la verificación real del ejecutable exportado.
