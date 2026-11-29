-- 03a_list_columns.sql
-- What: lists every column in our CloudDrip tables, in order.
-- Why:  Phase 7 checks need the exact column names. It's like reading
--       the labels on each drawer before you start sorting.

SELECT
    c.TABLE_NAME,
    c.ORDINAL_POSITION AS pos,
    c.COLUMN_NAME,
    c.DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS AS c
WHERE c.TABLE_NAME IN (
    'dim_date', 'dim_region', 'dim_price', 'dim_resource',
    'fact_daily_cost', 'fact_carbon_intensity', 'fact_generation_mix',
    'dq_log'
)
ORDER BY c.TABLE_NAME, c.ORDINAL_POSITION;