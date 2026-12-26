//+------------------------------------------------------------------+
//|                                       NY_Session_Breakout_5M.mq5 |
//|  Session range breakout (New York time) with value zones, trade  |
//|  management and an auditable trade log.                          |
//|                                                                  |
//|  Independent MQL5 implementation written from the PUBLIC         |
//|  description, release notes and example chart of the TradingView |
//|  script "Sharks - 5m Trading Instruccional" by AndresOlave       |
//|  (https://www.tradingview.com/script/z5MIaQWG/). That script is  |
//|  invite-only: none of its source code was seen or copied, and    |
//|  this file is not affiliated with or endorsed by its author.     |
//|                                                                  |
//|  It draws and alerts only. It never sends, changes or closes     |
//|  orders.                                                         |
//+------------------------------------------------------------------+
#property copyright   "Independent implementation - educational use"
#property link        "https://www.tradingview.com/script/z5MIaQWG/"
#property version     "1.00"
#property description "Ruptura del rango de 30 minutos previo a cada franja horaria de Nueva York."
#property description "Entrada, stop, TP 50% / TP1 / TP2, break even, zonas de valor y registro en R."
#property description "Graficos M1 y M5. Solo dibuja y avisa: no abre operaciones."
#property indicator_chart_window
#property indicator_buffers 5
#property indicator_plots   2
#property indicator_label1  "BUY"
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrDodgerBlue
#property indicator_width1  2
#property indicator_label2  "SELL"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrOrangeRed
#property indicator_width2  2

//+------------------------------------------------------------------+
//| Enumerations (the comments are the texts shown in the dialog)    |
//+------------------------------------------------------------------+
enum ENUM_PROFILE
  {
   PROFILE_CUSTOM,      // Personalizado (usa la lista de abajo)
   PROFILE_XAU,         // XAUUSD: 07:00, 21:00
   PROFILE_NASDAQ,      // Nasdaq: 09:30, 10:30
   PROFILE_RUSSELL,     // Russell: 02:00 07:00 09:30 19:00 20:00 20:30 21:00
   PROFILE_JP225,       // JP225: 18:00, 19:00, 20:00
   PROFILE_CRYPTO_ASIA, // Cripto Asia: 20:30, 21:30
   PROFILE_CRYPTO_EU    // Cripto Europa: 03:30, 04:30
  };
enum ENUM_SERVER_TZ
  {
   TZ_AUTO,             // Automático (compara el reloj del broker con GMT)
   TZ_US_DST,           // GMT+2 / +3 con cambio de hora de EE.UU.
   TZ_EU_DST,           // GMT+2 / +3 con cambio de hora de Europa
   TZ_FIXED             // Desfase fijo todo el año (minutos, abajo)
  };
enum ENUM_TARGET
  {
   TARGET_TP50,         // TP 50% (+0.5R)
   TARGET_TP1,          // TP1 (+1R)
   TARGET_TP2           // TP2 (+2R)
  };
enum ENUM_TIE_RULE
  {
   TIE_AUTO,            // Automático (extremo más cercano primero)
   TIE_COLOR,           // Por color de vela
   TIE_STOP,            // Cuenta STOP (conservador)
   TIE_TP               // Cuenta TP (optimista)
  };
enum ENUM_VZ_ACTION
  {
   VZ_OFF,              // Sin restricción
   VZ_NOTIFY,           // Solo notificación
   VZ_BLOCK             // Bloqueo + notificación
  };
enum ENUM_VZ_ENGINE
  {
   VZ_ENGINE_M5,        // Filtro #1: estructura de M5 (interna + swing)
   VZ_ENGINE_M30        // Filtro #2: estructura de M30 confirmada
  };
enum ENUM_PERIOD_STATS
  {
   STATS_ALL,           // Todo el historial
   STATS_DAY,           // Hoy (NY)
   STATS_WEEK,          // Esta semana (NY)
   STATS_PREV_MONTH,    // Mes anterior (NY)
   STATS_LAST_N,        // Últimos N días
   STATS_FROM_DATE      // Desde una fecha fija
  };
enum ENUM_PANEL_CORNER
  {
   PANEL_RIGHT_UPPER,   // Arriba derecha
   PANEL_LEFT_UPPER,    // Arriba izquierda
   PANEL_RIGHT_LOWER,   // Abajo derecha
   PANEL_LEFT_LOWER     // Abajo izquierda
  };

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "1 · Franjas (hora de Nueva York)"
input ENUM_PROFILE      InpProfile        = PROFILE_CUSTOM; // Perfil de franjas
input string            InpSessions       = "07:00";        // Franjas propias, separadas por coma (máx. 8)
input ENUM_SERVER_TZ    InpServerTZ       = TZ_AUTO;        // Zona horaria del broker
input int               InpServerFixedMin = 0;              // Desfase fijo del broker respecto a GMT (minutos)

input group "2 · Operativa"
input ENUM_TARGET       InpTarget         = TARGET_TP50;    // Objetivo de cierre
input bool              InpProtect        = false;          // Mover el stop a la entrada (Break Even)
input double            InpBEPercent      = 80.0;           // Break Even: % del recorrido al objetivo (0.1-100)
input bool              InpProtectTP1     = false;          // Con TP2: stop a TP1 al llegar a +1.25R
input bool              InpSecondChance   = false;          // Segunda oportunidad en dirección contraria
input double            InpRiskMoney      = 100.0;          // Dinero a arriesgar por operación (1R)

input group "3 · Historial y dibujo"
input int               InpHistoryDays    = 100;            // Días de historial a evaluar (1-1000)
input int               InpDrawDays       = 5;              // Días con cajas dibujadas (0-60)
input int               InpBoxBars        = 12;             // Ancho de las cajas (velas de 5 min)
input color             InpStopColor      = C'242,54,69';   // Color de la caja STOP
input color             InpTargetColor    = C'41,98,255';   // Color de la caja objetivo
input int               InpBoxOpacity     = 20;             // Opacidad de las cajas (%)
input int               InpTextSize       = 9;              // Tamaño del texto en el gráfico

input group "4 · Registro y estadísticas"
input bool              InpShowLog        = true;           // Mostrar registro de operaciones
input int               InpLogRows        = 15;             // Filas del registro (5-60)
input ENUM_PANEL_CORNER InpLogCorner      = PANEL_RIGHT_UPPER; // Esquina del registro
input int               InpLogFontSize    = 8;              // Tamaño de letra del registro
input ENUM_PERIOD_STATS InpStatsPeriod    = STATS_ALL;      // Período que mide el registro
input int               InpStatsDays      = 20;             // N días (si aplica)
input datetime          InpStatsFrom      = D'2026.01.01 00:00'; // Fecha fija en hora NY (si aplica)

input group "5 · Zonas de valor (VZ)"
input ENUM_VZ_ACTION    InpVZAction       = VZ_BLOCK;       // Acción si hay una VZ en la ruta
input ENUM_VZ_ENGINE    InpVZEngine       = VZ_ENGINE_M5;   // Motor de zonas
input bool              InpVZShow         = true;           // Mostrar zonas
input int               InpVZPerSide      = 1;              // Zonas visibles por lado del precio (1-10)
input int               InpVZPivot        = 3;              // Pivote interno: velas a cada lado (2-20)
input int               InpVZSwing        = 20;             // Pivote swing: velas a cada lado (0 = sin swing)
input double            InpVZMinATR       = 0.10;           // Altura mínima de la zona (fracción del ATR 200)

input group "6 · Alertas"
input int               InpPreAlertMin    = 10;             // Avisar N minutos antes de la franja (0 = no)
input bool              InpAlertEntry     = true;           // Avisar BUY / SELL y avisos VZ
input bool              InpAlertManage    = true;           // Avisar % de recorrido, TP1 y stop protegido
input bool              InpAlertExit      = true;           // Avisar cierre (TP, STOP, BE, OUT)
input bool              InpAlertPopup     = true;           // Ventana emergente en MT5
input bool              InpAlertPush      = false;          // Notificación al móvil (MetaQuotes ID)
input bool              InpAlertMail      = false;          // Correo (configurado en MT5)

input group "7 · Avanzado"
input int               InpBreakTicks     = 1;              // Ticks de rompimiento para entrar (1-5000)
input int               InpTradeMaxMin    = 240;            // Tiempo máximo por operación (minutos)
input int               InpRangeValidMin  = 240;            // Tiempo máximo para romper el rango (minutos)
input ENUM_TIE_RULE     InpTieRule        = TIE_TP;         // Si una vela toca TP y STOP a la vez
input bool              InpUseM1          = true;           // Usar detalle de 1 minuto en el historial

//+------------------------------------------------------------------+
//| Constants                                                        |
//+------------------------------------------------------------------+
#define PFX            "NYSB_"
#define MAX_SESSIONS   8          // Same limit as the original: keeps the chart and the log readable
#define RANGE_SECONDS  1800       // The reference range is always the 30 minutes BEFORE the slot
#define M5_SECONDS     300
#define DAY_SECONDS    86400
#define VZ_ATR_PERIOD  200        // Long ATR: the volatility yardstick must not react to the move it judges
#define VZ_SPIKE_ATR   2.0        // Bars at least this many ATR tall are spikes, not order blocks

enum ENUM_PHASE  { PH_RANGE, PH_ARMED, PH_TRADE, PH_ARMED2, PH_DONE };
enum ENUM_RESULT { RES_OPEN, RES_TP50, RES_TP1, RES_TP2, RES_STOP, RES_BE, RES_PROT, RES_OUT, RES_BLOCKED };
enum ENUM_EVENT  { EV_NONE, EV_BUY, EV_SELL, EV_MILE, EV_TP1, EV_PROT, EV_TARGET, EV_STOP };

