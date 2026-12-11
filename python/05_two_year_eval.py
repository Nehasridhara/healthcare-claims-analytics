import numpy as np
import pandas as pd
from db import get_engine
from eval_utils import evaluate

rng = np.random.default_rng(42)

QUERY = """
SELECT f.npi, f.data_year, f.peer_n, f.pctl_srvcs_per_bene,
       g.pctl_growth, g.status,
       e.exclusion_tier, e.excl_date
FROM core.mv_features f
LEFT JOIN core.mv_growth g USING (npi, data_year)
LEFT JOIN (
    SELECT DISTINCT ON (npi) npi, exclusion_tier, excl_date
    FROM core.dim_exclusion
    ORDER BY npi, excl_date
) e USING (npi)
"""

df_all = pd.read_sql(QUERY, get_engine())
df_all["excl_date"] = pd.to_datetime(df_all["excl_date"])


def prepare(year):
    """Billing year Y: positives are excluded on/after Jan 1 of Y+1.
    Providers excluded on or before the end of Y are dropped (billing may be contaminated)."""
    d = df_all[(df_all["data_year"] == year) & (df_all["peer_n"] >= 30)].copy()
    cutoff = pd.Timestamp(f"{year + 1}-01-01")
    d = d[~(d["excl_date"] < cutoff)]
    return d.reset_index(drop=True)


TARGETS = {
    "fraud_or_program_crime": lambda d: d["exclusion_tier"] == "fraud_or_program_crime",
    "any_exclusion": lambda d: d["exclusion_tier"].notna(),
}


def run_signal(d, score, y_all):
    if y_all.sum() < 5:      # too few positives to say anything
        return None
    keep = y_all | d["exclusion_tier"].isna()   # positives + never-excluded only
    return evaluate(score[keep], y_all[keep], rng)


for tname, make_y in TARGETS.items():
    rows = {}

    # Pre-registered check 1: replicate units/patient in both years.
    for year in (2023, 2024):
        d = prepare(year)
        rows[f"{year} units/patient"] = run_signal(
            d, d["pctl_srvcs_per_bene"].fillna(0.5), make_y(d))

    # Pre-registered check 2 (primary): growth percentile, providers without growth = 0.5.
    d24 = prepare(2024)
    rows["2024 growth (primary, NULL=0.5)"] = run_signal(
        d24, d24["pctl_growth"].fillna(0.5), make_y(d24))

    # Secondary, descriptive only: restricted to providers that have a growth value.
    elig = d24[d24["pctl_growth"].notna()].reset_index(drop=True)
    rows["2024 growth (eligible only)"] = run_signal(
        elig, elig["pctl_growth"], make_y(elig))

    rows = {k: v for k, v in rows.items() if v is not None}
    print(f"\n=== Target: {tname} ===")
    print(pd.DataFrame(rows).T.to_string())