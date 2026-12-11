import numpy as np
import pandas as pd
from db import get_engine

CUTOFF = pd.Timestamp("2025-01-01")
rng = np.random.default_rng(42)  # fixed seed: results are reproducible

QUERY = """
SELECT f.*, e.exclusion_tier, e.excl_date
FROM core.mv_features f
LEFT JOIN (
    SELECT DISTINCT ON (npi) npi, exclusion_tier, excl_date
    FROM core.dim_exclusion
    ORDER BY npi, excl_date
) e USING (npi)
WHERE f.data_year = 2024 AND f.peer_n >= 30
"""

df = pd.read_sql(QUERY, get_engine())
df["excl_date"] = pd.to_datetime(df["excl_date"])

# Drop providers excluded before 2025: their 2024 billing may be contaminated.
df = df[~(df["excl_date"] < CUTOFF)].copy()

# Percentile features can be missing (no non-drug service lines). 0.5 = "average".
pcts = ["pctl_service_payment", "pctl_srvcs_per_bene", "pctl_top_line_share"]
for c in pcts:
    df[c] = df[c].fillna(0.5)

scores = {
    "payment": df["pctl_service_payment"],
    "units_per_patient": df["pctl_srvcs_per_bene"],
    "concentration": df["pctl_top_line_share"],
    "mean_of_three": df[pcts].mean(axis=1),
}

targets = {
    "fraud_or_program_crime": df["exclusion_tier"] == "fraud_or_program_crime",
    "any_exclusion": df["exclusion_tier"].notna(),
}


def wilson(hits, n, z=1.96):
    """95% Wilson interval for a proportion hits/n."""
    p = hits / n
    denom = 1 + z**2 / n
    center = (p + z**2 / (2 * n)) / denom
    half = z * np.sqrt(p * (1 - p) / n + z**2 / (4 * n**2)) / denom
    return center - half, center + half


def evaluate(score, y):
    score = score.to_numpy()
    y = y.to_numpy()
    pos = score[y]
    neg = np.sort(score[~y])

    # AUC = average, over positives, of the share of negatives they outscore
    # (ties count as half). Bootstrapping the positives gives an interval.
    lo = np.searchsorted(neg, pos, side="left")
    hi = np.searchsorted(neg, pos, side="right")
    pos_pct = (lo + hi) / 2 / len(neg)
    boots = rng.choice(pos_pct, size=(2000, len(pos))).mean(axis=1)
    auc_lo, auc_hi = np.percentile(boots, [2.5, 97.5])

    row = {"n_pos": len(pos), "auc [95% CI]": f"{pos_pct.mean():.3f} [{auc_lo:.3f}-{auc_hi:.3f}]"}
    for k in (0.01, 0.05, 0.10):
        thr = np.quantile(score, 1 - k)
        flagged = (score >= thr).mean()          # ties can flag more than k
        hits = int((pos >= thr).sum())
        r_lo, r_hi = wilson(hits, len(pos))
        row[f"top{int(k*100)}%: hits"] = f"{hits}/{len(pos)} [{r_lo:.2f}-{r_hi:.2f}]"
        row[f"top{int(k*100)}%: flagged"] = f"{flagged:.1%}"
        row[f"top{int(k*100)}%: lift"] = f"{(hits / len(pos)) / flagged:.2f}"
    return row


for tname, y_all in targets.items():
    keep = y_all | df["exclusion_tier"].isna()   # positives + never-excluded only
    print(f"\n=== Target: {tname} | positives={int(y_all.sum())}, "
          f"negatives={int((~y_all & keep).sum())} ===")
    rows = {}
    for sname, s in scores.items():
        rows[sname] = evaluate(s[keep], y_all[keep])
    print(pd.DataFrame(rows).T.to_string())