//+------------------------------------------------------------------+
//| Data structures                                                  |
//+------------------------------------------------------------------+
struct STrade
  {
   int               dir;        // +1 BUY, -1 SELL
   double            entry;
   double            stop0;      // Initial stop: defines 1R and never moves
   double            stop;       // Working stop: may move to entry or to TP1
   double            risk;       // Distance entry - initial stop
   double            tp1;
   double            tp2;
   double            target;
   double            mile;       // Price of the Break Even milestone
   bool              hitMile;
   bool              hitTP1;
   bool              hitProt;
   datetime          tEntry;     // Server time
   datetime          tExit;      // Server time
   ENUM_RESULT       result;
   double            r;          // Booked result in R
   double            rFloat;     // Real floating result when the time limit closes the trade
   bool              vzWarn;     // A value zone was on the path when the trade opened
   bool              ambiguous;  // The order of touches came from a rule, not from data
   bool              marked;     // Already written to the indicator buffers

   void              Reset(void)
     {
      dir=0; entry=0.0; stop0=0.0; stop=0.0; risk=0.0; tp1=0.0; tp2=0.0; target=0.0; mile=0.0;
      hitMile=false; hitTP1=false; hitProt=false;
      tEntry=0; tExit=0; result=RES_OPEN; r=0.0; rFloat=0.0;
      vzWarn=false; ambiguous=false; marked=false;
     }
  };

struct SSession
  {
   int               nyMinute;   // Slot as minutes after midnight in New York
   datetime          tStart;     // Range start (server time)
   datetime          tOpen;      // Range end = slot time (server time)
   datetime          tExpire;    // Last moment a breakout is accepted
   datetime          tEnd;       // Nothing of this session can be alive after this
   ENUM_TIMEFRAMES   tf;         // Bars used to replay it (M1 when available)
   ENUM_PHASE        phase;
   double            hi;
   double            lo;
   double            last;       // Last price fed to the engine
   datetime          barTime;    // Bar being consumed
   double            hiSeen;     // Extremes of that bar already consumed: makes live updates idempotent
   double            loSeen;
   bool              doubleTouch;// Both sides of the range broke inside one bar
   int               n;          // Trades opened (0-2)
   int               rev;        // Bumped on every visible change, drives redraws
   STrade            tr[2];

   void              Reset(void)
     {
      nyMinute=0; tStart=0; tOpen=0; tExpire=0; tEnd=0; tf=PERIOD_M1; phase=PH_RANGE;
      hi=0.0; lo=0.0; last=0.0; barTime=0; hiSeen=0.0; loSeen=0.0; doubleTouch=false; n=0; rev=0;
      tr[0].Reset();
      tr[1].Reset();
     }
  };

struct SZone
  {
   int               dir;        // +1 demand (bullish), -1 supply (bearish)
   double            top;
   double            bottom;
   datetime          tOrigin;    // Open time of the origin candle
   datetime          tMade;      // Close of the candle that broke structure: the zone exists from here on
   datetime          tEnd;       // Close of the candle that mitigated it, 0 while active
  };

//+------------------------------------------------------------------+
//| Globals                                                          |
//+------------------------------------------------------------------+
double         BufBuy[];
double         BufSell[];
double         BufEntry[];
double         BufStop[];
double         BufTarget[];

SSession       g_ses[];
SZone          g_zones[];
int            g_slots[];            // Active slots, minutes after midnight NY, ascending
int            g_firstOpen   = 0;    // First session that can still change
datetime       g_dayPtr      = 0;    // Next NY day whose sessions have to be created
ENUM_SERVER_TZ g_tzMode      = TZ_US_DST;
int            g_tzFixedSec  = 0;
bool           g_tfOK        = false;
bool           g_built       = false;
bool           g_needBuild   = true;
int            g_buildTries  = 0;
datetime       g_lastTry     = 0;
int            g_buildId     = 0;    // Identifies the current set of trade records
datetime       g_builtAt     = 0;    // Local time of the last full build
datetime       g_m1First     = 0;    // First M1 bar known at the last build
datetime       g_vzBar       = 0;
datetime       g_lastPre     = 0;
double         g_tick        = 0.0;
double         g_eps         = 0.0;
int            g_digits      = 0;
int            g_rowsDrawn   = 0;
string         g_status1     = "";
string         g_status2     = "";
string         g_slotNotice  = "";

//+------------------------------------------------------------------+
//| Time zones                                                       |
//| MT5 stores bars in broker time and does not say which DST rule   |
//| the broker follows, so every conversion goes through UTC.        |
//+------------------------------------------------------------------+
datetime MakeDate(const int year,const int mon,const int day)
  {
   MqlDateTime d;
   d.year=year; d.mon=mon; d.day=day; d.hour=0; d.min=0; d.sec=0; d.day_of_week=0; d.day_of_year=0;
   return(StructToTime(d));
  }

datetime NthSunday(const int year,const int mon,const int nth)
  {
   MqlDateTime d;
   datetime first=MakeDate(year,mon,1);
   TimeToStruct(first,d);
   int shift=(7-d.day_of_week)%7;
   return(first+(shift+7*(nth-1))*DAY_SECONDS);
  }

datetime LastSunday31(const int year,const int mon)  // Only used for March and October (31 days)
  {
   MqlDateTime d;
   datetime last=MakeDate(year,mon,31);
   TimeToStruct(last,d);
   return(last-d.day_of_week*DAY_SECONDS);
  }

bool IsUSDst(const datetime utc)
  {
   MqlDateTime d;
   TimeToStruct(utc,d);
   datetime from=NthSunday(d.year,3,2)+7*3600;   // 02:00 EST
   datetime to  =NthSunday(d.year,11,1)+6*3600;  // 02:00 EDT
   return(utc>=from && utc<to);
  }

bool IsEUDst(const datetime utc)
  {
   MqlDateTime d;
   TimeToStruct(utc,d);
   datetime from=LastSunday31(d.year,3)+3600;
   datetime to  =LastSunday31(d.year,10)+3600;
   return(utc>=from && utc<to);
  }

int ServerOffset(const datetime utc,const ENUM_SERVER_TZ mode,const int fixedSec)
  {
   if(mode==TZ_US_DST)
      return(IsUSDst(utc) ? 3*3600 : 2*3600);
   if(mode==TZ_EU_DST)
      return(IsEUDst(utc) ? 3*3600 : 2*3600);
   return(fixedSec);
  }

datetime UtcToServer(const datetime utc)
  {
   return(utc+ServerOffset(utc,g_tzMode,g_tzFixedSec));
  }

datetime ServerToUtc(const datetime srv)
  {
   datetime guess=srv-ServerOffset(srv,g_tzMode,g_tzFixedSec);
   return(srv-ServerOffset(guess,g_tzMode,g_tzFixedSec));
  }

datetime UtcToNy(const datetime utc)
  {
   return(utc-(IsUSDst(utc) ? 4*3600 : 5*3600));
  }

datetime NyToUtc(const datetime ny)
  {
   datetime asDst=ny+4*3600;
   return(IsUSDst(asDst) ? asDst : ny+5*3600);
  }

datetime ServerToNy(const datetime srv) { return(UtcToNy(ServerToUtc(srv))); }
datetime NyToServer(const datetime ny)  { return(UtcToServer(NyToUtc(ny))); }

//--- Returns true when the resolved zone changed, which invalidates every session already built
bool ResolveServerTZ(void)
  {
   ENUM_SERVER_TZ mode=InpServerTZ;
   int fixedSec=InpServerFixedMin*60;
   if(mode==TZ_AUTO)
     {
      mode=TZ_US_DST;    // Most forex/CFD brokers close the day at 17:00 New York
      fixedSec=0;
      // The tester simulates TimeGMT() as server time, and without a connection the clock is
      // unknown: in both cases measuring would give a false zero offset.
      if(MQLInfoInteger(MQL_TESTER)==0 && TerminalInfoInteger(TERMINAL_CONNECTED)!=0)
        {
         datetime utc=TimeGMT();
         int off=(int)MathRound((double)(TimeTradeServer()-utc)/1800.0)*1800;
         if(off!=ServerOffset(utc,TZ_US_DST,0))
           {
            if(off==ServerOffset(utc,TZ_EU_DST,0))
               mode=TZ_EU_DST;
            else
              {
               mode=TZ_FIXED;
               fixedSec=off;
              }
           }
        }
     }
   if(mode!=TZ_FIXED)
      fixedSec=0;
   bool changed=(mode!=g_tzMode || fixedSec!=g_tzFixedSec);
   g_tzMode=mode;
   g_tzFixedSec=fixedSec;
   return(changed);
  }

string TzText(const datetime utc)
  {
   int off=ServerOffset(utc,g_tzMode,g_tzFixedSec);
   int size=(off<0 ? -off : off);
   string s=StringFormat("GMT%s%d",(off<0 ? "-" : "+"),size/3600);
   int m=(size%3600)/60;
   if(m!=0)
      s+=StringFormat(":%02d",m);
   if(g_tzMode==TZ_US_DST)
      return(s+" (DST EE.UU.)");
   if(g_tzMode==TZ_EU_DST)
      return(s+" (DST Europa)");
   return(s+" fijo");
  }

//+------------------------------------------------------------------+
//| Session list                                                     |
//+------------------------------------------------------------------+
string SlotText(const int minute)
  {
   return(StringFormat("%02d:%02d",minute/60,minute%60));
  }

