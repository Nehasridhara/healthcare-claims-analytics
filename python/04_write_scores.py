import pandas as pd
from sklearn.ensemble import IsolationForest
from sqlalchemy import text
from db import get_engine
from eval_utils import build_features

engine = get_engine()

# All scored providers (no exclusion join: the dashboard needs everyone).
df = pd.read_sql(
    "SELECT * FROM core.mv_features WHERE data_year = 2024 AND peer_n >= 30", engine
)
X = build_features(df)

iso = IsolationForest(n_estimators=200, random_state=42, n_jobs=-1)
iso.fit(X)

out = df[["npi", "data_year"]].copy()
out["iso_score"] = -iso.score_samples(X)           # higher = more anomalous
out["iso_pctl"] = out["iso_score"].rank(pct=True)  # 0 to 1 within all providers

out.to_sql("provider_scores", engine, schema="core", if_exists="replace",
           index=False, chunksize=50000, method="multi")

with engine.begin() as conn:
    conn.execute(text("ALTER TABLE core.provider_scores ADD PRIMARY KEY (npi, data_year)"))

with engine.connect() as conn:
    print(conn.execute(text(
        "SELECT count(*), round(min(iso_pctl)::numeric,4), round(max(iso_pctl)::numeric,4) "
        "FROM core.provider_scores")).fetchone())