-- ============================================================
-- Pune AQI project: 01_basic_queries.sql
-- Database: pune_aqi   Table: aqi_daily (one row per day)
-- Columns: date, aqi, category, pm25, pm10, no2, so2, co, o3,
--          temp_mean, temp_max, temp_min, sunshine_s, rain_mm,
--          wind_max, wind_dir, humidity, pressure
-- Notes: weather exists only from 2021-01-01; AQI is NULL on missing days.
-- ============================================================

-- ---------- PART A: Learning queries ----------

-- A1. Look at the first rows
SELECT * FROM aqi_daily LIMIT 5;

-- A2. Select specific columns
SELECT date, aqi, pm25, pm10 FROM aqi_daily LIMIT 5;

-- A3. Highest AQI days (WHERE + ORDER BY)
-- the top row: AQI 435 on 2018-02-26 has no PM2.5/PM10 values
SELECT date, aqi, pm25, pm10
FROM aqi_daily
WHERE aqi > 250
ORDER BY aqi DESC
LIMIT 5;

-- A4. NULL handling: always use IS NULL, never = NULL
SELECT COUNT(*) FROM aqi_daily WHERE aqi IS NULL;

-- A5. Basic table check (aggregates)
SELECT COUNT(*)   AS total_rows,
       COUNT(aqi) AS rows_with_aqi,
       MIN(date)  AS first_day,
       MAX(date)  AS last_day
FROM aqi_daily;

-- A6. Overall AQI summary since 2021
SELECT ROUND(AVG(aqi)::numeric, 1) AS avg_aqi, MIN(aqi) AS min_aqi, MAX(aqi) AS max_aqi
FROM aqi_daily
WHERE date >= '2021-01-01';

-- A7. Average AQI per year (GROUP BY)
SELECT EXTRACT(YEAR FROM date) AS year,
       ROUND(AVG(aqi)::numeric, 1) AS avg_aqi,
       COUNT(aqi) AS days_with_data
FROM aqi_daily
GROUP BY EXTRACT(YEAR FROM date)
ORDER BY year;

-- A8. Average AQI per calendar month (HAVING filters after grouping)
SELECT EXTRACT(MONTH FROM date) AS month, ROUND(AVG(aqi)::numeric, 1) AS avg_aqi
FROM aqi_daily
GROUP BY EXTRACT(MONTH FROM date)
HAVING COUNT(aqi) > 300
ORDER BY month;

-- A9. Own AQI category labels (CASE)
SELECT date, aqi,
       CASE WHEN aqi <= 50  THEN 'Good'
            WHEN aqi <= 100 THEN 'Satisfactory'
            WHEN aqi <= 200 THEN 'Moderate'
            WHEN aqi <= 300 THEN 'Poor'
            WHEN aqi <= 400 THEN 'Very Poor'
            ELSE 'Severe' END AS my_category
FROM aqi_daily
WHERE aqi IS NOT NULL
LIMIT 5;

-- A10. Days above 200 per year (FILTER)
SELECT EXTRACT(YEAR FROM date) AS year,
       COUNT(*) FILTER (WHERE aqi > 200) AS poor_days,
       COUNT(aqi) AS days_with_data
FROM aqi_daily
GROUP BY EXTRACT(YEAR FROM date)
ORDER BY year;

-- A11. Yesterday's AQI and the day-to-day change (LAG window function)
SELECT date, aqi,
       LAG(aqi) OVER (ORDER BY date) AS yesterday_aqi,
       aqi - LAG(aqi) OVER (ORDER BY date) AS change
FROM aqi_daily
WHERE date >= '2025-11-01'
ORDER BY date;

-- A12. 7-day rolling average
SELECT date, aqi,
       ROUND(AVG(aqi) OVER (ORDER BY date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)::numeric, 1) AS rolling_7d
FROM aqi_daily
WHERE date >= '2025-10-01'
ORDER BY date;

-- A13. Rank months within a year (CTE + RANK)
WITH monthly AS (
    SELECT EXTRACT(YEAR FROM date) AS year,
           EXTRACT(MONTH FROM date) AS month,
           AVG(aqi) AS avg_aqi
    FROM aqi_daily
    WHERE aqi IS NOT NULL
    GROUP BY 1, 2
)
SELECT year, month, ROUND(avg_aqi::numeric, 1) AS avg_aqi,
       RANK() OVER (PARTITION BY year ORDER BY avg_aqi DESC) AS rank_in_year