bool ParseSlots(void)
  {
   string list=InpSessions;
   switch(InpProfile)
     {
      case PROFILE_XAU:         list="07:00,21:00";                               break;
      case PROFILE_NASDAQ:      list="09:30,10:30";                               break;
      case PROFILE_RUSSELL:     list="02:00,07:00,09:30,19:00,20:00,20:30,21:00"; break;
      case PROFILE_JP225:       list="18:00,19:00,20:00";                         break;
      case PROFILE_CRYPTO_ASIA: list="20:30,21:30";                               break;
      case PROFILE_CRYPTO_EU:   list="03:30,04:30";                               break;
      default:                                                                    break;
     }
   ArrayResize(g_slots,0);
   g_slotNotice="";
   StringReplace(list,";",",");
   StringReplace(list," ","");
   string part[];
   int np=StringSplit(list,StringGetCharacter(",",0),part);
   for(int i=0; i<np; i++)
     {
      if(StringLen(part[i])==0)
         continue;
      string hm[];
      if(StringSplit(part[i],StringGetCharacter(":",0),hm)!=2)
        {
         PrintFormat("NYSB: franja no valida '%s' (usa HH:MM)",part[i]);
         return(false);
        }
      int h=(int)StringToInteger(hm[0]);
      int m=(int)StringToInteger(hm[1]);
      if(h<0 || h>23 || (m!=0 && m!=30))
        {
         PrintFormat("NYSB: franja no valida '%s' (de 00:00 a 23:30, cada 30 minutos)",part[i]);
         return(false);
        }
      int v=h*60+m;
      int n=ArraySize(g_slots);
      int pos=0;
      while(pos<n && g_slots[pos]<v)
         pos++;
      if(pos<n && g_slots[pos]==v)
         continue;
      ArrayResize(g_slots,n+1);
      for(int k=n; k>pos; k--)
         g_slots[k]=g_slots[k-1];
      g_slots[pos]=v;
     }
   if(ArraySize(g_slots)==0)
     {
      Print("NYSB: no hay ninguna franja activa");
      return(false);
     }
   if(ArraySize(g_slots)>MAX_SESSIONS)
     {
      ArrayResize(g_slots,MAX_SESSIONS);
      g_slotNotice="Se usan las primeras 8 franjas";
     }
   return(true);
  }

//--- Sessions are appended in time order, so the array stays sorted
void EnsureSessions(const datetime untilServer)
  {
   int ns=ArraySize(g_slots);
   while(NyToServer(g_dayPtr)<=untilServer)
     {
      for(int i=0; i<ns; i++)
        {
         int n=ArraySize(g_ses);
         ArrayResize(g_ses,n+1,512);
         g_ses[n].Reset();
         g_ses[n].nyMinute=g_slots[i];
         g_ses[n].tOpen   =NyToServer(g_dayPtr+g_slots[i]*60);
         g_ses[n].tStart  =g_ses[n].tOpen-RANGE_SECONDS;
         g_ses[n].tExpire =g_ses[n].tOpen+InpRangeValidMin*60;
         g_ses[n].tEnd    =g_ses[n].tExpire+InpTradeMaxMin*60;
         g_ses[n].tf      =(InpUseM1 ? PERIOD_M1 : PERIOD_M5);
        }
      g_dayPtr+=DAY_SECONDS;
     }
  }

//+------------------------------------------------------------------+
//| Value zones                                                      |
//| A close beyond a confirmed pivot breaks structure. The zone is   |
//| the wick side of the extreme candle that preceded the break.     |
//| Everything uses closed candles and is stamped with the moment it |
//| became known, so replaying history cannot look ahead.            |
//+------------------------------------------------------------------+
bool IsPivot(const MqlRates &r[],const int j,const int wing,const bool high)
  {
   for(int k=1; k<=wing; k++)
     {
      if(high)
        {
         if(r[j].high<=r[j-k].high || r[j].high<=r[j+k].high)
            return(false);
        }
      else
        {
         if(r[j].low>=r[j-k].low || r[j].low>=r[j+k].low)
            return(false);
        }
     }
   return(true);
  }

void AddZone(const MqlRates &r[],const double &atr[],const int k,const int made,const int dir,const int tfSec,int &active[])
  {
   double bodyTop=MathMax(r[k].open,r[k].close);
   double bodyLow=MathMin(r[k].open,r[k].close);
   double top,bottom;
   // The rejection often completes on the next candle, so its wick counts too. k+1 <= made,
   // therefore that candle is already closed when the zone is born.
   if(dir<0)
     {
      top=MathMax(r[k].high,r[k+1].high);
      bottom=bodyTop;
     }
   else
     {
      top=bodyLow;
      bottom=MathMin(r[k].low,r[k+1].low);
     }
   // Slivers are price noise: they would block trades without being an obstacle
   if(top-bottom<InpVZMinATR*atr[made] || top-bottom<=g_eps)
      return;
   int na=ArraySize(active);
   for(int a=0; a<na; a++)
      if(g_zones[active[a]].tOrigin==r[k].time && g_zones[active[a]].dir==dir)
         return;                       // Same zone already found by the other structure layer
   int n=ArraySize(g_zones);
   ArrayResize(g_zones,n+1,1024);
   g_zones[n].dir=dir;
   g_zones[n].top=top;
   g_zones[n].bottom=bottom;
   g_zones[n].tOrigin=r[k].time;
   g_zones[n].tMade=r[made].time+tfSec;
   g_zones[n].tEnd=0;
   ArrayResize(active,na+1,256);
   active[na]=n;
  }

void ScanBreak(const MqlRates &r[],const double &atr[],const double &pHigh[],const double &pLow[],const int i,
               const int wing,const int tfSec,int &pivHigh,int &pivLow,int &active[])
  {
   int j=i-wing;
   if(j<wing)
      return;
   if(IsPivot(r,j,wing,true))
      pivHigh=j;
   if(IsPivot(r,j,wing,false))
      pivLow=j;
   if(pivHigh>=0 && r[i].close>r[pivHigh].high)
     {
      int k=pivHigh;
      for(int q=pivHigh+1; q<i; q++)
         if(pLow[q]<pLow[k])
            k=q;
      AddZone(r,atr,k,i,1,tfSec,active);
      pivHigh=-1;                      // Each pivot can only be broken once
     }
   if(pivLow>=0 && r[i].close<r[pivLow].low)
     {
      int k=pivLow;
      for(int q=pivLow+1; q<i; q++)
         if(pHigh[q]>pHigh[k])
            k=q;
      AddZone(r,atr,k,i,-1,tfSec,active);
      pivLow=-1;
     }
  }

void BuildZones(const datetime now)
  {
   ArrayResize(g_zones,0);
   if(InpVZAction==VZ_OFF && !InpVZShow)
      return;
   ENUM_TIMEFRAMES tf=(InpVZEngine==VZ_ENGINE_M5 ? PERIOD_M5 : PERIOD_M30);
   int tfSec=PeriodSeconds(tf);
   g_vzBar=iTime(_Symbol,tf,0);
   MqlRates r[];
   datetime from=now-(InpHistoryDays+15)*DAY_SECONDS;   // Extra days so the ATR(200) is warm
   int n=CopyRates(_Symbol,tf,from,now,r);
   if(n>0 && r[n-1].time+tfSec>now)
      n--;                             // The forming candle can still change: never use it
   if(n<2*InpVZPivot+2)
      return;
   double atr[],pHigh[],pLow[];
   ArrayResize(atr,n);
   ArrayResize(pHigh,n);
   ArrayResize(pLow,n);
   double sum=0.0;
   for(int i=0; i<n; i++)
     {
      double tr=r[i].high-r[i].low;
      if(i>0)
         tr=MathMax(tr,MathMax(MathAbs(r[i].high-r[i-1].close),MathAbs(r[i].low-r[i-1].close)));
      if(i<VZ_ATR_PERIOD)
        {
         sum+=tr;
         atr[i]=sum/(i+1);
        }
      else
         atr[i]=(atr[i-1]*(VZ_ATR_PERIOD-1)+tr)/VZ_ATR_PERIOD;
      // A spike would always win the search for the extreme candle. Swapping its high and low
      // takes it out of the contest without breaking the array.
      bool spike=(r[i].high-r[i].low>=VZ_SPIKE_ATR*atr[i]);
      pHigh[i]=(spike ? r[i].low : r[i].high);
      pLow[i] =(spike ? r[i].high : r[i].low);
     }
   bool useSwing=(InpVZEngine==VZ_ENGINE_M5 && InpVZSwing>InpVZPivot);
   int active[];
   int ih=-1,il=-1,sh=-1,sl=-1;
   for(int i=0; i<n; i++)
     {
      int na=ArraySize(active);
      int w=0;
      for(int a=0; a<na; a++)
        {
         int z=active[a];
         bool gone=(g_zones[z].dir<0 ? r[i].high>g_zones[z].top : r[i].low<g_zones[z].bottom);
         if(gone)
            g_zones[z].tEnd=r[i].time+tfSec;
         else
            active[w++]=z;
        }
      ArrayResize(active,w,256);
      ScanBreak(r,atr,pHigh,pLow,i,InpVZPivot,tfSec,ih,il,active);
      if(useSwing)
         ScanBreak(r,atr,pHigh,pLow,i,InpVZSwing,tfSec,sh,sl,active);
     }
  }

bool ZoneInPath(const datetime t,const double a,const double b)
  {
   double hi=MathMax(a,b);
   double lo=MathMin(a,b);
   for(int i=ArraySize(g_zones)-1; i>=0; i--)
     {
      if(g_zones[i].tMade>t || (g_zones[i].tEnd!=0 && g_zones[i].tEnd<=t))
         continue;
      if(g_zones[i].bottom<hi && g_zones[i].top>lo)
         return(true);
     }
   return(false);
  }

//+------------------------------------------------------------------+
//| Alerts                                                           |
//+------------------------------------------------------------------+
void Notify(const string text)
  {
   string msg=_Symbol+" | "+text;
   if(InpAlertPopup)
      Alert(msg);
   if(InpAlertPush && !SendNotification(msg))
      PrintFormat("NYSB: push no enviado, error %d",GetLastError());
   if(InpAlertMail && !SendMail("NY Session Breakout "+_Symbol,msg))
      PrintFormat("NYSB: correo no enviado, error %d",GetLastError());
  }

string PriceText(const double p) { return(DoubleToString(p,g_digits)); }

string TargetName(void)
  {
   if(InpTarget==TARGET_TP50)
      return("TP 50%");
   return(InpTarget==TARGET_TP1 ? "TP1" : "TP2");
  }

