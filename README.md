# Healthcare Claims Analytics

Medicare physician billing analysis on CMS public data, using PostgreSQL, SQL, Python and Power BI.
The output ranks billing *profiles* for review. **It is not evidence of fraud or misconduct.**
No provider names appear in the dashboard or in this repository's outputs.

## Data

| Source | What | Size |
|---|---|---|
| CMS Medicare Physician & Other Practitioners, by Provider and Service | Provider x procedure code x place of service, 2023 and 2024 | 9,660,647 and 9,781,673 rows; $93.7B and $97.3B in Medicare payments |
| OIG List of Excluded Individuals/Entities (LEIE) | Providers barred from federal health programs | 84,224 rows; 9,023 carry an NPI; 163 of those appear in 2024 billing |

## Findings

1. **A single product category dominated my first outlier score.** My first score (payment z-score within
   specialty) put skin-substitute billers (81 HCPCS codes, identified by a description rule) at the top: 457 of the
   top 1,000. About 0.1% of providers bill this category. After scoring skin substitutes separately, 24 of the top
   1,000 remained.
2. **Payment growth 2023 to 2024 (scored individuals): +$3.65B.** Skin substitutes +$1.82B, other drugs +$1.15B,
   services +$0.69B. Providers billing skin substitutes rose from 906 to 1,217.
3. **More than half of the matched OIG exclusions are license actions, not billing conduct.** Of the 163 matched
   NPIs: 87 license-related, 58 fraud or program-related crime, 14 controlled-substance, 2 patient abuse, 2 other.
4. **Weak but consistent signal.** The maximum services-per-patient percentile (within specialty) separates
   providers excluded after the billing year with AUC 0.627 [0.566-0.689] (2023 billing, 91 positives) and
   0.630 [0.548-0.714] (2024 billing, 48 positives); top-5% lift 3.1 and 3.75. I chose this signal after seeing
   the 2024 results, and the two years share most of their positives, so this is a consistency check, not
   independent proof.
5. **More complex models did not help.** Isolation Forest AUC 0.635 [0.559-0.709] and a cross-validated logistic
   regression 0.533 [0.446-0.613], against 0.630 for the simple signal (fraud-type target, 2024). The intervals
   overlap, and with 48 positives nothing can be separated reliably.
6. **A pre-registered hypothesis failed.** I expected sudden growth in service payment to indicate risk. It pointed
   the other way: AUC 0.368 [0.270-0.460]. I did not report it as a signal, because flipping its sign afterwards
   would be selecting on the result.
7. **The anomaly score mostly measures drug-heavy billing.** Providers with a drug share of at least 5% are 7.0%
   of scored providers but 65.4% of the top 5% by anomaly score. Rheumatology's flagged share falls from 40.5% to
   1.5% among providers with drug share under 5%.
8. **Indexing (single runs on my laptop, cold cache unless stated):** a state-and-specialty filter on 1.2M providers
   went from 819.7 ms to 0.706 ms (182.3 ms to 0.444 ms warm); a procedure-code filter on 9.8M rows went from
   1,101.8 ms to 452.1 ms (710.9 ms to 206.3 ms warm). See `sql/11_benchmark_before.sql` and
   `sql/12_create_indexes.sql`.

## Dashboard

`docs/dashboard.pdf` (three pages, built in Power BI Desktop from the views in `sql/22_dashboard_view.sql` and
`sql/29_dash_trend.sql`; the `.pbix` is not tracked): an executive overview, payment trends with skin-substitute
growth, and validation results with limitations. The data are an imported snapshot.

## Method

1. **Staging.** Both source files are loaded as all-text columns, so the first load cannot fail on odd values.
   Types are applied in SQL afterwards.
2. **Star schema** (`core` schema): `dim_provider`, `dim_procedure`, `dim_exclusion`, `dim_geo`, and `fact_billing`
   at the grain provider x code x place of service x year. Total payment is a generated column
   (services x average payment), because the file only contains per-service averages.
3. **Checks before loading:** uniqueness at the fact grain, constraint values, numeric parsing, cross-year drift.
   After each load, row counts and total payment were reconciled against staging to the dollar.
4. **Peer-relative features** (window functions): log-payment z-scores and percentile ranks within specialty and
   year, for individuals only, requiring a peer group of at least 30. Payment is split into skin substitutes,
   other drugs and services.
5. **Growth features** with `LAG()`, and a geographic rollup with a recursive CTE.
6. **Evaluation:** positives are providers excluded on or after January 1 of the year after the billing year;
   earlier exclusions are dropped. Intervals are bootstrap (AUC) and Wilson (proportions). The 2023 replication and
   the growth test were fixed in advance.

## Repository

```
sql/        numbered SQL files (schema, loads, checks, features, validation, dashboard views)
python/     db.py (connection), eval_utils.py, 01-05 scripts (load, baseline, models, write scores, two-year evaluation)
docs/       dashboard.pdf, validation_results.csv
.env.example  connection settings template
```

## Reproducing

Tested versions: PostgreSQL 18.6, Python 3.11.9. **I have not rebuilt the project from scratch end to end**, so
treat the steps as a guide.

1. Create a database and a limited role; copy `.env.example` to `.env` and fill in the password.
2. `pip install -r requirements.txt`
3. Download the CMS files for 2023 and 2024 and the LEIE CSV into `data/raw/` (not tracked).
4. Run the SQL files in numeric order with `psql -f`, except: run `python/04_write_scores.py` before
   `sql/22_dashboard_view.sql`. `sql/02_load_staging.sql` and `sql/24_load_staging_2023.sql` contain
   machine-specific paths and `\copy` commands. Edit the paths, and run each load once only, because a second
   run duplicates the rows.
5. Run the Python scripts in order; they read from the database.

## Limitations

- **Aggregated data.** One row is a provider's annual total for a code, not a claim. Findings are billing
  profiles, not evidence about any claim. There is no distinct patient count per provider, so I did not compute one.
- **Labels.** The exclusion list contains only people who were caught, with a lag, and only about 11% of its rows
  carry an NPI. Fewer than half of the matched exclusions relate to billing conduct. Positives are few (48
  fraud-type after 2024 billing, 91 after 2023 billing), so every estimate is wide, and true precision cannot be
  computed.
- **Selection and overlap.** The best signal was chosen after seeing 2024 results; the 2023 check overlaps with it.
  I report single-run bootstrap intervals and did not run a formal test of differences between models.
- **Skin-substitute category** is defined by a description match (81 codes), not an official CMS list. My $3.75B
  for 2024 covers scored individuals only and I did not reconcile it with published totals.
- **The CMS drug flag is inconsistent** (for example, one skin-substitute code is flagged as non-drug), and I used
  the 2024 flag for codes whose flag changed (20 codes).
- **Dimension attributes** keep the latest values: 2023 peer groups use 2024 specialty for the 0.64% of providers
  whose specialty changed. CMS specialty is coarse, so some outliers are subspecialists.
- **Thresholds are my choices:** peer group of at least 30, prior-year service payment of at least $10,000 for
  growth, a drug share of 5% for "drug-heavy", and a Census-region assignment I wrote from memory.
- **Scope:** individuals only; Medicare fee-for-service only; about 3,500 providers in territories, military, or
  placeholder state codes sit outside the geographic hierarchy.
- **The anomaly score** mostly reflects drug-heavy billing (finding 7) and is a billing-profile indicator, not a
  risk score.