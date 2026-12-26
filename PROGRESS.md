# PROGRESS

Leer este archivo primero en cada sesión nueva. Última actualización: 2026-12-06.

## Estado en una línea
Sistema completo en **paper**, probado de punta a punta con Kraken y Jev reales. Ninguna estrategia supera
todavía a mantener BTC. La dirección ya se pregunta como sí/no (opción A), pero Jev sigue sin distinguir subidas
de bajadas (AUC 0,489), así que el sistema no opera. Las seis tesis de investigación quedaron invalidadas en la
caída de noviembre y diciembre. Live bloqueado a la espera de tu aprobación.

## Qué está hecho

### Implementado y probado (84 pruebas automáticas, `python -m pytest -q`)
| Parte | Rutas |
|---|---|
| Motor de estado causal y chequeos de salud de datos | `src/reflexbot/state_engine.py` |
| Capa de riesgo dura y kill switch persistente | `src/reflexbot/risk.py`, `config/risk.yaml` |
| Compuerta, política versionada y tamaño por Kelly | `src/reflexbot/gate.py` |
| REFLEX: interfaz, latencia y plazo | `src/reflexbot/reflex/base.py` |
| Esquema tipado y compilación por finalista | `src/reflexbot/reflex/schema.py`, `config/schemas/` |
| Broker de paper con comisiones, slippage, liquidez y fallos | `src/reflexbot/exchange/paper.py` |
| Backtest walk-forward contra BTC y guarda de fecha de corte | `src/reflexbot/backtest.py` |
| Calibración (Brier, fiabilidad, calibrador) | `src/reflexbot/calibration.py` |
| Diario, políticas con promoción humana y rollback | `src/reflexbot/journal.py`, `src/reflexbot/policy_store.py` |
| Bucle nocturno | `src/reflexbot/nightly.py` |
| Runner 24/7, alertas, compuerta de live, CLI | `src/reflexbot/runner.py`, `alerts.py`, `live_gate.py`, `cli.py` |

### Ejecutado contra servicios reales
| Qué | Resultado |
|---|---|
| Datos de Kraken por ccxt (velas, libro, hora) | Funciona |
| Jev (`api.typesafe.ai`) | 6 438 llamadas en dos ventanas, 0 fallos, p50 unos 190 ms |
| Ciclo de paper completo (`run --once`) | 3 decisiones, 0 órdenes (Jev bajista y con poca confianza) |
| Backtests walk-forward de reglas (4 h y diario) | Ver `docs/REVIEW.md` |
| Replay de Jev posterior a su corte (1 h, 7 símbolos, tres opciones) | 0 operaciones; ver `docs/REVIEW.md` |
| Replay de Jev con la pregunta sí/no y la vieja en la misma llamada (1 h, 5 símbolos, 2026-11-08 a 12-06) | 0 operaciones; BTC −42,85 %; AUC 0,489 y 0,502; ver `docs/REVIEW.md` |
| Recolector de investigación | `data/research/snapshot_2026-11-10T1705Z.json` y `snapshot_2026-12-06T0252Z.json` |
| Revisión nocturna sobre el diario real | Corre; sin propuesta (faltan decisiones resueltas) |

### Simulado (no es real)
- Todas las órdenes: broker de paper. No se envió ninguna orden a Kraken.
- Slippage en backtest: modelo estimado. En paper en vivo el fill recorre el libro real.
- `toxic_flow` en backtest: nulo, porque no hay libro histórico.

### Escrito pero no ejecutado contra el servicio real
- Adaptador de Claude Haiku 5.5: no hay clave de Anthropic en el entorno. Probado con un cliente falso.
- Telegram: no hay token. Probado con una sesión falsa.
- `docker compose up`: este entorno no tiene daemon de Docker. El archivo se validó con `docker compose config`.
- Adaptador `KrakenLive`: bloqueado por la compuerta; nunca se construyó.

### Bloqueado
| Qué | Falta |
|---|---|
| Runtime 24/7 | Un servidor con Docker. Esta sesión es el taller, no el runtime, y su contenedor se recicla. |
| Órdenes reales | Tu aprobación explícita, clave de Kraken solo de trading y conectar `KrakenLive` al runner. |
| Alertas a Telegram | Token del bot y chat id en `.env`. |
| Universo más amplio (AAVE, UNI, HYPE…) | Que aceptes USD como moneda de cotización; Kraken casi no tiene pares USDT. |

## Qué sigue
1. **Decisión del dueño: qué juzga el REFLEX.** La opción A (sí/no) ya se probó y no cambió nada. Quedan tres
   caminos:
   - a. Enriquecer el snapshot (funding, BTC como referencia para las altcoins, contexto entre activos) y volver
     a medir fuera de muestra. Son otras ~3 300 llamadas a Jev, y es la única hipótesis que podría cambiar el
     resultado sin cambiar de modelo.
   - b. Que el REFLEX deje de predecir dirección: la dirección la dan reglas en código y Jev juzga solo la
     calidad del setup, el flujo tóxico y el riesgo. Las reglas tampoco superan a BTC todavía (4 operaciones).
   - c. Desplegar tal cual como prueba de estabilidad. No operará.
2. **Régimen efectivo = el peor entre el de Jev y uno calculado en código**, igual que ya se hace con
   `risk_state`. Jev marcó la caída del 43 % como `mean_reverting`. Hace falta que el dueño fije la regla de
   `crisis` en código antes de implementarlo.