FROM monthly
WHERE year = 2024
ORDER BY rank_in_year;

-- A14. Data-quality check: missing values since 2021
SELECT COUNT(*) FILTER (WHERE aqi IS NULL)  AS missing_aqi,
       COUNT(*) FILTER (WHERE pm25 IS NULL) AS missing_pm25
FROM aqi_daily
WHERE date >= '2021-01-01';


-- ---------- PART B: Practice tasks (answers) ----------

-- B1. 10 days with the highest PM10 since 2021
-- Several top days follow Diwali (2023-11-13, 2024-11-02). Check 2022-01-23:
-- PM10 is 277 but AQI is only 132, so AQI and same-day PM10 do not always agree.
SELECT date, pm10, aqi
FROM aqi_daily
WHERE date >= '2021-01-01' AND pm10 IS NOT NULL
ORDER BY pm10 DESC
LIMIT 10;

-- B2. Average AQI by season
SELECT CASE WHEN EXTRACT(MONTH FROM date) IN (12, 1, 2) THEN 'Winter (Dec-Feb)'
            WHEN EXTRACT(MONTH FROM date) IN (3, 4, 5)  THEN 'Summer (Mar-May)'
            WHEN EXTRACT(MONTH FROM date) IN (6, 7, 8, 9) THEN 'Monsoon (Jun-Sep)'
            ELSE 'Post-monsoon (Oct-Nov)' END AS season,
       ROUND(AVG(aqi)::numeric, 1) AS avg_aqi,
       COUNT(aqi) AS days_with_data
FROM aqi_daily
WHERE aqi IS NOT NULL
GROUP BY 1
ORDER BY avg_aqi DESC;

-- B3. Days above 150 per year, with the share of days that had data
-- Compare the percentage, not the count: 2015 starts in August and 2022 has gaps.
SELECT EXTRACT(YEAR FROM date) AS year,
       COUNT(*) FILTER (WHERE aqi > 150) AS days_above_150,
       COUNT(aqi) AS days_with_data,
       ROUND(100.0 * COUNT(*) FILTER (WHERE aqi > 150) / NULLIF(COUNT(aqi), 0), 1) AS pct_days_above_150
FROM aqi_daily
GROUP BY 1
ORDER BY 1;

-- B4. Rainiest month of each year (weather data starts in 2021)
WITH monthly AS (
    SELECT EXTRACT(YEAR FROM date) AS year,
           EXTRACT(MONTH FROM date) AS month,
           SUM(rain_mm) AS total_rain_mm
    FROM aqi_daily
    WHERE rain_mm IS NOT NULL
    GROUP BY 1, 2
),
ranked AS (
    SELECT *, RANK() OVER (PARTITION BY year ORDER BY total_rain_mm DESC) AS rnk
    FROM monthly
)
SELECT year, month, ROUND(total_rain_mm::numeric, 1) AS total_rain_mm
FROM ranked
WHERE rnk = 1
ORDER BY year;

-- B5. Average AQI on rainy vs dry days
-- Careful: dry days are mostly winter, so season also drives this difference.
SELECT CASE WHEN rain_mm > 10 THEN 'Heavy rain (>10 mm)'
            WHEN rain_mm = 0  THEN 'No rain'
            ELSE 'Light rain (0-10 mm)' END AS rain_group,
       ROUND(AVG(aqi)::numeric, 1) AS avg_aqi,
       COUNT(*) AS days
FROM aqi_daily
WHERE rain_mm IS NOT NULL AND aqi IS NOT NULL
GROUP BY 1
ORDER BY avg_aqi DESC;



-- alter table aqi_daily add primary key(date);
-- SELECT COUNT(*) FROM aqi_daily; 
-- SELECT COUNT(temp_mean) FROM aqi_daily
-- WHERE date BETWEEN '2021-01-01' AND '2026-11-30';
-- SELECT ROUND(SUM(rain_mm)::numeric, 1) FROM aqi_daily
-- WHERE date BETWEEN '2022-07-01' AND '2022-07-31'; 

