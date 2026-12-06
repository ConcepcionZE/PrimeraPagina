# Resultados y revisión final (fase 5)

Todos los números salen de ejecuciones reales de este repositorio; los archivos están en `data/research/`.

# Actualización del 2026-12-06: dirección como pregunta de sí/no (opción A)

## Lo primero: sigue sin superar a mantener BTC, y la opción A no resolvió el problema

| Prueba | Periodo (UTC) | Estrategia | Mantener BTC | Operaciones | Veredicto |
|---|---|---|---|---|---|
| Jev, pregunta sí/no (v2), velas de 1 h, 5 símbolos | 2026-11-08 16:00 a 2026-12-06 02:00 | 0,00 % | −42,85 % | 0 | Sin operaciones: no es evidencia |
| Jev, pregunta vieja de tres opciones (v1), mismas velas y misma llamada | igual | 0,00 % | −42,85 % | 0 | Sin operaciones: no es evidencia |

Los 5 símbolos son BTC y los cuatro finalistas de mayor capitalización (ETH, SOL, BNB, LINK). Todo el periodo es
posterior al corte supuesto de Jev (2026-10-22). Comisiones y slippage incluidos.
Archivos: `backtest_jev_1h_yesno_2026-12-06.json` (resultado) y
`jev_decisions_1h_yesno_2026-11-08_to_2026-12-06.json` (las 3 295 respuestas, para repetir el análisis sin
nuevas llamadas). Se reproduce con
`python -m reflexbot model-backtest --provider jev --tf 1h --symbols BTC/USDT,ETH/USDT,SOL/USDT,BNB/USDT,LINK/USDT --compare-legacy`.

## Las dos preguntas sobre las mismas velas

| Medida | Sí/no (v2) | Tres opciones (v1) |
|---|---|---|
| Respuestas | 3 290 | 3 290 |
| Probabilidad máxima a favor de subir | 0,58 | 0,62 |
| Llamadas `long` por encima de 0,80 | 0 | 0 |
| Llamadas `long` / `short` / `neutral` | 656 / 2 458 / 176 | 378 / 1 749 / 1 163 |
| Brier (decir siempre 50 % da 0,25) | 0,2442 | 0,2465 |
| Acierto direccional | 55,7 % | 57,2 % |
| AUC: distingue subidas de bajadas (0,50 = moneda) | 0,489 | 0,502 |
| Ventanas de 12 h que subieron tras una llamada direccional | 37,9 % | 38,1 % |

En la pregunta de sí/no, `p_up` nunca salió del rango 0,28 a 0,58.

## Lectura

1. **La opción A no resolvió el problema.** Cambiar el formato de la pregunta no cambió lo que Jev sabe. Con dos
   opciones el 0,80 sigue igual de lejos: la respuesta más alcista fue 0,58.
2. **El 55,7 % de acierto y el Brier por debajo de 0,25 engañan.** Jev se inclinó a la baja en casi todas las
   velas (2 458 de 3 290 llamadas `short`) en un periodo en que solo el 38 % de las ventanas de 12 h subió.
   Decir siempre "baja" habría acertado alrededor del 62 %, más que Jev.
3. **No distingue momentos.** Un AUC de 0,489 significa que sus respuestas más alcistas no anticiparon más
   subidas que las más bajistas. Con las dos preguntas es una moneda.
4. **Bajar el umbral no lo arregla.** Sin capacidad de distinguir, ningún umbral separa buenas entradas de
   malas. Solo cambiaría cuántas veces se pagan 0,52 % de costos de ida y vuelta.
5. **El régimen de Jev no vio la caída.** En una caída del 43 % marcó `mean_reverting` en 3 042 de 3 295 velas
   y `crisis` en solo 27. El sistema igual se mantuvo fuera porque `reflex_confidence` nunca llegó a 0,60 y la
   pausa estuvo activa en el 100 % de las velas. Pero la protección por `crisis` depende hoy del juicio de Jev.
6. **Como infraestructura sigue impecable:** 0 fallos en 3 295 llamadas; latencia p50 189 ms, p95 244 ms,
   máximo 731 ms, con plazo de 2 000 ms. En esta prueba cada llamada llevaba las dos preguntas, así que en
   producción la latencia debería ser igual o menor.

## Evidencia acumulada sobre Jev como pronosticador de dirección

| Ventana | Pregunta | Respuestas | Acierto | Brier | Llamadas > 0,80 |
|---|---|---|---|---|---|
| 2026-10-22 a 2026-11-10, 7 símbolos | tres opciones | 3 143 | 49,5 % | 0,2605 | 0 |
| 2026-11-08 a 2026-12-06, 5 símbolos | tres opciones | 3 290 | 57,2 % | 0,2465 | 0 |
| 2026-11-08 a 2026-12-06, 5 símbolos | sí/no | 3 290 | 55,7 % | 0,2442 | 0 |