string MileName(void)
  {
   return(DoubleToString(InpBEPercent,(MathAbs(InpBEPercent-MathRound(InpBEPercent))<0.05 ? 0 : 1))+"% "+TargetName());
  }

string ResultName(const ENUM_RESULT res)
  {
   switch(res)
     {
      case RES_TP50:    return("TP50");
      case RES_TP1:     return("TP1");
      case RES_TP2:     return("TP2");
      case RES_STOP:    return("STOP");
      case RES_BE:      return("BE");
      case RES_PROT:    return("TP1 P");
      case RES_OUT:     return("OUT");
      case RES_BLOCKED: return("VZ");
      default:          break;
     }
   return("ABIERTA");
  }

//--- Lots that lose about InpRiskMoney at the stop, rounded DOWN to the volume step
double LotsForRisk(const double riskDistance)
  {
   double tickValue=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tickValue<=0.0)
      tickValue=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE);
   double tickSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(tickValue<=0.0 || tickSize<=0.0 || step<=0.0 || riskDistance<=0.0)
      return(0.0);
   double perLot=riskDistance/tickSize*tickValue;
   double lots=MathFloor(InpRiskMoney/perLot/step+1e-9)*step;
   if(lots<SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN))
      return(0.0);
   return(MathMin(lots,SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX)));
  }

string LotsText(const double riskDistance)
  {
   double lots=LotsForRisk(riskDistance);
   if(lots<=0.0)
      return("lote min. supera el riesgo");
   return(DoubleToString(lots,2)+" lotes");
  }

//+------------------------------------------------------------------+
//| Trade engine                                                     |
//| Price is a path made of straight segments. Each segment asks     |
//| which level comes next, so touches are always handled in the     |
//| order in which price reaches them. History and live use exactly  |
//| the same code.                                                   |
//+------------------------------------------------------------------+
ENUM_EVENT NextEvent(const SSession &s,const double p0,const double p1,double &level)
  {
   bool up=(p1>=p0);
   bool down=(p1<=p0);
   if(s.phase==PH_ARMED || s.phase==PH_ARMED2)
     {
      bool buyOK=true;
      bool sellOK=true;
      if(s.phase==PH_ARMED2)           // The second chance only exists in the opposite direction
        {
         buyOK=(s.tr[0].dir<0);
         sellOK=(s.tr[0].dir>0);
        }
      double buyAt=s.hi+InpBreakTicks*g_tick;
      double sellAt=s.lo-InpBreakTicks*g_tick;
      if(up && buyOK && p1>=buyAt-g_eps)
        {
         level=buyAt;
         return(EV_BUY);
        }
      if(down && sellOK && p1<=sellAt+g_eps)
        {
         level=sellAt;
         return(EV_SELL);
        }
      return(EV_NONE);
     }
   if(s.phase!=PH_TRADE)
      return(EV_NONE);

   int k=s.n-1;
   int d=s.tr[k].dir;
   bool favourable=(d>0 ? up : down);
   bool adverse=(d>0 ? down : up);
   if(adverse && d*(p1-s.tr[k].stop)<=g_eps)
     {
      level=s.tr[k].stop;
      return(EV_STOP);
     }
   if(!favourable)
      return(EV_NONE);
   double reach=d*(p1-s.tr[k].entry)+g_eps;
   double best=DBL_MAX;
   ENUM_EVENT ev=EV_NONE;
   double dist;
   // Strict "<" keeps this order on equal distances: protection first, target last
   if(!s.tr[k].hitMile)
     {
      dist=d*(s.tr[k].mile-s.tr[k].entry);
      if(dist<=reach && dist<best)
        {
         best=dist;
         ev=EV_MILE;
         level=s.tr[k].mile;
        }
     }
   if(InpTarget==TARGET_TP2)
     {
      if(!s.tr[k].hitTP1)
        {
         dist=s.tr[k].risk;
         if(dist<=reach && dist<best)
           {
            best=dist;
            ev=EV_TP1;
            level=s.tr[k].tp1;
           }
        }
      if(InpProtectTP1 && !s.tr[k].hitProt)
        {
         dist=1.25*s.tr[k].risk;
         if(dist<=reach && dist<best)
           {
            best=dist;
            ev=EV_PROT;
            level=s.tr[k].entry+d*dist;
           }
        }
     }
   dist=d*(s.tr[k].target-s.tr[k].entry);
   if(dist<=reach && dist<best)
     {
      ev=EV_TARGET;
      level=s.tr[k].target;
     }
   return(ev);
  }

void CloseTrade(SSession &s,const ENUM_RESULT res,const double r,const datetime t,const bool live)
  {
   int k=s.n-1;
   s.tr[k].result=res;
   s.tr[k].r=r;
   s.tr[k].tExit=t;
   s.phase=PH_DONE;
   // A stop before the milestone means the range failed cleanly: only then is the other side offered
   if(res==RES_STOP && InpSecondChance && k==0 && !s.tr[k].hitMile && t<s.tExpire)
      s.phase=PH_ARMED2;
   if(live && InpAlertExit)
      Notify(StringFormat("%s NY %s cerrada: %s (%+.2fR)",(s.tr[k].dir>0 ? "BUY" : "SELL"),
                          SlotText(s.nyMinute),ResultName(res),r));
  }

void OpenTrade(SSession &s,const int dir,const datetime t,const bool live)
  {
   int k=s.n;
   s.n=k+1;
   s.tr[k].Reset();
   s.tr[k].dir=dir;
   // The extra ticks only confirm the breakout. Entry and stop stay on the frozen range limits.
   s.tr[k].entry=(dir>0 ? s.hi : s.lo);
   s.tr[k].stop0=(dir>0 ? s.lo : s.hi);
   s.tr[k].stop=s.tr[k].stop0;
   s.tr[k].risk=s.hi-s.lo;
   s.tr[k].tp1=s.tr[k].entry+dir*s.tr[k].risk;
   s.tr[k].tp2=s.tr[k].entry+2.0*dir*s.tr[k].risk;
   double mult=(InpTarget==TARGET_TP50 ? 0.5 : (InpTarget==TARGET_TP1 ? 1.0 : 2.0));
   s.tr[k].target=s.tr[k].entry+dir*mult*s.tr[k].risk;
   s.tr[k].mile=s.tr[k].entry+dir*mult*s.tr[k].risk*InpBEPercent/100.0;
   s.tr[k].tEntry=t;
   s.tr[k].ambiguous=s.doubleTouch;
   s.doubleTouch=false;
   // The path is judged up to TP1 even when the target is TP2, as the original documents
   double checkTo=s.tr[k].entry+dir*MathMin(mult,1.0)*s.tr[k].risk;
   if(InpVZAction!=VZ_OFF)
      s.tr[k].vzWarn=ZoneInPath(t,s.tr[k].entry,checkTo);
   string side=(dir>0 ? "BUY" : "SELL");
   if(s.tr[k].vzWarn && InpVZAction==VZ_BLOCK)
     {
      s.tr[k].result=RES_BLOCKED;
      s.tr[k].tExit=t;
      s.phase=PH_DONE;
      if(live && InpAlertEntry)
         Notify(StringFormat("%s NY %s BLOQUEADA: zona de valor en la ruta",side,SlotText(s.nyMinute)));
      return;
     }
   s.phase=PH_TRADE;
   if(live && InpAlertEntry)
      Notify(StringFormat("%s NY %s | Entrada %s | Stop %s | %s %s | %s%s",side,SlotText(s.nyMinute),
                          PriceText(s.tr[k].entry),PriceText(s.tr[k].stop0),TargetName(),PriceText(s.tr[k].target),
                          LotsText(s.tr[k].risk),(s.tr[k].vzWarn ? " | NO SUGERIDA: VZ en la ruta" : "")));
  }

void ApplyEvent(SSession &s,const ENUM_EVENT ev,const datetime t,const bool live)
  {
   s.rev++;
   if(ev==EV_BUY)
     {
      OpenTrade(s,1,t,live);
      return;
     }
   if(ev==EV_SELL)
     {
      OpenTrade(s,-1,t,live);
      return;
     }
   int k=s.n-1;
   int d=s.tr[k].dir;
   string head=StringFormat("%s NY %s: ",(d>0 ? "BUY" : "SELL"),SlotText(s.nyMinute));
   switch(ev)
     {
      case EV_MILE:
         s.tr[k].hitMile=true;
         // Protection may only improve the stop, never loosen it
         if(InpProtect && d*(s.tr[k].entry-s.tr[k].stop)>0.0)
            s.tr[k].stop=s.tr[k].entry;
         if(live && InpAlertManage)
            Notify(head+MileName()+" alcanzado"+(InpProtect ? ", stop a la entrada (BE)" : ""));
         break;
      case EV_TP1:
         s.tr[k].hitTP1=true;
         if(live && InpAlertManage)
            Notify(head+"TP1 alcanzado");
         break;
      case EV_PROT:
         s.tr[k].hitProt=true;
         s.tr[k].stop=s.tr[k].tp1;
         if(live && InpAlertManage)
            Notify(head+"+1.25R alcanzado, stop a TP1");
         break;
      case EV_TARGET:
         if(InpTarget==TARGET_TP50)
            CloseTrade(s,RES_TP50,0.5,t,live);
         else
            if(InpTarget==TARGET_TP1)
               CloseTrade(s,RES_TP1,1.0,t,live);
            else
               CloseTrade(s,RES_TP2,2.0,t,live);
         break;
      case EV_STOP:
         if(s.tr[k].hitProt)
            CloseTrade(s,RES_PROT,1.0,t,live);
         else
            if(InpProtect && s.tr[k].hitMile)
               CloseTrade(s,RES_BE,0.0,t,live);
            else
               CloseTrade(s,RES_STOP,-1.0,t,live);
         break;
      default:
         break;
     }
  }

