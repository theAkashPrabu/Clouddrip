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

------------------------------------------------------------
-- 7.3 CO2 per recommendation
-- Energy model (Cloud Carbon Footprint coefficients for Azure):
--   watts per vCPU = 0.78 + util × (3.76 − 0.78),  × PUE 1.185
--   kWh = hours × vCPUs × watts × 1.185 / 1000
--   kg CO2 = kWh × grid g/kWh / 1000
------------------------------------------------------------
WITH vm AS (
    SELECT r.resource_name, r.region_id,
           CASE r.sku WHEN 'Standard_D4s_v5'  THEN 4
                      WHEN 'Standard_D8s_v5'  THEN 8
                      WHEN 'Standard_D16s_v5' THEN 16 END AS vcpu,
           f.consumed_quantity AS hours,                 -- VM usage is in hours
           f.avg_cpu_percent / 100.0 AS util,            -- 8.5% -> 0.085
           DATENAME(weekday, CONVERT(date, CAST(f.date_key AS CHAR(8)), 112)) AS day_name
    FROM fact_daily_cost f
    JOIN dim_resource r ON r.resource_key = f.resource_key
    WHERE f.avg_cpu_percent IS NOT NULL
),
grid AS (   -- average carbon intensity per region
    SELECT region_id, AVG(CAST(intensity_g_per_kwh AS DECIMAL(10,2))) AS g_per_kwh
    FROM fact_carbon_intensity
    GROUP BY region_id
),
e AS (      -- energy and CO2 for every VM-day
    SELECT vm.*, g.g_per_kwh,
           vm.hours * vm.vcpu * (0.78 + vm.util * 2.98) * 1.185 / 1000 AS kwh,
           -- energy if this VM were a D4 doing the same work (4x the CPU %, max 100%)
           vm.hours * 4 * (0.78 + IIF(vm.util * 4 > 1, 1, vm.util * 4) * 2.98) * 1.185 / 1000 AS kwh_as_d4
    FROM vm
    JOIN grid g ON g.region_id = vm.region_id
)
SELECT 'A Idle VMs' AS recommendation,
       CAST(SUM(kwh) AS DECIMAL(10,1)) AS kwh_saved,
       CAST(SUM(kwh * g_per_kwh) / 1000 AS DECIMAL(10,1)) AS kg_co2_saved
FROM e WHERE resource_name LIKE 'hl-legacy%' OR resource_name LIKE 'hl-report%'
UNION ALL
SELECT 'B Oversized VMs',
       CAST(SUM(kwh - kwh_as_d4) AS DECIMAL(10,1)),
       CAST(SUM((kwh - kwh_as_d4) * g_per_kwh) / 1000 AS DECIMAL(10,1))
FROM e WHERE resource_name LIKE 'hl-pricing%'
UNION ALL
SELECT 'D Dev always-on',
       CAST(SUM(CASE WHEN day_name IN ('Saturday','Sunday') THEN kwh ELSE kwh * 14.0/24 END) AS DECIMAL(10,1)),
       CAST(SUM(CASE WHEN day_name IN ('Saturday','Sunday') THEN kwh ELSE kwh * 14.0/24 END
                * g_per_kwh) / 1000 AS DECIMAL(10,1))
FROM e WHERE resource_name LIKE 'hl-dev%'
UNION ALL
SELECT 'Total VM footprint (all)',      -- context: the whole estate
       CAST(SUM(kwh) AS DECIMAL(10,1)),
       CAST(SUM(kwh * g_per_kwh) / 1000 AS DECIMAL(10,1))
FROM e;