Las dos ventanas solo se solapan unas 50 horas. Ambas son ventas generalizadas, así que sigue siendo un solo
tipo de mercado.

## Qué cambia en "qué puede estar mal"

- **El punto 1 (la premisa) gana peso.** Dos ventanas y dos formatos de pregunta dan lo mismo: Jev no
  distingue la dirección a 12 horas con este snapshot.
- **El punto 5 queda descartado como causa principal.** El formato de tres opciones no era lo que impedía
  operar.
- **Sigue abierto el punto 4 (el diseño del estado).** Puede que el snapshot no le dé a Jev lo que necesita.
  Es la única hipótesis que podría cambiar el resultado sin cambiar de modelo.
- **Nuevo:** el horizonte de 12 velas se solapa y los cinco símbolos se mueven juntos. Las 3 290 respuestas
  equivalen a muchas menos observaciones independientes, quizá un par de cientos. La conclusión "no distingue"
  es firme para este periodo, pero no para siempre.
- **Nuevo:** el clasificador de régimen de la capa de investigación etiquetó la caída como `risk_off` y no como
  `crisis`, porque las stablecoins cayeron 4,48 % y la regla pide 5 %. No lo ajusté después de ver el dato.

# Revisión original del 2026-11-10

## Lo primero: ninguna estrategia supera a mantener BTC

| Prueba | Periodo | Estrategia | Mantener BTC | Operaciones | Veredicto |
|---|---|---|---|---|---|
| Reglas en código, velas de 4 h, walk-forward, 6 tramos | 2026-09-01 a 2026-10-31 | −5,47 % | −0,31 % | 4 (0 ganadoras) | **No supera a BTC** |
| Reglas en código, velas diarias, walk-forward, 6 tramos | 2025-09-17 a 2026-09-11 | 0,00 % | −34,29 % | 0 | Sin operaciones: no es evidencia |
| Jev, velas de 1 h, 3 símbolos, después de su fecha de corte | 2026-10-22 a 2026-11-10 | 0,00 % | −10,89 % | 0 | Sin operaciones: no es evidencia |
| Jev, velas de 1 h, 7 símbolos, después de su fecha de corte | 2026-10-22 a 2026-11-10 | 0,00 % | −10,89 % | 0 | Sin operaciones: no es evidencia |

Comisiones (0,26 % taker de Kraken) y slippage incluidos en todo. Quedarse fuera mientras BTC cae no es una
ventaja: es no haber operado. La única prueba con operaciones reales perdió contra BTC.

Archivos: `backtest_rules_4h.json`, `backtest_rules_1d.json`, `backtest_jev_1h.json`,
`backtest_jev_1h_universe.json`.

## Qué mostró Jev en 3 143 decisiones

| Medida | Valor |
|---|---|
| Fallos (errores o fuera de plazo) | 0 |
| Latencia | p50 191 ms; p95 236 ms; máximo 480 ms (plazo: 2 000 ms) |
| Decisiones `long` / `short` / `neutral` | 267 / 1 407 / 1 469 |
| Acierto direccional a 12 velas (1 613 llamadas) | 49,5 % |
| Brier | 0,2605 (decir siempre 50 % da 0,25) |
| Tramo de confianza 0,6–0,8 (453 llamadas) | confianza media 0,651; acierto real 48,3 % |
| Probabilidad máxima asignada a `long` | 0,62 |
| Llamadas `long` con `setup_quality >= 2` | 1 |
| Régimen `mean_reverting` | 3 068 de 3 143 |
| Velas con confianza del REFLEX ≥ 0,60 | 117 de 3 143 |

Lectura:
1. **Como infraestructura funciona**: rápido, sin fallos y siempre dentro del esquema.
2. **Como pronosticador de dirección no mostró habilidad** en esta muestra. Sus probabilidades fueron peores
   que una moneda y estuvo sobreconfiado en el tramo alto.
3. **Con los umbrales de partida el sistema no puede operar con Jev.** Nunca pasó de 0,62 en `long`, y el
   umbral es 0,80. La pausa por confianza menor a 0,60 se activó en el 96 % de las velas.

Diagnóstico en muestra (`jev_threshold_sensitivity_insample.json`; no es walk-forward ni evidencia): incluso
bajando la confianza a 0,55, la calidad a 1 y quitando el piso de 0,60, salen 4 operaciones y +0,60 %. Es
ruido. No cambié ningún umbral: son los valores de partida del dueño y cambiarlos mirando esta misma muestra
sería sobreajuste.

## Revisión final

