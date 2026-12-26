# NY Session Breakout 5M (MetaTrader 5)

Indicador para MT5 que replica el funcionamiento **descrito públicamente** de
["Sharks – 5m Trading Instruccional"](https://www.tradingview.com/script/z5MIaQWG/), de AndresOlave.

El script original es de acceso por invitación y su código no es público. Esta versión está escrita desde cero a
partir de la descripción, las notas de versión y el gráfico de ejemplo. No contiene código suyo ni está avalada por él.

**Solo dibuja y avisa. No abre, mueve ni cierra operaciones.**

## Instalar

1. En MT5: **Archivo → Abrir carpeta de datos** → `MQL5` → `Indicators`.
2. Copia ahí `NY_Session_Breakout_5M.mq5`.
3. Ábrelo con doble clic (se abre MetaEditor) y pulsa **F7** para compilar.
4. En MT5, abre un gráfico de **M5** y arrastra el indicador desde el **Navegador → Indicadores**.
5. Mira arriba a la izquierda: **"Nueva York HH:MM" debe coincidir con la hora real de Nueva York.** Si no
   coincide, cambia "Zona horaria del broker". Con la hora mal, todo lo demás sale mal.

El indicador necesita MT5 de escritorio. La app móvil de MT5 no admite indicadores propios, pero sí puede recibir
los avisos (activa "Notificación al móvil" y pon tu MetaQuotes ID en Herramientas → Opciones → Notificaciones).

## Cómo funciona

| Paso | Regla |
|---|---|
| Rango | Máximo y mínimo de los 30 minutos previos a la franja. Para 07:00, de 06:30 a 07:00 de Nueva York |
| Entrada | El precio supera el rango por 1 tick. BUY en el máximo, SELL en el mínimo |
| Stop | El otro extremo del rango. Esa distancia es 1R |
| Objetivo | TP 50% (+0.5R), TP1 (+1R) o TP2 (+2R) |
| Break Even | Opcional: al llegar al 80% del recorrido, el stop pasa a la entrada |
| Segunda oportunidad | Opcional: si salta el stop sin haber tocado el 80%, vale la ruptura contraria |
| Tiempo | 240 minutos para romper el rango y 240 por operación. Después marca OUT |
| Zona de valor (VZ) | Si hay una zona entre la entrada y TP1, avisa o bloquea la entrada |

## Ajustes que más vas a tocar

| Ajuste | Por defecto | Nota |
|---|---|---|
| Perfil de franjas / Franjas propias | `07:00` | Hasta 8, separadas por coma: `07:00,09:30` |
| Objetivo de cierre | TP 50% | Igual que el original |
| Acción si hay una VZ en la ruta | Bloqueo + notificación | Igual que el original |
| Dinero a arriesgar por operación | 100 | En la moneda de tu cuenta. Calcula los lotes |
| Ticks de rompimiento | 1 | Súbelo si ves muchas rupturas falsas |
| Si una vela toca TP y STOP a la vez | Cuenta TP | Igual que el original, y es optimista. "Cuenta STOP" es más prudente |

## Qué es exacto y qué es aproximado

- **Exacto según lo publicado:** rango, entrada, stop, objetivos, Break Even, tiempos, franjas y métricas.
- **Zonas de valor, aproximado:** el autor no publica todos los parámetros. Los míos (pivote interno 3, swing 20,
  altura mínima 0.10 ATR) reproducen la única zona visible en su gráfico de ejemplo. Otras pueden diferir.
- **Decisiones mías donde no hay detalle público:** una ruptura bloqueada por VZ agota esa franja, y la segunda
  oportunidad solo vale mientras el rango siga vigente.
- **No incluido:** perfiles Lite/PRO, que solo existen por los límites de TradingView.

## Qué se comprobó y qué falta

**Falta:** compilarlo en MetaEditor y verlo en un gráfico real. No fue posible en el entorno donde se escribió. Si
F7 muestra algún error, hace falta el texto exacto para corregirlo.

**Comprobado** traduciendo el código a C++ y ejecutándolo contra un MT5 simulado:

- Operación de ejemplo del autor (oro, 16 de diciembre, 07:00): misma dirección, entrada, stop, objetivos, hora de
  salida, zona y aviso.
- 25 operaciones de su registro publicado, con precios de oro de Kraken: 22 coinciden en dirección y resultado. Las
  otras 3 no; la fuente de precios es distinta.
- Un segundo motor escrito aparte en Python: 72 configuraciones y 18.121 operaciones sin diferencias (sin zonas de
  valor).
- Simulación en vivo contra historial: mismas operaciones en 4 configuraciones.
- Cambios de horario de Nueva York y Europa, de 2010 a 2031.

Nada de esto demuestra que la estrategia sea rentable.

## Límites del registro

- Supone que entras exactamente en el nivel. No descuenta spread, comisión ni deslizamiento.
- OUT suma 0R, como en el original. El panel muestra aparte cuánto iba ganando o perdiendo en ese momento.
- "Orden dudoso" cuenta las operaciones en las que una vela tocó dos niveles y el orden se tuvo que suponer.
- Los precios de cada broker difieren: las señales pueden no coincidir con las de TradingView.

## Leerlo desde un Expert Advisor

`CopyBuffer` sobre `iCustom`: 0 = BUY, 1 = SELL, 2 = entrada, 3 = stop, 4 = objetivo. Sin señal, `EMPTY_VALUE`.
