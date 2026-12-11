import numpy as np
import pandas as pd
from db import get_engine

CUTOFF = pd.Timestamp("2025-01-01")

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


def load_data():
    df = pd.read_sql(QUERY, get_engine())
    df["excl_date"] = pd.to_datetime(df["excl_date"])
    df = df[~(df["excl_date"] < CUTOFF)].copy()
    return df.reset_index(drop=True)


def wilson(hits, n, z=1.96):
    p = hits / n
    denom = 1 + z**2 / n
    center = (p + z**2 / (2 * n)) / denom
    half = z * np.sqrt(p * (1 - p) / n + z**2 / (4 * n**2)) / denom
    return center - half, center + half


def evaluate(score, y, rng):
    score = np.asarray(score)
    y = np.asarray(y, dtype=bool)
    pos = score[y]
    neg = np.sort(score[~y])

    lo = np.searchsorted(neg, pos, side="left")
    hi = np.searchsorted(neg, pos, side="right")
    pos_pct = (lo + hi) / 2 / len(neg)
    boots = rng.choice(pos_pct, size=(2000, len(pos))).mean(axis=1)
    auc_lo, auc_hi = np.percentile(boots, [2.5, 97.5])

    row = {"n_pos": len(pos),
           "auc [95% CI]": f"{pos_pct.mean():.3f} [{auc_lo:.3f}-{auc_hi:.3f}]"}
    for k in (0.01, 0.05, 0.10):
        thr = np.quantile(score, 1 - k)
        flagged = (score >= thr).mean()
        hits = int((pos >= thr).sum())
        r_lo, r_hi = wilson(hits, len(pos))
        row[f"top{int(k*100)}%: hits"] = f"{hits}/{len(pos)} [{r_lo:.2f}-{r_hi:.2f}]"
        row[f"top{int(k*100)}%: lift"] = f"{(hits / len(pos)) / flagged:.2f}"
    return row

def build_features(df):
    """Same six features used in 03_models.py."""
    return pd.DataFrame({
        "z_payment": df["z_ln_service_payment"].fillna(0),
        "pctl_units": df["pctl_srvcs_per_bene"].fillna(0.5),
        "pctl_concentration": df["pctl_top_line_share"].fillna(0.5),
        "log_n_codes": np.log1p(df["n_service_codes"].fillna(0)),
        "drug_share": df["drug_share"],
        "skin_share": df["skin_share"],
    })