**¿La ventaja es orgánica o viene de incentivos?** No hay ventaja medida. En los finalistas, el valor que
llega al tenedor es bajo: SOL devuelve 1,9 M USD de 17,5 M de comisiones mientras emite mucho más de lo que
quema, y la quema de BNB sigue una fórmula de precio y bloques, no ingresos.

**¿El catalizador ya está en el precio?** Probablemente sí en los conocidos: Glamsterdam lleva meses
anunciado y retrasado, y la quema de BNB es trimestral y pública. Alpenglow no tiene fecha.

**¿El valor llega al token?** Poco y de forma indirecta en los seis. XMR no tiene flujo alguno.

**¿Sobrevive a costos y slippage?** La única estrategia que operó (reglas, 4 h) pagó 73,63 USDT en comisiones
en 4 operaciones y perdió 5,47 %. Con 0,52 % de costo de ida y vuelta, una ventaja pequeña no sobrevive.

**¿Algún límite duro quedó en manos de un modelo?** No. Verificado con pruebas:
- El `risk_state` efectivo es el peor entre el del modelo y el calculado en código.
- El kill switch, la pérdida diaria, el tope de posiciones, el apalancamiento y el riesgo por operación
  están en `risk.py`, que no llama a ningún modelo.
- Una política no puede contener límites de riesgo y el bucle nocturno no puede promover nada.
- Si el modelo no responde, la vela se salta; frenar una orden nunca espera a un modelo.

**¿Sesgo de anticipación, fugas o fallos sin probar?**
- Causalidad probada: cambiar datos futuros no altera ninguna decisión pasada; el snapshot rechaza velas
  que cierran después de su marca de tiempo; las órdenes se ejecutan en la apertura de la vela siguiente.
- Fuga de memoria del modelo: el replay de un modelo falla si se le dan datos anteriores a su corte.
- Sesgo de supervivencia: sí existe. El universo son los pares que Kraken lista hoy.
- Sin probar: el adaptador live contra Kraken real, Haiku contra la API real, Telegram contra la API real,
  `docker compose up` (no hay daemon de Docker en este entorno; el archivo se validó con `docker compose config`),
  comportamiento con libro de órdenes histórico (no existe en backtest, así que `toxic_flow` fue nulo).

**Fallo real encontrado y corregido durante la construcción**: el chequeo de desfase de reloj contaba como
desfase el tiempo que tardaban los feeds. El sistema no operó (comportamiento seguro), pero el diagnóstico
era falso. Corregido en `runner.py` con prueba de regresión.

## WHAT COULD I BE WRONG ABOUT?

1. **La premisa entera.** Puede que un modelo de decisión general mirando 20 indicadores horarios no pueda
   predecir la dirección a 12 horas. 49,5 % de acierto en 1 613 llamadas apunta a eso. Si es así, ninguna
   calibración lo arregla y el REFLEX debería juzgar otra cosa (por ejemplo, calidad de ejecución o régimen),
   no dirección.
2. **La muestra de Jev es de 19 días y un solo régimen** (venta generalizada). Los horizontes de 12 velas se
   solapan, así que las 1 613 llamadas equivalen a muchas menos observaciones independientes. La conclusión
   "sin habilidad" puede ser tan frágil como lo sería una conclusión "con habilidad".
3. **La fecha de corte de Jev es una suposición.** Usé su fecha de lanzamiento. Si se reentrena de forma
   continua, la guarda no protege.
4. **El diseño del estado.** Quizá el snapshot no le da a Jev lo que necesita (no hay libro histórico, ni
   funding, ni contexto entre activos). Un mal resultado puede ser culpa de mis preguntas y no del modelo.
5. **Los umbrales de partida pueden ser incompatibles con una pregunta de tres opciones.** Exigir más de 0,80
   en una de tres respuestas es mucho más duro que en una de dos. Puede que el esquema deba cambiar antes
   que el umbral.
6. **Las reglas en código pueden estar simplemente mal hechas.** Cuatro operaciones no distinguen una mala
   idea de mala suerte.
7. **El modelo de slippage en backtest es una estimación** (3 pb base más impacto por participación). En
   pares poco líquidos como AVAX o LINK contra USDT el costo real puede ser mayor.
8. **Los datos fundamentales vienen de agregadores** (CoinGecko, DefiLlama), no de las cadenas. Un error de
   clasificación ahí cambia los múltiplos. La macro viene de prensa, no de la Fed ni del BLS directamente.
9. **Los niveles de invalidación son arbitrarios** (20 % bajo el precio). No están probados.
10. **El régimen puede girar rápido.** Si el IPC de octubre salió bajo, la lectura risk-off de hoy envejece
    en horas, y no pude confirmar ese dato.

Prefiero un sistema que sobrevive a uno que parece rentable: este, tal como está, sobrevive porque casi no
opera. Eso es seguro, pero todavía no es una estrategia.
