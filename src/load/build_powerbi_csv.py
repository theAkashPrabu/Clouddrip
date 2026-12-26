"""
build_powerbi_csv.py
Rebuilds the Gold star schema from the Silver Parquet files (no Azure needed)
and saves each table as a CSV in data/powerbi/ for Power BI.
"""
from pathlib import Path
import pandas as pd

SILVER = Path("data/silver")
OUT = Path("data/powerbi")
OUT.mkdir(parents=True, exist_ok=True)

# --- 1. Read the Silver files ---
bill = pd.read_parquet(SILVER / "harbourline_bill/harbourline_bill.parquet")
carbon = pd.read_parquet(SILVER / "carbon/carbon_intensity.parquet")
mix = pd.read_parquet(SILVER / "carbon/generation_mix.parquet")

# Azure region -> National Grid region id (same mapping as Phase 4)
REGION_MAP = {"uksouth": 13, "ukwest": 7}
bill["region_id"] = bill["RegionId"].str.lower().map(REGION_MAP)
bill["charge_date"] = pd.to_datetime(bill["x_ChargeDate"]).dt.date

# --- 2. dim_region: one row per grid region ---
dim_region = (carbon[["region_id", "region_name"]]
              .drop_duplicates().sort_values("region_id"))

# --- 3. dim_date: one row per day in the bill ---
dates = pd.to_datetime(pd.Series(sorted(bill["charge_date"].unique())))
dim_date = pd.DataFrame({
    "date_key": dates.dt.strftime("%Y%m%d").astype(int),
    "date": dates.dt.date,
    "day_name": dates.dt.day_name(),
    "is_weekend": dates.dt.day_of_week >= 5,
})

# --- 4. dim_resource: one row per resource (VM, disk, SQL DB) ---
dim_resource = (bill[["ResourceId", "ResourceName", "ResourceType", "ServiceName",
                      "SkuId", "x_Environment", "x_Team", "region_id"]]
                .drop_duplicates("ResourceId").reset_index(drop=True))
dim_resource.columns = ["resource_id", "resource_name", "resource_type", "service_name",
                        "sku", "environment", "team", "region_id"]
dim_resource.insert(0, "resource_key", dim_resource.index + 1)

# --- 5. fact_daily_cost: grain = one resource per day ---
key_lookup = dim_resource.set_index("resource_id")["resource_key"]
fact = (bill.groupby(["ResourceId", "charge_date"], as_index=False)
            .agg(consumed_quantity=("ConsumedQuantity", "sum"),
                 billed_cost_gbp=("BilledCost", "sum"),
                 effective_cost_gbp=("EffectiveCost", "sum"),
                 avg_cpu_percent=("x_AvgCpuPercent", "mean")))
fact["resource_key"] = fact["ResourceId"].map(key_lookup)
fact["date_key"] = pd.to_datetime(fact["charge_date"]).dt.strftime("%Y%m%d").astype(int)
fact = fact[["date_key", "resource_key", "consumed_quantity",
             "billed_cost_gbp", "effective_cost_gbp", "avg_cpu_percent"]]

# --- 6. Carbon: half-hourly fact + daily average ---
carbon["date"] = pd.to_datetime(carbon["period_start_utc"]).dt.date
daily_carbon = (carbon.groupby(["date", "region_id"], as_index=False)
                      ["intensity_g_per_kwh"].mean().round(1))

# --- 7. Recommendations: the final results from sql/05_recommendations.sql (Phase 7) ---
recs = pd.DataFrame([
    ["A", "Switch off idle VMs", 10, 3568.82, 82.0, 24.1],
    ["B", "Resize oversized VMs (D16 to D4)", 10, 3725.21, 82.5, 17.1],
    ["D", "Schedule dev VMs (weekdays 10h)", 30, 2623.67, 78.3, 16.2],
    ["F", "Move non-DR workloads to UK South", 1, 0.00, 0.0, 2.3],
], columns=["rec_code", "recommendation", "resource_count",
            "saving_gbp", "kwh_saved", "kg_co2_saved"])

# --- 8. Save everything ---
tables = {
    "dim_region": dim_region, "dim_date": dim_date, "dim_resource": dim_resource,
    "fact_daily_cost": fact, "fact_carbon_intensity": carbon.drop(columns="date"),
    "fact_daily_carbon": daily_carbon, "fact_generation_mix": mix,
    "gold_recommendations": recs,
}
for name, df in tables.items():
    df.to_csv(OUT / f"{name}.csv", index=False)
    print(f"✅ {name:22s} {len(df):>6,} rows")

print(f"\nTotal bill check: £{fact['billed_cost_gbp'].sum():,.2f} (should be £39,985.10)")