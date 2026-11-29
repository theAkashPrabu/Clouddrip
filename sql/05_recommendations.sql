-- 05_recommendations.sql
-- What: builds gold_recommendations, one row per recommendation with
--       £ saving, kWh saved, kg CO2 saved and the assumption behind it.
-- Why:  Power BI (Phase 8) and the findings report (Phase 9) read from
--       one clean table, instead of repeating this logic everywhere.
-- CO2 model: CPU energy only (Cloud Carbon Footprint coefficients),
--            so the CO2 numbers are a conservative LOWER BOUND.

DROP TABLE IF EXISTS gold_recommendations;   -- safe to re-run

CREATE TABLE gold_recommendations (
    rec_code          CHAR(1)        NOT NULL PRIMARY KEY,
    recommendation    NVARCHAR(100)  NOT NULL,
    resources         NVARCHAR(100)  NOT NULL,
    vm_count          INT            NOT NULL,
    current_cost_gbp  DECIMAL(18,2)  NOT NULL,
    saving_gbp        DECIMAL(18,2)  NOT NULL,
    kwh_saved         DECIMAL(10,1)  NOT NULL,
    kg_co2_saved      DECIMAL(10,1)  NOT NULL,
    assumption        NVARCHAR(300)  NOT NULL,
    created_utc       DATETIME2      NOT NULL DEFAULT SYSUTCDATETIME()
);

WITH vm AS (               -- one row per VM per day
    SELECT r.resource_name, r.region_id, r.sku,
           CASE r.region_id WHEN 13 THEN 'uksouth' WHEN 7 THEN 'ukwest' END AS azure_region,
                      -- vCPUs: VM sizes, plus SQL databases (GP_Gen5_8 -> 8 vCores)
           CASE WHEN r.sku = 'Standard_D4s_v5'  THEN 4
                WHEN r.sku = 'Standard_D8s_v5'  THEN 8
                WHEN r.sku = 'Standard_D16s_v5' THEN 16
                WHEN r.sku LIKE 'GP_Gen5_%'     THEN TRY_CAST(REPLACE(r.sku, 'GP_Gen5_', '') AS INT)
           END AS vcpu,
           f.consumed_quantity AS hours,
           f.avg_cpu_percent / 100.0 AS util,
           f.billed_cost_gbp AS cost,
           DATENAME(weekday, CONVERT(date, CAST(f.date_key AS CHAR(8)), 112)) AS day_name
    FROM fact_daily_cost f
    JOIN dim_resource r ON r.resource_key = f.resource_key
    WHERE f.avg_cpu_percent IS NOT NULL            -- VMs only
),
grid AS (                  -- average g CO2 per kWh, per region
    SELECT region_id, AVG(CAST(intensity_g_per_kwh AS DECIMAL(10,2))) AS g_per_kwh
    FROM fact_carbon_intensity GROUP BY region_id
),
e AS (                     -- add energy, grid intensity and prices
    SELECT vm.*, g.g_per_kwh,
           (SELECT g_per_kwh FROM grid WHERE region_id = 13) AS g_uksouth,
           vm.hours * vm.vcpu * (0.78 + vm.util * 2.98) * 1.185 / 1000 AS kwh,
           vm.hours * 4 * (0.78 + IIF(vm.util * 4 > 1, 1, vm.util * 4) * 2.98) * 1.185 / 1000 AS kwh_as_d4,
           p.price_gbp   AS price_now,       -- this VM's own hourly price
           p4.price_gbp  AS price_d4,        -- a D4 in the same region
           puk.price_gbp AS price_uksouth    -- same VM size in UK South
    FROM vm
    JOIN grid g             ON g.region_id = vm.region_id
    LEFT JOIN dim_price p   ON p.sku   = vm.sku            AND p.azure_region  = vm.azure_region
    LEFT JOIN dim_price p4  ON p4.sku  = 'Standard_D4s_v5' AND p4.azure_region = vm.azure_region
    LEFT JOIN dim_price puk ON puk.sku = vm.sku            AND puk.azure_region = 'uksouth'
)
INSERT INTO gold_recommendations
    (rec_code, recommendation, resources, vm_count, current_cost_gbp,
     saving_gbp, kwh_saved, kg_co2_saved, assumption)
-- A: switch off idle VMs -> save all their cost and energy
SELECT 'A', 'Switch off idle VMs', 'hl-legacy, hl-report',
       COUNT(DISTINCT resource_name), SUM(cost), SUM(cost),
       SUM(kwh), SUM(kwh * g_per_kwh) / 1000,
       'Average CPU under 5% for all of October; confirm with owners before deleting.'
FROM e WHERE resource_name LIKE 'hl-legacy%' OR resource_name LIKE 'hl-report%'
UNION ALL
-- B: resize D16 -> D4 -> save the price difference, and the energy difference
SELECT 'B', 'Resize oversized VMs (D16 to D4)', 'hl-pricing',
       COUNT(DISTINCT resource_name), SUM(cost), SUM(cost * (1 - price_d4 / price_now)),
       SUM(kwh - kwh_as_d4), SUM((kwh - kwh_as_d4) * g_per_kwh) / 1000,
       'CPU 5-15% on D16; on a D4 it would run at about 20-48%, which is still safe.'
FROM e WHERE resource_name LIKE 'hl-pricing%'
UNION ALL
-- D: dev runs 10h on weekdays only -> save weekends + 14/24 of weekdays
SELECT 'D', 'Schedule dev VMs (weekdays 10h)', 'hl-dev',
       COUNT(DISTINCT resource_name), SUM(cost),
       SUM(CASE WHEN day_name IN ('Saturday','Sunday') THEN cost ELSE cost * 14.0/24 END),
       SUM(CASE WHEN day_name IN ('Saturday','Sunday') THEN kwh  ELSE kwh  * 14.0/24 END),
       SUM(CASE WHEN day_name IN ('Saturday','Sunday') THEN kwh  ELSE kwh  * 14.0/24 END * g_per_kwh) / 1000,
       'Developers work weekday daytime; VMs auto-start/stop on a schedule.'
FROM e WHERE resource_name LIKE 'hl-dev%'
UNION ALL
-- F: move UK West VMs that are NOT disaster recovery and NOT already switched off (A)
SELECT 'F', 'Move non-DR workloads to UK South', 'sql-finance (UK West)',
       COUNT(DISTINCT resource_name), ISNULL(SUM(cost), 0),
       ISNULL(SUM(cost * (1 - price_uksouth / price_now)), 0),
       0,                                         -- same energy, just a cleaner grid
       ISNULL(SUM(kwh * (g_per_kwh - g_uksouth)) / 1000, 0),
       'South Wales grid is dirtier than London; DR must stay in a second region.'
FROM e
WHERE region_id = 7
  AND resource_name NOT LIKE 'hl-dr%'
  AND resource_name NOT LIKE 'hl-legacy%'
  AND resource_name NOT LIKE 'hl-report%';

-- Show the result
SELECT rec_code, recommendation, vm_count, current_cost_gbp, saving_gbp, kwh_saved, kg_co2_saved
FROM gold_recommendations ORDER BY rec_code;
