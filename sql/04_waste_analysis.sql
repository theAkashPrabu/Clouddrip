-- 04_waste_analysis.sql (Part 1)
-- What: finds two kinds of waste in Harbourline's October bill.
--   A = idle VMs (switched on but doing almost nothing)
--   D = dev VMs running 24/7 when developers only work weekday daytime
-- Why: this is the money the client can save. It's the heart of CloudDrip.
-- Tip: only VMs have a CPU reading, so "avg_cpu_percent IS NOT NULL" = VMs only.

------------------------------------------------------------
-- A. IDLE VMs: average CPU under 5% across the whole month
------------------------------------------------------------
WITH vm_month AS (
    SELECT r.resource_name, r.sku, r.environment, r.region_id,
           AVG(f.avg_cpu_percent) AS avg_cpu,
           SUM(f.billed_cost_gbp) AS oct_cost_gbp
    FROM fact_daily_cost f
    JOIN dim_resource r ON r.resource_key = f.resource_key
    WHERE f.avg_cpu_percent IS NOT NULL
    GROUP BY r.resource_name, r.sku, r.environment, r.region_id
)
SELECT 'A Idle VMs' AS waste_type,
       COUNT(*) AS vm_count,
       CAST(AVG(avg_cpu) AS DECIMAL(5,2)) AS avg_cpu,
       CAST(SUM(oct_cost_gbp) AS DECIMAL(18,2)) AS saving_gbp  -- switch off = save it all
FROM vm_month
WHERE avg_cpu < 5;

------------------------------------------------------------
-- D. DEV ALWAYS-ON: hl-dev VMs run 24h, 7 days a week.
--    Proposal: run them 10h a day on weekdays only (like hl-test).
--    Saving = all weekend cost + 14/24 of weekday cost.
------------------------------------------------------------
WITH dev_days AS (
    SELECT f.billed_cost_gbp,
           -- turn 20261004 into a real date, then get the day name
           DATENAME(weekday, CONVERT(date, CAST(f.date_key AS CHAR(8)), 112)) AS day_name
    FROM fact_daily_cost f
    JOIN dim_resource r ON r.resource_key = f.resource_key
    WHERE r.resource_name LIKE 'hl-dev%'
      AND f.avg_cpu_percent IS NOT NULL          -- VMs only, not their disks
)
SELECT 'D Dev always-on' AS waste_type,
       CAST(SUM(billed_cost_gbp) AS DECIMAL(18,2)) AS current_cost_gbp,
       CAST(SUM(CASE WHEN day_name IN ('Saturday','Sunday') THEN billed_cost_gbp
                     ELSE billed_cost_gbp * 14.0 / 24 END) AS DECIMAL(18,2)) AS saving_gbp
FROM dev_days;
-- Peek at the price table and at the VM SKUs in the bill,
-- so we can match them up (SkuId vs price name).
SELECT * FROM dim_price;

SELECT DISTINCT sku FROM dim_resource
WHERE resource_name LIKE 'hl-pricing%';

------------------------------------------------------------
-- B. OVERSIZED VMs: D16 VMs with low CPU (5–15%).
--    A D4 has 1/4 of the power, so CPU would be ~20–48%. Still safe.
--    Saving = current cost × (1 − D4 price / D16 price), same region.
------------------------------------------------------------
WITH oversized AS (
    SELECT r.resource_name, r.sku,
           -- dim_resource stores the carbon region id; turn it into the Azure region name
           CASE r.region_id WHEN 13 THEN 'uksouth' WHEN 7 THEN 'ukwest' END AS azure_region,
           AVG(f.avg_cpu_percent) AS avg_cpu,
           SUM(f.billed_cost_gbp)  AS oct_cost_gbp
    FROM fact_daily_cost f
    JOIN dim_resource r ON r.resource_key = f.resource_key
    WHERE f.avg_cpu_percent IS NOT NULL
      AND r.sku = 'Standard_D16s_v5'
    GROUP BY r.resource_name, r.sku, r.region_id
    HAVING AVG(f.avg_cpu_percent) BETWEEN 5 AND 15
)
SELECT 'B Oversized VMs' AS waste_type,
       COUNT(*) AS vm_count,
       CAST(AVG(o.avg_cpu) AS DECIMAL(5,2)) AS avg_cpu,
       CAST(SUM(o.oct_cost_gbp) AS DECIMAL(18,2)) AS current_cost_gbp,
       CAST(SUM(o.oct_cost_gbp * (1 - p4.price_gbp / p16.price_gbp)) AS DECIMAL(18,2)) AS saving_gbp
FROM oversized o
JOIN dim_price p16 ON p16.sku = 'Standard_D16s_v5' AND p16.azure_region = o.azure_region
JOIN dim_price p4  ON p4.sku  = 'Standard_D4s_v5'  AND p4.azure_region  = o.azure_region;