void Advance(SSession &s,const datetime t,const double price,const bool live)
  {
   double p=s.last;
   // Upper bound of events one segment can hold: 2 entries, 2 exits and 3 milestones each
   for(int guard=0; guard<12; guard++)
     {
      double level=0.0;
      ENUM_EVENT ev=NextEvent(s,p,price,level);
      if(ev==EV_NONE)
         break;
      ApplyEvent(s,ev,t,live);
      // Clamped to the segment end: a rounding error in "level" must not flip the direction
      p=(price>=p ? MathMin(price,MathMax(p,level)) : MathMax(price,MathMin(p,level)));
     }
   s.last=price;
  }

//--- OHLC bars do not store the order of high and low. This decides it.
bool HighFirst(SSession &s,const MqlRates &b)
  {
   if(s.phase==PH_TRADE)
     {
      int k=s.n-1;
      int d=s.tr[k].dir;
      double lo=MathMin(s.tr[k].stop,s.tr[k].target);
      double hi=MathMax(s.tr[k].stop,s.tr[k].target);
      if(b.low<=lo+g_eps && b.high>=hi-g_eps)
        {
         s.tr[k].ambiguous=true;
         if(InpTieRule==TIE_TP)
            return(d>0);
         if(InpTieRule==TIE_STOP)
            return(d<0);
         if(InpTieRule==TIE_COLOR)
            return(b.close<b.open);    // Bearish candle: open, high, low, close
        }
     }
   else
      if(b.high>=s.hi+InpBreakTicks*g_tick-g_eps && b.low<=s.lo-InpBreakTicks*g_tick+g_eps)
         s.doubleTouch=true;
   double toHigh=b.high-s.last;
   double toLow=s.last-b.low;
   if(MathAbs(toHigh-toLow)<g_eps)
      return(b.close<b.open);
   return(toHigh<toLow);
  }

void CheckTimeouts(SSession &s,const datetime t,const bool live)
  {
   if((s.phase==PH_ARMED || s.phase==PH_ARMED2) && t>=s.tExpire)
     {
      s.phase=PH_DONE;
      s.rev++;
     }
   if(s.phase==PH_TRADE)
     {
      int k=s.n-1;
      datetime limit=s.tr[k].tEntry+InpTradeMaxMin*60;
      if(t>=limit)
        {
         s.tr[k].rFloat=s.tr[k].dir*(s.last-s.tr[k].entry)/s.tr[k].risk;
         s.rev++;
         CloseTrade(s,RES_OUT,0.0,limit,live);
        }
     }
  }

//--- Safe to call many times with the same growing bar: only new extremes are replayed
void FeedBar(SSession &s,const MqlRates &b,const bool live)
  {
   if(b.time!=s.barTime)
     {
      s.barTime=b.time;
      CheckTimeouts(s,b.time,live);
      s.hiSeen=b.open;
      s.loSeen=b.open;
      Advance(s,b.time,b.open,live);
     }
   if(s.phase==PH_DONE)
      return;
   bool newHigh=(b.high>s.hiSeen+g_eps);
   bool newLow=(b.low<s.loSeen-g_eps);
   if(newHigh && newLow)
     {
      if(HighFirst(s,b))
        {
         Advance(s,b.time,b.high,live);
         Advance(s,b.time,b.low,live);
        }
      else
        {
         Advance(s,b.time,b.low,live);
         Advance(s,b.time,b.high,live);
        }
     }
   else
     {
      if(newHigh)
         Advance(s,b.time,b.high,live);
      if(newLow)
         Advance(s,b.time,b.low,live);
     }
   s.hiSeen=MathMax(s.hiSeen,b.high);
   s.loSeen=MathMin(s.loSeen,b.low);
   Advance(s,b.time,b.close,live);
  }

//--- M1 is only trusted when it covers the whole window that M5 covers
void ChooseTimeframe(SSession &s,const datetime to)
  {
   s.tf=PERIOD_M5;
   if(!InpUseM1)
      return;
   MqlRates a[],b[];
   int n5=CopyRates(_Symbol,PERIOD_M5,s.tStart,to,a);
   int n1=CopyRates(_Symbol,PERIOD_M1,s.tStart,to,b);
   if(n1<=0)
      return;
   if(n5<=0 || (b[0].time<a[0].time+M5_SECONDS && b[n1-1].time>=a[n5-1].time))
      s.tf=PERIOD_M1;
  }

//--- Returns true when something visible changed
bool UpdateSession(SSession &s,const datetime now,const bool live)
  {
   if(s.phase==PH_DONE || now<s.tStart)
      return(false);
   int rev=s.rev;
   MqlRates r[];
   if(s.phase==PH_RANGE)
     {
      datetime to=(now<s.tOpen ? now : s.tOpen-1);
      int n=CopyRates(_Symbol,s.tf,s.tStart,to,r);
      if(n>0)
        {
         double hi=r[0].high;
         double lo=r[0].low;
         for(int i=1; i<n; i++)
           {
            hi=MathMax(hi,r[i].high);
            lo=MathMin(lo,r[i].low);
           }
         if(MathAbs(hi-s.hi)>g_eps || MathAbs(lo-s.lo)>g_eps)
            s.rev++;
         s.hi=hi;
         s.lo=lo;
         s.last=r[n-1].close;
        }
      if(now<s.tOpen)
         return(s.rev!=rev);
      // MT5 can fail to deliver bars for a moment. Retry before deciding that the market was closed.
      if(n<=0 && now<s.tOpen+120)
         return(s.rev!=rev);
      // No quotes before the slot (weekend, holiday, daily break) or a flat range: nothing to break
      if(s.hi-s.lo<2.0*g_tick-g_eps)
        {
         s.phase=PH_DONE;
         s.rev++;
         return(true);
        }
      s.phase=PH_ARMED;
      s.rev++;
     }
   datetime from=(s.barTime>0 ? s.barTime : s.tOpen);
   int m=CopyRates(_Symbol,s.tf,from,(now<s.tEnd ? now : s.tEnd),r);
   for(int i=0; i<m && s.phase!=PH_DONE; i++)
      FeedBar(s,r[i],live);
   if(now>=s.tEnd && s.phase!=PH_DONE)
      CheckTimeouts(s,s.tEnd,live);    // The market closed before the time limit
   return(s.rev!=rev);
  }

//+------------------------------------------------------------------+
//| Drawing helpers                                                  |
//+------------------------------------------------------------------+
//--- MT5 rectangles have no transparency, so the tint is mixed with the chart background
color Tint(const color c,const int opacity)
  {
   int bg=(int)ChartGetInteger(0,CHART_COLOR_BACKGROUND);
   int v=(int)c;
   int o=(int)MathMax(0,MathMin(100,opacity));
   int cr=((v&255)*o+(bg&255)*(100-o))/100;
   int cg=(((v>>8)&255)*o+((bg>>8)&255)*(100-o))/100;
   int cb=(((v>>16)&255)*o+((bg>>16)&255)*(100-o))/100;
   return((color)(cr|(cg<<8)|(cb<<16)));
  }

void DrawBox(const string name,const datetime t1,const double p1,const datetime t2,const double p2,const color fill)
  {
   if(ObjectFind(0,name)<0)
     {
      if(!ObjectCreate(0,name,OBJ_RECTANGLE,0,t1,p1,t2,p2))
        {
         PrintFormat("NYSB: no se pudo crear %s, error %d",name,GetLastError());
         return;
        }
      ObjectSetInteger(0,name,OBJPROP_FILL,true);
      ObjectSetInteger(0,name,OBJPROP_BACK,true);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
     }
   ObjectMove(0,name,0,t1,p1);
   ObjectMove(0,name,1,t2,p2);
   ObjectSetInteger(0,name,OBJPROP_COLOR,fill);
  }

void DrawLine(const string name,const datetime t1,const datetime t2,const double price,const color c,const int width)
  {
   if(ObjectFind(0,name)<0)
     {
      if(!ObjectCreate(0,name,OBJ_TREND,0,t1,price,t2,price))
        {
         PrintFormat("NYSB: no se pudo crear %s, error %d",name,GetLastError());
         return;
        }
      ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
      ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
     }
   ObjectMove(0,name,0,t1,price);
   ObjectMove(0,name,1,t2,price);
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,width);
  }

void DrawText(const string name,const datetime t,const double price,const string text,const color c)
  {
   if(ObjectFind(0,name)<0)
     {
      if(!ObjectCreate(0,name,OBJ_TEXT,0,t,price))
        {
         PrintFormat("NYSB: no se pudo crear %s, error %d",name,GetLastError());
         return;
        }
      ObjectSetString(0,name,OBJPROP_FONT,"Arial");
      ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_LEFT);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
     }
   ObjectMove(0,name,0,t,price);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,InpTextSize);
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
  }

