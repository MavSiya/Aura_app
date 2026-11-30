"""Per-trigger explanations for a forecast.

Each population model is Imputer -> Scaler -> clip -> LogisticRegression, so the
log-odds contribution of feature j is exactly coef_j * x_j (x after the pipeline).
We sum contributions by source trigger and scale by the reliability factor r
(formula 2.9 in Rozdil 2). Custom triggers contribute weight * centered value,
which the model already reports as `log_odds_adjustment`.

These are directions and strengths, NOT percentages of risk.
"""

from app.ml import pamp7_v15_2_optimized as pamp7

# Contribution (log-odds) at which strength becomes medium / high.
MEDIUM = 0.15
HIGH = 0.40


def population_contributions(model, g, horizons=range(1, pamp7.H + 1)) -> dict[str, float]:
    """Mean log-odds contribution per standard trigger over the given horizons, for the last day of g."""
    features = pamp7.design(g).iloc[[-1]]
    reliability = float(pamp7.evidence(g)[-1])
    totals: dict[str, float] = {}
    for h in horizons:
        pipe = model.models[h - 1]
        if isinstance(pipe, float):  # degenerate horizon: constant prior
            continue
        imputer, scaler, clipper, lr = (step for _, step in pipe.steps)
        x = clipper.transform(scaler.transform(imputer.transform(features)))[0]
        names = list(imputer.get_feature_names_out(features.columns))
        contrib = lr.coef_[0] * x * reliability
        for name, c in zip(names, contrib):
            source = _source_trigger(name)
            if source:
                totals[source] = totals.get(source, 0.0) + float(c) / len(horizons)
    return totals


def logged_only(contributions: dict[str, float], g) -> dict[str, float]:
    """Drop triggers the user never logged.

    An unlogged trigger still moves the log-odds through its missing-indicator and
    imputed features, but showing "weather change raises your risk" to someone who
    never reported weather would be misleading. The math is unchanged; only the
    displayed list is filtered.
    """
    return {k: v for k, v in contributions.items() if k in g.columns and g[k].notna().any()}


def _source_trigger(feature_name: str) -> str | None:
    base = feature_name.removeprefix("missingindicator_")
    for trigger in pamp7.TRIGGERS:
        if base.startswith(trigger + "_"):
            return trigger
    return None  # migraine-history features are not user-actionable triggers


def strength(value: float) -> str:
    a = abs(value)
    return "high" if a >= HIGH else "medium" if a >= MEDIUM else "low"


def rank(contributions: dict[str, float], limit: int = 5) -> list[tuple[str, float]]:
    items = [(k, v) for k, v in contributions.items() if abs(v) >= 0.05]
    return sorted(items, key=lambda kv: abs(kv[1]), reverse=True)[:limit]
