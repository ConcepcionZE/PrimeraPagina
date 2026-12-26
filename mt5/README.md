# NY Session Breakout 5M (MetaTrader 5)

Indicador para MT5 que replica el funcionamiento **descrito públicamente** de
["Sharks – 5m Trading Instruccional"](https://www.tradingview.com/script/z5MIaQWG/), de AndresOlave.

El script original es de acceso por invitación y su código no es público. Esta versión está escrita desde cero a
partir de la descripción, las notas de versión y el gráfico de ejemplo. No contiene código suyo ni está avalada por él.

**Solo dibuja y avisa. No abre, mueve ni cierra operaciones.**

## Instalar

**Automático (Windows).** Descarga `Instalar_en_MT5.bat` y `NY_Session_Breakout_5M.mq5` en la misma carpeta y haz
doble clic en el `.bat`. El instalador:

1. Busca tu MetaTrader 5. Si tienes varios, te pregunta en cuál.
2. Crea la carpeta `MQL5\Indicators\NY_Session_Breakout` y copia ahí el indicador.
3. Lo compila con tu MetaEditor y te dice si salió bien. Si hay errores, copia el informe al portapapeles.

No usa internet ni permisos de administrador, y no borra archivos tuyos: si había una versión distinta, la guarda con
su fecha. Windows puede avisar de que el editor es desconocido, porque el archivo no lleva firma digital.

**A mano.** En MT5, **Archivo → Abrir carpeta de datos** → `MQL5` → `Indicators`. Crea la carpeta
`NY_Session_Breakout`, copia dentro el `.mq5`, ábrelo con doble clic y pulsa **F7** en MetaEditor.

**Después, en MT5:**

1. Abre un gráfico de **M5**.
2. En el **Navegador** (Ctrl+N), clic derecho en **Indicadores → Actualizar**, abre la carpeta
   `NY_Session_Breakout` y arrastra el indicador al gráfico.
3. Mira arriba a la izquierda: **"Nueva York HH:MM" debe coincidir con la hora real de Nueva York.** Si no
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

**Falta:** compilarlo en MetaEditor y verlo en un gráfico real, y probar el instalador en un Windows con MetaTrader. No
fue posible en el entorno donde se escribió. Si aparece algún error, hace falta el texto exacto para corregirlo.

**Comprobado contra la referencia oficial de MQL5:** las 56 funciones y 71 constantes de la plataforma que usa el
indicador existen, y cada llamada lleva el número correcto de argumentos. Esta revisión encontró una incompleta
(`TextSetFont`) que impedía compilar la primera versión; ya está corregida.

**Comprobado en el instalador:** 16 situaciones con carpetas de MT5 y un MetaEditor simulados (varios MT5, ninguno,
portátil, errores de compilación, MetaEditor ya abierto o sin respuesta). Se ejecutó con PowerShell 7.4; con la 5.1,
la que trae Windows, solo se comprobó que existen los comandos y opciones que usa.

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

El nombre incluye la carpeta: `iCustom(_Symbol, PERIOD_M5, "NY_Session_Breakout\\NY_Session_Breakout_5M")`.

`CopyBuffer`: 0 = BUY, 1 = SELL, 2 = entrada, 3 = stop, 4 = objetivo. Sin señal, `EMPTY_VALUE`.