//+------------------------------------------------------------------+
//| Session drawings                                                 |
//+------------------------------------------------------------------+
void DrawSession(const SSession &s,const datetime now)
  {
   string base=PFX+"S"+IntegerToString((long)s.tOpen)+"_";
   // Starting clean is what removes the first box when the second chance appears
   ObjectsDeleteAll(0,base);
   if(s.tOpen<now-InpDrawDays*DAY_SECONDS || s.hi<=s.lo)
      return;
   datetime t1=s.tStart;
   datetime t2=s.tStart+InpBoxBars*M5_SECONDS;
   color fg=(color)ChartGetInteger(0,CHART_COLOR_FOREGROUND);
   color okColor=clrMediumSeaGreen;
   if(s.phase==PH_RANGE || s.phase==PH_ARMED)
     {
      string pre=(s.phase==PH_RANGE ? "rango en formación " : "");
      DrawLine(base+"HI",t1,t2,s.hi,InpTargetColor,3);
      DrawLine(base+"LO",t1,t2,s.lo,InpStopColor,3);
      DrawText(base+"THI",t2,s.hi,"  BUY sobre "+pre+PriceText(s.hi),fg);
      DrawText(base+"TLO",t2,s.lo,"  SELL bajo "+pre+PriceText(s.lo),fg);
      return;
     }
   if(s.n==0)
      return;
   int k=s.n-1;
   int d=s.tr[k].dir;
   string side=(d>0 ? "BUY" : "SELL");
   if(s.tr[k].vzWarn)
     {
      bool blocked=(s.tr[k].result==RES_BLOCKED);
      DrawText(base+"VZ",t1,s.tr[k].entry-d*0.12*s.tr[k].risk,
               (d>0 ? "COMPRA " : "VENTA ")+(blocked ? "BLOQUEADA" : "NO SUGERIDA")+" · VZ",clrOrange);
      if(blocked)
        {
         DrawLine(base+"E",t1,t2,s.tr[k].entry,clrOrange,1);
         return;
        }
     }
   DrawBox(base+"BS",t1,s.tr[k].stop0,t2,s.tr[k].entry,Tint(InpStopColor,InpBoxOpacity));
   DrawBox(base+"BT",t1,s.tr[k].entry,t2,s.tr[k].target,Tint(InpTargetColor,InpBoxOpacity));
   DrawLine(base+"E",t1,t2,s.tr[k].entry,InpTargetColor,4);
   DrawLine(base+"S",t1,t2,s.tr[k].stop0,InpStopColor,4);

   bool open=(s.tr[k].result==RES_OPEN);
   string extra=(s.n==2 ? " (2da)" : "");
   DrawText(base+"TE",t2,s.tr[k].entry,"  "+side+extra+" "+PriceText(s.tr[k].entry)+" | "+LotsText(s.tr[k].risk),fg);
   // Levels show their price while the trade is alive and only their outcome afterwards
   if(open)
      DrawText(base+"TS",t2,s.tr[k].stop0,"  STOP "+PriceText(s.tr[k].stop0),InpStopColor);
   else
      if(s.tr[k].result==RES_STOP)
         DrawText(base+"TS",t2,s.tr[k].stop0,"  STOP X",InpStopColor);
   if(InpTarget==TARGET_TP2)
     {
      if(s.tr[k].hitTP1)
         DrawText(base+"T1",t2,s.tr[k].tp1,"  TP1 OK",okColor);
      else
         if(open)
            DrawText(base+"T1",t2,s.tr[k].tp1,"  TP1 "+PriceText(s.tr[k].tp1),fg);
     }
   if(s.tr[k].hitMile)
      DrawText(base+"TM",t2,s.tr[k].mile,"  "+MileName()+" OK"+(InpProtect ? " (BE)" : ""),okColor);
   else
      if(open)
         DrawText(base+"TM",t2,s.tr[k].mile,"  "+MileName()+" "+PriceText(s.tr[k].mile),fg);
   if(open)
      DrawText(base+"TT",t2,s.tr[k].target,"  "+TargetName()+" "+PriceText(s.tr[k].target),fg);
   else
      if(s.tr[k].result==RES_TP50 || s.tr[k].result==RES_TP1 || s.tr[k].result==RES_TP2)
         DrawText(base+"TT",t2,s.tr[k].target,"  "+TargetName()+" OK",okColor);
      else
         if(s.tr[k].result==RES_OUT)
            DrawText(base+"TT",t2,s.tr[k].target,"  OUT (tiempo)",clrOrange);
         else
            if(s.tr[k].result==RES_BE)
               DrawText(base+"TB",t2,s.tr[k].entry-d*0.12*s.tr[k].risk,"  BE",clrOrange);
            else
               if(s.tr[k].result==RES_PROT)
                  DrawText(base+"TT",t2,s.tr[k].tp1-d*0.12*s.tr[k].risk,"  Salida protegida en TP1",okColor);
  }

//--- Only the active zones nearest to price are shown; all of them are used by the filter
void DrawZones(void)
  {
   ObjectsDeleteAll(0,PFX+"Z");
   if(!InpVZShow)
      return;
   int n=ArraySize(g_zones);
   double price=iClose(_Symbol,_Period,0);
   datetime right=iTime(_Symbol,_Period,0)+28*M5_SECONDS;
   for(int side=0; side<2; side++)
     {
      double limit=-1.0;               // Distance of the last zone drawn on this side
      for(int c=0; c<InpVZPerSide; c++)
        {
         int best=-1;
         double bestDist=DBL_MAX;
         for(int i=0; i<n; i++)
           {
            if(g_zones[i].tEnd!=0)
               continue;
            double mid=0.5*(g_zones[i].top+g_zones[i].bottom);
            double dist=(side==0 ? mid-price : price-mid);
            if(dist<0.0 || dist<=limit || dist>=bestDist)
               continue;
            best=i;
            bestDist=dist;
           }
         if(best<0)
            break;
         limit=bestDist;
         string name=PFX+"Z"+IntegerToString(side)+"_"+IntegerToString(c);
         color col=(g_zones[best].dir<0 ? C'178,40,51' : C'0,137,123');
         DrawBox(name,g_zones[best].tOrigin,g_zones[best].top,right,g_zones[best].bottom,Tint(col,35));
        }
     }
  }

//+------------------------------------------------------------------+
//| Trade log                                                        |
//+------------------------------------------------------------------+
bool InStatsPeriod(const datetime tOpenServer,const datetime nowServer)
  {
   if(InpStatsPeriod==STATS_ALL)
      return(true);
   datetime ny=ServerToNy(tOpenServer);
   datetime nowNy=ServerToNy(nowServer);
   MqlDateTime d;
   TimeToStruct(nowNy,d);
   datetime today=MakeDate(d.year,d.mon,d.day);
   switch(InpStatsPeriod)
     {
      case STATS_DAY:        return(ny>=today);
      case STATS_WEEK:       return(ny>=today-d.day_of_week*DAY_SECONDS);   // The FX week opens on Sunday
      case STATS_LAST_N:     return(ny>=nowNy-InpStatsDays*DAY_SECONDS);
      case STATS_FROM_DATE:  return(ny>=InpStatsFrom);
      case STATS_PREV_MONTH:
        {
         datetime to=MakeDate(d.year,d.mon,1);
         datetime from=(d.mon==1 ? MakeDate(d.year-1,12,1) : MakeDate(d.year,d.mon-1,1));
         return(ny>=from && ny<to);
        }
      default:
         break;
     }
   return(true);
  }

void PanelRow(const int row,const string text,const color c,const int x0,const int y0,const int rowH,const ENUM_BASE_CORNER corner)
  {
   string name=PFX+"P"+IntegerToString(row);
   if(ObjectFind(0,name)<0)
     {
      ObjectCreate(0,name,OBJ_LABEL,0,0,0);
      ObjectSetString(0,name,OBJPROP_FONT,"Consolas");
      ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
     }
   bool lower=(corner==CORNER_LEFT_LOWER || corner==CORNER_RIGHT_LOWER);
   ObjectSetInteger(0,name,OBJPROP_CORNER,corner);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x0);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,(lower ? y0-row*rowH : y0+row*rowH));
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,InpLogFontSize);
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
   ObjectSetString(0,name,OBJPROP_TEXT,(StringLen(text)==0 ? " " : text));
  }

struct SStats
  {
   int               ops;        // Closed trades that count: TP + BE + STOP
   int               wins;
   int               losses;
   int               be;
   int               outs;
   int               blocked;
   int               open;
   int               ambiguous;
   int               m1;         // Trades replayed with M1 bars
   int               all;        // Every closed trade, OUT included
   double            net;
   double            grossWin;
   double            grossLoss;
   double            maxDD;
   double            outFloat;
   int               streakWin;
   int               streakLoss;
   datetime          first;
  };

//--- Collects the closed trades of the period ordered by exit time and computes the metrics
void ComputeStats(const datetime now,SStats &st,int &idxS[],int &idxT[])
  {
   st.ops=0; st.wins=0; st.losses=0; st.be=0; st.outs=0; st.blocked=0; st.open=0; st.ambiguous=0; st.m1=0; st.all=0;
   st.net=0.0; st.grossWin=0.0; st.grossLoss=0.0; st.maxDD=0.0; st.outFloat=0.0;
   st.streakWin=0; st.streakLoss=0; st.first=0;
   ArrayResize(idxS,0);
   ArrayResize(idxT,0);
   int total=ArraySize(g_ses);
   for(int i=0; i<total; i++)
     {
      if(g_ses[i].n==0 || !InStatsPeriod(g_ses[i].tOpen,now))
         continue;
      for(int k=0; k<g_ses[i].n; k++)
        {
         ENUM_RESULT res=g_ses[i].tr[k].result;
         if(res==RES_OPEN)
           {
            st.open++;
            continue;
           }
         if(res==RES_BLOCKED)
           {
            st.blocked++;
            continue;
           }
         int m=ArraySize(idxS);
         ArrayResize(idxS,m+1,512);
         ArrayResize(idxT,m+1,512);
         int p=m;                      // Insertion sort: the data arrives almost sorted
         while(p>0 && g_ses[idxS[p-1]].tr[idxT[p-1]].tExit>g_ses[i].tr[k].tExit)
           {
            idxS[p]=idxS[p-1];
            idxT[p]=idxT[p-1];
            p--;
           }
         idxS[p]=i;
         idxT[p]=k;
        }
     }
   double peak=0.0;
   int runW=0,runL=0;
   st.all=ArraySize(idxS);
   for(int q=0; q<st.all; q++)
     {
      int i=idxS[q];
      int k=idxT[q];
      if(st.first==0 || g_ses[i].tOpen<st.first)
         st.first=g_ses[i].tOpen;
      if(g_ses[i].tr[k].ambiguous)
         st.ambiguous++;
      if(g_ses[i].tf==PERIOD_M1)
         st.m1++;
      if(g_ses[i].tr[k].result==RES_OUT)
        {
         st.outs++;
         st.outFloat+=g_ses[i].tr[k].rFloat;
         continue;                     // OUT is reported apart, exactly as the original does
        }
      double r=g_ses[i].tr[k].r;
      st.ops++;
      st.net+=r;
      if(r>0.0)
        {
         st.wins++;
         st.grossWin+=r;
         runW++;
         runL=0;
        }
      else
         if(r<0.0)
           {
            st.losses++;
            st.grossLoss-=r;
            runL++;
            runW=0;
           }
         else
           {
            st.be++;
            runW=0;
            runL=0;
           }
      st.streakWin=(int)MathMax(st.streakWin,runW);
      st.streakLoss=(int)MathMax(st.streakLoss,runL);
      peak=MathMax(peak,st.net);
      st.maxDD=MathMax(st.maxDD,peak-st.net);
     }
  }