3. Desplegar el paper en un servidor (`docs/RUNBOOK.md`). Con la configuración actual solo probaría estabilidad.
4. Investigar largos nuevos solo cuando se cumplan los criterios de `docs/RESEARCH.md`. Hoy no hay tesis vigentes.
5. Rehacer el replay de Jev cuando haya datos de otro tipo de mercado, no solo ventas generalizadas.
6. Verificar concentración de tenedores y calendarios de desbloqueo con fuentes primarias.

## Registro de decisiones

| Fecha | Decisión | Razón |
|---|---|---|
| 2026-11-10 | Kraken spot, 10 000 USDT de paper, sin monedas prohibidas, REFLEX con Jev | Respuestas del dueño |
| 2026-11-10 | Python con ccxt, pydantic, SQLite; un solo paquete `reflexbot` con CLI | Sin scripts sueltos; ccxt lo pide el encargo |
| 2026-11-10 | Añadí al entorno los hosts de Kraken, CoinGecko, DefiLlama y la documentación de TypeSafe | El proxy los bloqueaba; sin ellos no había datos reales ni referencia de la API |
| 2026-11-10 | La API de Jev se implementó leyendo `docs.typesafe.ai`, no de memoria | Regla: no inventar una API |
| 2026-11-10 | `direction_confidence` = probabilidad de la dirección elegida; la `confidence` de Jev se guarda aparte | La documentación de Jev dice que su `confidence` mide concentración, no acierto |
| 2026-11-10 | `risk_state` efectivo = el peor entre el del modelo y el del código | Ningún límite puede depender de un modelo |
| 2026-11-10 | Corte de Jev = fecha de lanzamiento (2026-10-22) | TypeSafe no publica el corte de entrenamiento; es una cota segura |
| 2026-11-10 | Sin testnet: paper sobre datos reales y `validate=true` antes de live | Kraken no tiene testnet de spot |
| 2026-11-10 | El tope de 2x queda en 1x efectivo | En spot no se puede pedir prestado |
| 2026-11-10 | Universo = BTC más 6 finalistas con par USDT | El dueño eligió USDT; Kraken tiene solo 44 pares USDT |
| 2026-11-10 | El titular de un backtest sin operaciones dice "sin operaciones", no "supera" | Quedarse fuera en un mercado bajista no es ventaja |
| 2026-11-10 | La pausa por baja confianza avisa al entrar y al salir del estado, no en cada vela | Con Jev se activaba en el 96 % de las velas: sería ruido |
| 2026-11-10 | Corregido el chequeo de desfase de reloj | Contaba la demora de los feeds como desfase (fallo real en la primera ejecución) |
| 2026-11-10 | No cambié los umbrales de partida pese a que Jev nunca los alcanza | Son del dueño, y ajustarlos sobre la misma muestra sería sobreajuste |
| 2026-11-10 | No usé subagentes | El trabajo no tenía partes paralelas que justificaran el costo |
| 2026-11-10 | Las pruebas se escribieron junto al código, no estrictamente antes | Se anota para no afirmar un "test-first" que no fue literal |
| 2026-12-06 | La dirección pasa a ser una pregunta de sí/no (`p_up`, esquema v2); el código deriva long/short/neutral | El dueño eligió la opción A. Con tres opciones, 0,80 era inalcanzable (máximo de Jev en `long`: 0,62) |
| 2026-12-06 | `reflex_confidence` con dos opciones = `2·max − 1` | Es la fórmula de concentración que documenta Jev; un Noul no trae `confidence` aparte |
| 2026-12-06 | En el replay, la pregunta vieja va en la misma llamada que la nueva | Compara ambas sobre las mismas velas sin pagar el doble de llamadas |
| 2026-12-06 | Replay de 5 símbolos (BTC y los 4 finalistas de mayor capitalización) en unos 27 días | Kraken solo entrega las últimas 720 velas de 1 h; 5 símbolos son unas 3 300 llamadas, lo acordado con el dueño |
| 2026-12-06 | Las seis tesis quedan invalidadas y sus niveles no se mueven | Las seis cerraron debajo de su nivel entre el 20 nov y el 4 dic; bajar el nivel sería reescribir una tesis fallida |
| 2026-12-06 | Una tesis invalidada ya no revive si el precio vuelve a subir | Antes el código solo miraba el precio actual: una tesis rota podía volver a habilitar entradas sola |
| 2026-12-06 | No cambié la regla de `crisis` del clasificador de régimen pese a quedarse corta | Ajustarla después de ver un solo dato sería sobreajuste; queda anotada como debilidad |
| 2026-12-06 | El informe de `model-backtest` incluye AUC además de Brier y acierto | En un mercado que va en una sola dirección, Brier y acierto premian inclinarse hacia ese lado; el AUC mide si el modelo distingue momentos |
| 2026-12-06 | No bajé el umbral de 0,80 tras el resultado | Con AUC de 0,489 ningún umbral separa buenas entradas de malas; bajarlo solo multiplicaría costos |

## Aparte: indicador para MetaTrader 5
`mt5/` contiene un indicador MQL5 independiente del agente (ruptura de rango por franjas de Nueva York). Guía en
`mt5/README.md`; `mt5/Instalar_en_MT5.bat` lo copia y compila en el MT5 del usuario. No comparte código ni riesgo con
`src/reflexbot`. Pendiente: que el usuario confirme la compilación en su MetaEditor.
