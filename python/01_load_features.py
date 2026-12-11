import os
import pandas as pd
from dotenv import load_dotenv
from sqlalchemy import create_engine
from sqlalchemy.engine import URL

load_dotenv()

url = URL.create(
    drivername="postgresql+psycopg2",
    username=os.getenv("DB_USER"),
    password=os.getenv("DB_PASSWORD"),
    host=os.getenv("DB_HOST"),
    port=int(os.getenv("DB_PORT")),
    database=os.getenv("DB_NAME"),
)
engine = create_engine(url)

query = """
SELECT f.*, e.exclusion_tier, e.excl_date
FROM core.mv_features f
LEFT JOIN (
    SELECT DISTINCT ON (npi) npi, exclusion_tier, excl_date
    FROM core.dim_exclusion
    ORDER BY npi, excl_date
) e USING (npi)
WHERE f.data_year = 2024
"""

df = pd.read_sql(query, engine)

print("shape:", df.shape)
print()
print("share of missing values per column:")
print(df.isna().mean().round(3))
print()
print("exclusion tiers (NaN = never excluded):")
print(df["exclusion_tier"].value_counts(dropna=False))