void DrawPanel(const datetime now)
  {
   if(!InpShowLog)
      return;
   SStats st;
   int idxS[],idxT[];
   ComputeStats(now,st,idxS,idxT);
   int shown=(int)MathMin(st.all,InpLogRows);

   // Pixel metrics come from the font itself so the panel also fits on high-DPI screens
   uint w=0,h=0;
   TextSetFont("Consolas",-10*InpLogFontSize,0);
   TextGetSize("0000000000",w,h);
   int charW10=(int)w;
   int rowH=(int)h+3;
   if(charW10<=0)
      charW10=InpLogFontSize*8;
   if(rowH<=3)
      rowH=InpLogFontSize*2;
   int rows=shown+9;
   int width=(60*charW10)/10+16;
   int height=rows*rowH+12;
   bool right=(InpLogCorner==PANEL_RIGHT_UPPER || InpLogCorner==PANEL_RIGHT_LOWER);
   bool lower=(InpLogCorner==PANEL_RIGHT_LOWER || InpLogCorner==PANEL_LEFT_LOWER);
   ENUM_BASE_CORNER corner=CORNER_LEFT_UPPER;
   if(right)
      corner=(lower ? CORNER_RIGHT_LOWER : CORNER_RIGHT_UPPER);
   else
      if(lower)
         corner=CORNER_LEFT_LOWER;
   int xEdge=(right ? width+10 : 10);
   int yEdge=(lower ? height+10 : (right ? 20 : 76));   // Upper left leaves room for the status lines
   string bgName=PFX+"PBG";
   if(ObjectFind(0,bgName)<0)
     {
      ObjectCreate(0,bgName,OBJ_RECTANGLE_LABEL,0,0,0);
      ObjectSetInteger(0,bgName,OBJPROP_BORDER_TYPE,BORDER_FLAT);
      ObjectSetInteger(0,bgName,OBJPROP_BGCOLOR,C'7,13,26');
      ObjectSetInteger(0,bgName,OBJPROP_COLOR,C'0,155,175');
      ObjectSetInteger(0,bgName,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,bgName,OBJPROP_HIDDEN,true);
     }
   ObjectSetInteger(0,bgName,OBJPROP_CORNER,corner);
   ObjectSetInteger(0,bgName,OBJPROP_XDISTANCE,xEdge);
   ObjectSetInteger(0,bgName,OBJPROP_YDISTANCE,yEdge);
   ObjectSetInteger(0,bgName,OBJPROP_XSIZE,width);
   ObjectSetInteger(0,bgName,OBJPROP_YSIZE,height);
   int x0=(right ? xEdge-8 : xEdge+8);
   int y0=(lower ? yEdge-6 : yEdge+6);

   int row=0;
   PanelRow(row++,"REGISTRO DE OPERACIONES · "+_Symbol+" · objetivo "+TargetName(),C'0,229,255',x0,y0,rowH,corner);
   PanelRow(row++,StringFormat("%-4s%-17s%-7s%-5s%-7s%7s%12s","#","SALIDA (NY)","FRANJA","DIR","RESULT","R","P/L"),clrSilver,x0,y0,rowH,corner);
   double visible=0.0;
   for(int q=0; q<shown; q++)
     {
      int i=idxS[st.all-1-q];
      int k=idxT[st.all-1-q];
      double r=g_ses[i].tr[k].r;
      visible+=r;
      color c=(r>0.0 ? C'0,229,255' : (r<0.0 ? C'255,90,140' : clrSilver));
      PanelRow(row++,StringFormat("%-4d%-17s%-7s%-5s%-7s%7s%12.2f",q+1,
                                  TimeToString(ServerToNy(g_ses[i].tr[k].tExit),TIME_DATE|TIME_MINUTES),
                                  SlotText(g_ses[i].nyMinute),(g_ses[i].tr[k].dir>0 ? "BUY" : "SELL"),
                                  ResultName(g_ses[i].tr[k].result),StringFormat("%+.1fR",r),r*InpRiskMoney),
               c,x0,y0,rowH,corner);
     }
   color nc=(st.net>=0.0 ? C'0,229,255' : C'255,90,140');
   PanelRow(row++,StringFormat("Visible: %d operaciones  %+.1fR  %+.2f",shown,visible,visible*InpRiskMoney),clrSilver,x0,y0,rowH,corner);
   PanelRow(row++,StringFormat("Período: %d ops desde %s  %+.1fR  %+.2f",st.ops,
                               (st.first>0 ? TimeToString(ServerToNy(st.first),TIME_DATE) : "-"),st.net,st.net*InpRiskMoney),nc,x0,y0,rowH,corner);
   PanelRow(row++,StringFormat("Acierto %.0f%%  PF %s  DD máx. %.2fR",(st.ops>0 ? 100.0*st.wins/st.ops : 0.0),
                               (st.grossLoss>0.0 ? DoubleToString(st.grossWin/st.grossLoss,2) : "-"),st.maxDD),clrWhite,x0,y0,rowH,corner);
   PanelRow(row++,StringFormat("Expectativa %+.2fR/op  Recovery %s  Rachas +%d / -%d",(st.ops>0 ? st.net/st.ops : 0.0),
                               (st.maxDD>0.0 ? DoubleToString(st.net/st.maxDD,2) : "-"),st.streakWin,st.streakLoss),clrWhite,x0,y0,rowH,corner);
   PanelRow(row++,StringFormat("+R %d / -R %d  BE %d  OUT %d (flotante real %+.1fR)",st.wins,st.losses,st.be,st.outs,st.outFloat),clrWhite,x0,y0,rowH,corner);
   PanelRow(row++,StringFormat("Bloqueadas VZ %d  En curso %d  Orden dudoso %d",st.blocked,st.open,st.ambiguous),clrSilver,x0,y0,rowH,corner);
   PanelRow(row++,StringFormat("Con detalle M1: %d de %d. Sin spread ni comisión.",st.m1,st.all),clrSilver,x0,y0,rowH,corner);
   for(int q=row; q<g_rowsDrawn; q++)
      ObjectDelete(0,PFX+"P"+IntegerToString(q));
   g_rowsDrawn=row;
  }

//+------------------------------------------------------------------+
//| Status lines: the New York clock is the quickest way to verify   |
//| that the broker time zone was understood correctly               |
//+------------------------------------------------------------------+
void StatusLabel(const string name,const int y,const string text,const color c)
  {
   if(ObjectFind(0,name)<0)
     {
      ObjectCreate(0,name,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_XDISTANCE,10);
      ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
      ObjectSetString(0,name,OBJPROP_FONT,"Arial");
      ObjectSetInteger(0,name,OBJPROP_FONTSIZE,9);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
     }
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
   ObjectSetString(0,name,OBJPROP_TEXT,text);
  }

void DrawStatus(void)
  {
   datetime srv=(MQLInfoInteger(MQL_TESTER)!=0 ? TimeCurrent() : TimeTradeServer());
   string a="Nueva York "+TimeToString(ServerToNy(srv),TIME_MINUTES)+"  |  Broker "+TzText(ServerToUtc(srv));
   string b="Cargando historial...";
   if(g_built)
     {
      b="";
      int total=ArraySize(g_ses);
      for(int i=g_firstOpen; i<total; i++)
        {
         if(g_ses[i].tOpen<=srv)
            continue;
         int left=(int)((g_ses[i].tOpen-srv+59)/60);
         b=StringFormat("Próxima franja %s NY en %dh %02dm",SlotText(g_ses[i].nyMinute),left/60,left%60);
         if(srv>=g_ses[i].tStart)
            b+="  |  formando rango";
         break;
        }
     }
   if(a==g_status1 && b==g_status2)
      return;
   g_status1=a;
   g_status2=b;
   color fg=(color)ChartGetInteger(0,CHART_COLOR_FOREGROUND);
   StatusLabel(PFX+"I1",18,a,fg);
   StatusLabel(PFX+"I2",36,b,fg);
   if(StringLen(g_slotNotice)>0)
      StatusLabel(PFX+"I3",54,g_slotNotice,clrOrange);
   ChartRedraw(0);
  }

//+------------------------------------------------------------------+
//| Build and live update                                            |
//+------------------------------------------------------------------+
void SkipFinished(void)
  {
   int total=ArraySize(g_ses);
   while(g_firstOpen<total && g_ses[g_firstOpen].phase==PH_DONE)
      g_firstOpen++;
  }

bool DataReady(void)
  {
   MqlRates r[];
   bool m5=(CopyRates(_Symbol,PERIOD_M5,0,10,r)>0);
   bool m1=(!InpUseM1 || CopyRates(_Symbol,PERIOD_M1,0,10,r)>0);
   bool m30=(InpVZEngine!=VZ_ENGINE_M30 || CopyRates(_Symbol,PERIOD_M30,0,10,r)>0);
   return(m5 && m1 && m30);
  }

