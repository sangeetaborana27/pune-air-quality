-- ============================================================
-- Pune AQI project: 02_diwali_and_data_gaps.sql
-- Run 01_basic_queries.sql first. Table: aqi_daily
-- Note: pandas stores `date` as TIMESTAMP, so we cast with ::date
--       when subtracting dates.
-- ============================================================

-- Run once after (re)loading the table: add the primary key
-- ALTER TABLE aqi_daily ADD PRIMARY KEY (date);

-- ---------- PART A: Data gaps ----------

-- A1. Missing AQI days per year since 2021
SELECT EXTRACT(YEAR FROM date) AS year,
       COUNT(*) FILTER (WHERE aqi IS NULL) AS missing_aqi_days,
       COUNT(*) AS total_days,
       ROUND(100.0 * COUNT(*) FILTER (WHERE aqi IS NULL) / COUNT(*), 1) AS pct_missing
FROM aqi_daily
WHERE date >= '2021-01-01'
GROUP BY 1
ORDER BY 1;

-- A2. The 5 longest runs of consecutive missing AQI days ("gaps and islands")
-- Idea: two ROW_NUMBER()s differ by a constant inside each unbroken run,
-- so that difference (grp) identifies the run.
WITH flagged AS (
    SELECT date,
           aqi IS NULL AS is_missing,
           ROW_NUMBER() OVER (ORDER BY date)
         - ROW_NUMBER() OVER (PARTITION BY (aqi IS NULL) ORDER BY date) AS grp
    FROM aqi_daily
    WHERE date >= '2021-01-01'
)
SELECT MIN(date)::date AS gap_start,
       MAX(date)::date AS gap_end,
       COUNT(*)        AS missing_days
FROM flagged
WHERE is_missing
GROUP BY grp
ORDER BY missing_days DESC
LIMIT 5;

-- ---------- PART B: Diwali effect in SQL ----------

-- B1. Small lookup table of Diwali (Lakshmi Puja) dates.
-- VERIFY these dates yourself before publishing; some years differ by a day by region.
DROP TABLE IF EXISTS diwali_dates;
CREATE TABLE diwali_dates (year INTEGER PRIMARY KEY, diwali_date DATE);
INSERT INTO diwali_dates VALUES
    (2021, '2021-11-04'),
    (2022, '2022-10-24'),
    (2023, '2023-11-12'),
    (2024, '2024-11-01'),
    (2025, '2025-10-20'),
    (2026, '2026-11-08');

-- B2. Average AQI before / around / after Diwali, with the number of days behind each average.
-- before = days -14 to -5, diwali = days -1 to +2, after = days +5 to +14
SELECT dd.year,
       ROUND(AVG(a.aqi) FILTER (WHERE a.date::date - dd.diwali_date BETWEEN -14 AND -5)::numeric, 1) AS before,
       ROUND(AVG(a.aqi) FILTER (WHERE a.date::date - dd.diwali_date BETWEEN -1 AND 2)::numeric, 1)   AS diwali,
       ROUND(AVG(a.aqi) FILTER (WHERE a.date::date - dd.diwali_date BETWEEN 5 AND 14)::numeric, 1)   AS after,
       COUNT(a.aqi) FILTER (WHERE a.date::date - dd.diwali_date BETWEEN -14 AND -5) AS n_before,
       COUNT(a.aqi) FILTER (WHERE a.date::date - dd.diwali_date BETWEEN -1 AND 2)   AS n_diwali,
       COUNT(a.aqi) FILTER (WHERE a.date::date - dd.diwali_date BETWEEN 5 AND 14)   AS n_after
FROM diwali_dates dd
JOIN aqi_daily a
  ON a.date::date BETWEEN dd.diwali_date - 14 AND dd.diwali_date + 14
GROUP BY dd.year
ORDER BY dd.year;
-- Check n_* columns: 2022 has almost no data in these windows, so ignore it.


SELECT * FROM diwali_dates ORDER BY year;


SELECT date, pm25, pm10, aqi FROM aqi_daily WHERE pm25 > 300 ORDER BY pm25 DESC;


SELECT * FROM aqi_daily;
SELECT * FROM diwali_dates;
SELECT * FROM diwali_summary;
SELECT * FROM forecast_results;
