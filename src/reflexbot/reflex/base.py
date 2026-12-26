"""REFLEX interface. Jev, Claude Haiku 5.5 and the code-rule engine all sit behind it.

`timed_decide` measures latency on every call. A decision that errors or arrives
after the deadline is a miss: the caller skips that candle, it never trades late.
"""
from __future__ import annotations

import time
from dataclasses import dataclass
from typing import Optional, Protocol

from ..types import ReflexDecision

# Earliest date each decision model may be backtested from. A model remembers what
# happened before its training cutoff, so earlier data only tests code rules.
# Jev's cutoff is not published; its release date is used as a safe upper bound.
MODEL_CUTOFFS = {
    "jev": "2026-10-22",
    "haiku": "2026-06-30",   # Claude Haiku 5.5, cutoff June 2026
    "rules": None,           # pure code: no memory, any data is fair
}


class ReflexError(RuntimeError):
    pass


class Reflex(Protocol):
    name: str

    def decide(self, snapshot: dict) -> ReflexDecision: ...


@dataclass
class TimedResult:
    decision: Optional[ReflexDecision]
    latency_ms: float
    missed: bool
    error: str = ""


def timed_decide(reflex: Reflex, snapshot: dict, deadline_ms: float) -> TimedResult:
    t0 = time.perf_counter()
    try:
        d = reflex.decide(snapshot)
    except Exception as e:  # any failure is a miss, never a trade
        ms = (time.perf_counter() - t0) * 1000
        return TimedResult(None, ms, True, f"{type(e).__name__}: {e}"[:300])
    ms = (time.perf_counter() - t0) * 1000
    d.latency_ms = ms
    if ms > deadline_ms:
        return TimedResult(None, ms, True, f"deadline: {ms:.0f}ms > {deadline_ms:.0f}ms")
    return TimedResult(d, ms, False)


def concentration(probs: dict[str, float]) -> float:
    """Jev's documented Choice confidence: (n * p_max - 1) / (n - 1)."""
    n = len(probs)
    if n < 2:
        return 1.0
    return max(0.0, min(1.0, (n * max(probs.values()) - 1) / (n - 1)))


def direction_from_p_up(p_up: float) -> tuple[str, float, float]:
    """Map the yes/no answer "is the close 12 candles ahead higher?" to the typed direction.

    Returns (direction, direction_confidence, reflex_confidence):
      direction            long if p_up > 0.5, short if p_up < 0.5, neutral at exactly 0.5
      direction_confidence probability of the chosen side: max(p_up, 1 - p_up)
      reflex_confidence    the same concentration formula with n = 2: 2 * max - 1
    With two outcomes the gate's p > 0.80 and the pause line of 0.60 coincide.
    """
    p = float(p_up)
    if not (0.0 <= p <= 1.0):  # also rejects NaN
        raise ValueError(f"p_up must be in [0, 1], got {p_up!r}")
    direction = "long" if p > 0.5 else "short" if p < 0.5 else "neutral"
    side = max(p, 1.0 - p)
    return direction, side, concentration({"up": p, "down": 1.0 - p})
