"""Jev (TypeSafe System One) adapter.

API as documented at https://docs.typesafe.ai/api/system-one (read 2026-11-10,
Noul page re-read 2026-12-06):
  POST https://api.typesafe.ai/v1/systemone
  Authorization: Bearer <key>
  body: {"model", "state", "questions": {name: {"type": choice|score|noul, ...}}}
  answers: choice -> {choice, confidence, probabilities}; score -> {score,
  confidence, probabilities}; noul -> {noul} (probability of yes; a Noul has no
  separate confidence field).

Direction is a Noul since schema version 2: "is the close 12 candles ahead
higher than px?". Code maps the probability to long/short/neutral.

The key is read from JEV_API_KEY. It is never logged or written anywhere.
"""
from __future__ import annotations

import os
from typing import Optional

import requests

from ..types import ReflexDecision
from .base import ReflexError, direction_from_p_up
from .schema import questions_for

JEV_URL = "https://api.typesafe.ai/v1/systemone"


class JevReflex:
    name = "jev"

    def __init__(self, model: str = "jev-latest", timeout_s: float = 3.0, session=None,
                 extra_questions: Optional[dict] = None):
        self.model = model
        self.timeout_s = timeout_s
        self.session = session or requests.Session()
        # In a managed session a network proxy may inject the real credential;
        # the placeholder keeps the header well-formed there.
        self._key = os.environ.get("JEV_API_KEY") or "proxy-injected"
        # Measurement only: extra questions asked in the same request. Their raw answers
        # are kept in last_extra and never influence the decision.
        self.extra_questions = dict(extra_questions or {})
        self.last_extra: dict = {}

    def decide(self, snapshot: dict) -> ReflexDecision:
        questions = {**questions_for(snapshot), **self.extra_questions}
        body = {"model": self.model, "state": snapshot, "questions": questions}
        r = self.session.post(
            JEV_URL, json=body, timeout=self.timeout_s,
            headers={"Authorization": f"Bearer {self._key}", "Content-Type": "application/json"},
        )
        if r.status_code != 200:
            raise ReflexError(f"jev http {r.status_code}: {r.text[:200]}")
        payload = r.json()
        answers = payload.get("answers", {}) if isinstance(payload, dict) else {}
        self.last_extra = {k: answers.get(k) for k in self.extra_questions}
        return parse_jev(payload, has_book=snapshot.get("imbalance") is not None)


def parse_jev(payload: dict, has_book: bool) -> ReflexDecision:
    try:
        a = payload["answers"]
        d = a["direction"]
        if d.get("type", "noul") != "noul" or "noul" not in d:
            raise ValueError("direction must be a noul answer (schema version 2)")
        direction, side_p, concentration_ = direction_from_p_up(d["noul"])
        sq = a["setup_quality"]["probabilities"]
        toxic = a["toxic_flow"]["noul"] if (has_book and "toxic_flow" in a) else None
        return ReflexDecision(
            regime=a["regime"]["choice"],
            direction=direction,
            direction_confidence=side_p,
            reflex_confidence=concentration_,
            toxic_flow=toxic,
            setup_quality=int(max(sq, key=lambda k: sq[k])),
            risk_state=a["risk_state"]["choice"],
            model=str(payload.get("model", "jev")),
        )
    except (KeyError, TypeError, ValueError, AttributeError) as e:
        raise ReflexError(f"jev response did not match the schema: {e}") from e
