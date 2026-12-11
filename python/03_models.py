import numpy as np
import pandas as pd
from sklearn.ensemble import IsolationForest
from sklearn.linear_model import LogisticRegression
from sklearn.model_selection import StratifiedKFold, cross_val_predict
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from eval_utils import load_data, evaluate

rng = np.random.default_rng(42)
df = load_data()

X = pd.DataFrame({
    "z_payment": df["z_ln_service_payment"].fillna(0),
    "pctl_units": df["pctl_srvcs_per_bene"].fillna(0.5),
    "pctl_concentration": df["pctl_top_line_share"].fillna(0.5),
    "log_n_codes": np.log1p(df["n_service_codes"].fillna(0)),
    "drug_share": df["drug_share"],
    "skin_share": df["skin_share"],
})

# Unsupervised: no labels are used to fit this. Higher score = more anomalous.
iso = IsolationForest(n_estimators=200, random_state=42, n_jobs=-1)
iso.fit(X)
iso_score = pd.Series(-iso.score_samples(X), index=df.index)

units_baseline = df["pctl_srvcs_per_bene"].fillna(0.5)

targets = {
    "fraud_or_program_crime": df["exclusion_tier"] == "fraud_or_program_crime",
    "any_exclusion": df["exclusion_tier"].notna(),
}

for tname, y_all in targets.items():
    keep = y_all | df["exclusion_tier"].isna()   # positives + never-excluded only
    Xk, yk = X[keep], y_all[keep].astype(int)

    # Supervised: out-of-fold scores, so no provider is scored by a model that saw its label.
    model = make_pipeline(
        StandardScaler(),
        LogisticRegression(max_iter=1000, class_weight="balanced"),
    )
    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=42)
    oof = cross_val_predict(model, Xk, yk, cv=cv, method="decision_function")

    print(f"\n=== Target: {tname} | positives={int(yk.sum())}, negatives={int((yk == 0).sum())} ===")
    rows = {
        "baseline: units/patient": evaluate(units_baseline[keep], y_all[keep], rng),
        "isolation_forest": evaluate(iso_score[keep], y_all[keep], rng),
        "logistic_regression_cv": evaluate(oof, y_all[keep], rng),
    }
    print(pd.DataFrame(rows).T.to_string())