void BuildAll(void)
  {
   // MT5 downloads other timeframes in the background: wait for them, but not forever
   if(!DataReady())
     {
      if(TimeLocal()!=g_lastTry)       // One try per second, no matter how fast the ticks arrive
         g_buildTries++;
      g_lastTry=TimeLocal();
      if(g_buildTries<30)
         return;
     }
   datetime now=TimeCurrent();
   if(now<=0)
      return;
   g_buildTries=0;
   ResolveServerTZ();
   ObjectsDeleteAll(0,PFX+"S");
   ArrayResize(g_ses,0);
   g_firstOpen=0;
   MqlDateTime d;
   TimeToStruct(ServerToNy(now)-InpHistoryDays*DAY_SECONDS,d);
   g_dayPtr=MakeDate(d.year,d.mon,d.day);
   BuildZones(now);
   EnsureSessions(now+DAY_SECONDS);
   int total=ArraySize(g_ses);
   for(int i=0; i<total; i++)
     {
      if(now<g_ses[i].tStart)
         break;
      ChooseTimeframe(g_ses[i],(now<g_ses[i].tEnd ? now : g_ses[i].tEnd));
      UpdateSession(g_ses[i],now,false);
      DrawSession(g_ses[i],now);
     }
   SkipFinished();
   g_m1First=(datetime)SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_FIRSTDATE);
   g_builtAt=TimeLocal();
   g_buildId++;
   g_built=true;
   g_needBuild=false;
   DrawZones();
   DrawPanel(now);
   DrawStatus();
   ChartRedraw(0);
  }

void LiveUpdate(void)
  {
   datetime now=TimeCurrent();
   EnsureSessions(now+DAY_SECONDS);
   ENUM_TIMEFRAMES tf=(InpVZEngine==VZ_ENGINE_M5 ? PERIOD_M5 : PERIOD_M30);
   if(iTime(_Symbol,tf,0)!=g_vzBar)    // Zones only change when a candle closes
     {
      BuildZones(now);
      DrawZones();
     }
   bool changed=false;
   int total=ArraySize(g_ses);
   for(int i=g_firstOpen; i<total; i++)
     {
      if(InpPreAlertMin>0 && now>=g_ses[i].tOpen-InpPreAlertMin*60 && now<g_ses[i].tOpen && g_ses[i].tOpen>g_lastPre)
        {
         g_lastPre=g_ses[i].tOpen;
         Notify(StringFormat("Franja %s NY en %d min: prepárate",SlotText(g_ses[i].nyMinute),(int)((g_ses[i].tOpen-now+59)/60)));
        }
      if(now<g_ses[i].tStart)
        {
         if(now<g_ses[i].tOpen-InpPreAlertMin*60)
            break;
         continue;
        }
      if(UpdateSession(g_ses[i],now,true))
        {
         DrawSession(g_ses[i],now);
         changed=true;
        }
     }
   SkipFinished();
   if(changed)
     {
      DrawPanel(now);
      ChartRedraw(0);
     }
  }

//--- Buffers let an Expert Advisor read the signals through iCustom / CopyBuffer
void MarkSignals(const datetime &time[],const int rates_total,const int from)
  {
   int total=ArraySize(g_ses);
   for(int i=from; i<total; i++)
      for(int k=0; k<g_ses[i].n; k++)
        {
         if(g_ses[i].tr[k].marked || g_ses[i].tr[k].result==RES_BLOCKED)
            continue;
         g_ses[i].tr[k].marked=true;
         datetime t=g_ses[i].tr[k].tEntry;
         if(t<time[0])
            continue;
         int a=0,b=rates_total-1;      // Last bar opened at or before the entry
         while(a<b)
           {
            int mid=(a+b+1)/2;
            if(time[mid]<=t)
               a=mid;
            else
               b=mid-1;
           }
         if(g_ses[i].tr[k].dir>0)
            BufBuy[a]=g_ses[i].tr[k].entry;
         else
            BufSell[a]=g_ses[i].tr[k].entry;
         BufEntry[a]=g_ses[i].tr[k].entry;
         BufStop[a]=g_ses[i].tr[k].stop0;
         BufTarget[a]=g_ses[i].tr[k].target;
        }
  }

//+------------------------------------------------------------------+
//| Event handlers                                                   |
//+------------------------------------------------------------------+
bool Fail(const string why)
  {
   Print("NYSB: ",why);
   Alert("NY Session Breakout: "+why);
   return(false);
  }

bool InputsOK(void)
  {
   if(InpBEPercent<0.1 || InpBEPercent>100.0)
      return(Fail("Break Even debe estar entre 0.1 y 100"));
   if(InpRiskMoney<=0.0)
      return(Fail("El dinero a arriesgar debe ser mayor que 0"));
   if(InpHistoryDays<1 || InpHistoryDays>1000)
      return(Fail("Días de historial: entre 1 y 1000"));
   if(InpDrawDays<0 || InpDrawDays>60)
      return(Fail("Días con cajas: entre 0 y 60"));
   if(InpLogRows<5 || InpLogRows>60)
      return(Fail("Filas del registro: entre 5 y 60"));
   if(InpBoxBars<1 || InpBoxBars>400)
      return(Fail("Ancho de las cajas: entre 1 y 400"));
   if(InpVZPivot<2 || InpVZPivot>20 || InpVZSwing<0 || InpVZSwing>200)
      return(Fail("Pivotes VZ: interno 2-20, swing 0-200"));
   if(InpVZPerSide<1 || InpVZPerSide>10 || InpVZMinATR<0.0)
      return(Fail("Zonas por lado 1-10 y altura mínima 0 o más"));
   if(InpBreakTicks<1 || InpBreakTicks>5000)
      return(Fail("Ticks de rompimiento: entre 1 y 5000"));
   if(InpTradeMaxMin<1 || InpTradeMaxMin>1440 || InpRangeValidMin<1 || InpRangeValidMin>1440)
      return(Fail("Tiempos máximos: entre 1 y 1440 minutos"));
   if(InpTextSize<6 || InpTextSize>30 || InpLogFontSize<6 || InpLogFontSize>20)
      return(Fail("Tamaño de texto fuera de rango"));
   if(InpPreAlertMin<0 || InpPreAlertMin>120)
      return(Fail("Aviso previo: entre 0 y 120 minutos"));
   if(!ParseSlots())
      return(Fail("Revisa la lista de franjas (ejemplo: 07:00,09:30)"));
   return(true);
  }

int OnInit(void)
  {
   if(!InputsOK())
      return(INIT_PARAMETERS_INCORRECT);
   g_digits=(int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS);
   g_tick=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   if(g_tick<=0.0)
      g_tick=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
   if(g_tick<=0.0)
     {
      Fail("El símbolo no informa el tamaño del tick");
      return(INIT_FAILED);
     }
   g_eps=g_tick*0.001;

   SetIndexBuffer(0,BufBuy,INDICATOR_DATA);
   SetIndexBuffer(1,BufSell,INDICATOR_DATA);
   SetIndexBuffer(2,BufEntry,INDICATOR_CALCULATIONS);
   SetIndexBuffer(3,BufStop,INDICATOR_CALCULATIONS);
   SetIndexBuffer(4,BufTarget,INDICATOR_CALCULATIONS);
   PlotIndexSetInteger(0,PLOT_ARROW,233);
   PlotIndexSetInteger(1,PLOT_ARROW,234);
   PlotIndexSetDouble(0,PLOT_EMPTY_VALUE,EMPTY_VALUE);
   PlotIndexSetDouble(1,PLOT_EMPTY_VALUE,EMPTY_VALUE);
   IndicatorSetInteger(INDICATOR_DIGITS,g_digits);
   IndicatorSetString(INDICATOR_SHORTNAME,"NY Session Breakout 5M");

   g_tfOK=(_Period==PERIOD_M1 || _Period==PERIOD_M5);
   g_built=false;
   g_needBuild=true;
   g_buildTries=0;
   g_rowsDrawn=0;
   g_status1="";
   g_status2="";
   ObjectsDeleteAll(0,PFX);
   if(!g_tfOK)
     {
      StatusLabel(PFX+"I1",18,"NY Session Breakout: usa un gráfico de M5 (o M1)",clrOrangeRed);
      return(INIT_SUCCEEDED);
     }
   ResolveServerTZ();
   EventSetTimer(1);
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0,PFX);
   ChartRedraw(0);
  }

void OnTimer(void)
  {
   if(!g_tfOK)
      return;
   datetime local=TimeLocal();
   // The broker clock may only be known after the terminal connects
   if(InpServerTZ==TZ_AUTO && local%30==0 && ResolveServerTZ())
      g_needBuild=true;
   // Older M1 history keeps arriving for a while after the first load
   if(g_built && !g_needBuild && InpUseM1 && local-g_builtAt>=5 && local-g_builtAt<=120)
     {
      datetime first=(datetime)SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_FIRSTDATE);
      if(first>0 && (g_m1First==0 || first<g_m1First))
         g_needBuild=true;
     }
   if(g_needBuild)
      BuildAll();
   DrawStatus();
  }

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   ArraySetAsSeries(time,false);
   ArraySetAsSeries(BufBuy,false);
   ArraySetAsSeries(BufSell,false);
   ArraySetAsSeries(BufEntry,false);
   ArraySetAsSeries(BufStop,false);
   ArraySetAsSeries(BufTarget,false);
   if(rates_total<=0)
      return(0);
   int start=prev_calculated;
   if(prev_calculated<=0)
     {
      start=0;
      g_needBuild=true;                // First run, or MT5 changed the history under us
     }
   for(int i=start; i<rates_total; i++)
     {
      BufBuy[i]=EMPTY_VALUE;
      BufSell[i]=EMPTY_VALUE;
      BufEntry[i]=EMPTY_VALUE;
      BufStop[i]=EMPTY_VALUE;
      BufTarget[i]=EMPTY_VALUE;
     }
   if(!g_tfOK)
      return(rates_total);
   int from=g_firstOpen;
   if(g_needBuild)
      BuildAll();
   else
      if(g_built)
         LiveUpdate();
   // A rebuild creates new trade records, all of them still unmarked
   static int markedBuild=0;
   if(markedBuild!=g_buildId || prev_calculated<=0)
     {
      markedBuild=g_buildId;
      from=0;
     }
   if(g_built)
      MarkSignals(time,rates_total,from);
   return(rates_total);
  }
//+------------------------------------------------------------------+
