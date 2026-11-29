-- 03_quality_checks.sql
-- What: runs 12 data quality checks on the Gold tables and saves
--       each result as one row in dq_log (with passed = 1 or 0).
-- Why:  before we tell Harbourline "you're wasting £10k", we must prove
--       the data is trustworthy. Like checking the scales before weighing.

DECLARE @run DATETIME2 = SYSUTCDATETIME();   -- one timestamp for this whole run

WITH checks AS (
    -- Each SELECT = one check: table, check name, expected, actual, allowed difference

    -- 1. No missing keys or costs in the cost fact
    SELECT 'fact_daily_cost' AS table_name, 'null keys or cost' AS check_name,
           CAST(0 AS DECIMAL(18,4)) AS expected_num,
           CAST((SELECT COUNT(*) FROM fact_daily_cost
                 WHERE date_key IS NULL OR resource_key IS NULL
                    OR billed_cost_gbp IS NULL) AS DECIMAL(18,4)) AS actual_num,
           CAST(0 AS DECIMAL(18,4)) AS tolerance
    UNION ALL
    -- 2. Grain check: only one row per resource per day
    SELECT 'fact_daily_cost', 'duplicate resource+date', 0,
           (SELECT COUNT(*) FROM (SELECT resource_key, date_key FROM fact_daily_cost
                                  GROUP BY resource_key, date_key
                                  HAVING COUNT(*) > 1) d), 0
    UNION ALL
    -- 3. Costs can't be negative
    SELECT 'fact_daily_cost', 'negative costs', 0,
           (SELECT COUNT(*) FROM fact_daily_cost
            WHERE billed_cost_gbp < 0 OR effective_cost_gbp < 0), 0
    UNION ALL
    -- 4. Total matches Silver (£39,985.10). Allow 10p for per-row rounding
    SELECT 'fact_daily_cost', 'total cost vs Silver', 39985.10,
           (SELECT SUM(billed_cost_gbp) FROM fact_daily_cost), 0.10
    UNION ALL
    -- 5. Every day of October is present (31 days)
    SELECT 'fact_daily_cost', 'distinct days (Oct)', 31,
           (SELECT COUNT(DISTINCT date_key) FROM fact_daily_cost), 0
    UNION ALL
    -- 6. CPU % must be between 0 and 100 (NULL is fine: disks/DBs have none)
    SELECT 'fact_daily_cost', 'cpu % out of range', 0,
           (SELECT COUNT(*) FROM fact_daily_cost
            WHERE avg_cpu_percent < 0 OR avg_cpu_percent > 100), 0
    UNION ALL
    -- 7. Orphans: every cost row's resource exists in dim_resource
    SELECT 'fact_daily_cost', 'orphan resource_key', 0,
           (SELECT COUNT(*) FROM fact_daily_cost f
            LEFT JOIN dim_resource r ON r.resource_key = f.resource_key
            WHERE r.resource_key IS NULL), 0
    UNION ALL
    -- 8. Orphans: every cost row's date exists in dim_date
    SELECT 'fact_daily_cost', 'orphan date_key', 0,
           (SELECT COUNT(*) FROM fact_daily_cost f
            LEFT JOIN dim_date d ON d.date_key = f.date_key
            WHERE d.date_key IS NULL), 0
    UNION ALL
    -- 9. Orphans: every resource's region exists in dim_region
    SELECT 'dim_resource', 'orphan region_id', 0,
           (SELECT COUNT(*) FROM dim_resource r
            LEFT JOIN dim_region g ON g.region_id = r.region_id
            WHERE g.region_id IS NULL), 0
    UNION ALL
    -- 10. Carbon intensity is present and realistic (0–1000 g/kWh)
    SELECT 'fact_carbon_intensity', 'null or out-of-range intensity', 0,
           (SELECT COUNT(*) FROM fact_carbon_intensity
            WHERE intensity_g_per_kwh IS NULL
               OR intensity_g_per_kwh < 0 OR intensity_g_per_kwh > 1000), 0
    UNION ALL
    -- 11. One reading per region per half-hour
    SELECT 'fact_carbon_intensity', 'duplicate region+period', 0,
           (SELECT COUNT(*) FROM (SELECT region_id, period_start_utc FROM fact_carbon_intensity
                                  GROUP BY region_id, period_start_utc
                                  HAVING COUNT(*) > 1) d), 0
    UNION ALL
    -- 12. Fuel mix adds up to ~100% for each region + half-hour (allow 1% rounding)
    SELECT 'fact_generation_mix', 'mix not ~100%', 0,
           (SELECT COUNT(*) FROM (SELECT region_id, period_start_utc FROM fact_generation_mix
                                  GROUP BY region_id, period_start_utc
                                  HAVING ABS(SUM(percent_share) - 100) > 1) d), 0
)
INSERT INTO dq_log (run_utc, table_name, check_name, expected, actual, passed)
SELECT @run, table_name, check_name,
       CONVERT(NVARCHAR(50), CAST(expected_num AS DECIMAL(18,2))),
       CONVERT(NVARCHAR(50), CAST(actual_num   AS DECIMAL(18,2))),
       CASE WHEN ABS(actual_num - expected_num) <= tolerance THEN 1 ELSE 0 END
FROM checks;

-- Show this run's results
SELECT table_name, check_name, expected, actual, passed
FROM dq_log
WHERE run_utc = (SELECT MAX(run_utc) FROM dq_log)
ORDER BY log_id;