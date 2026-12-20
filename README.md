# Pune Air Quality: Analysis, Forecasting and Dashboard

An end-to-end data science project on Pune's daily air quality (AQI): data cleaning in Python, analysis in SQL (PostgreSQL), machine learning and deep learning forecasts, and a three-page Power BI dashboard.

**Headline results**
- Winter (Dec-Feb) AQI averages **144**, about twice the monsoon level (**72**).
- A Random Forest flags **89% of high-pollution days** (AQI > 150) a day ahead, against 67% for the naive "tomorrow = today" rule.
- For predicting the AQI value itself, gains over the naive baseline are modest (MAE 12.5 vs 13.0), because daily AQI is highly persistent.

## Business questions
1. Which seasons and months have the worst air?
2. Is Pune's air getting better or worse over time?
3. Is there a weekday/weekend effect?
4. Which pollutants and weather factors drive AQI?
5. Is there a Diwali effect?
6. Can next-day AQI, and high-pollution days, be predicted?

## Data
| Data | Source | Period |
|---|---|---|
| Daily AQI, PM2.5, PM10, NO2, SO2, CO, O3 (Pune) | CPCB National AQI bulletin and CAAQMS data, analysed by EnviroCatalysts (India Air Quality Portal): [Reports & Downloads](https://airquality.aqmsat.com/downloads) | Aug 2015 - Dec 2026 |
| Daily weather (temperature, rain, wind, humidity, pressure) | [Open-Meteo Historical Weather API](https://open-meteo.com/en/docs/historical-weather-api), Pune (18.52 N, 73.87 E) | Jan 2021 - Nov 2026 |

Data credit: "Source: Central Pollution Control Board (CPCB), National AQI bulletin and CAAQMS data; analysis by EnviroCatalysts, India Air Quality Portal." Recent data is provisional and may be revised by CPCB.

Raw files are not stored in this repository. Download them from the sources above and place them in the `Raw Data/` folder (see *How to run*). The notebook writes the cleaned datasets (`aqi_daily_merged.csv`, `aqi_daily_cleaned_2021_onwards.csv` and `model_features.csv`) to the `Clean Data/` folder.

## Data cleaning decisions
- Merged all files onto one full daily calendar (4,126 days), so no pollutant or weather value is lost on days without an AQI reading.
- The AQI target is **never imputed**. 3,783 days have an AQI.
- Pollutant and weather gaps of up to 3 days were linearly interpolated; longer gaps were left empty.
- Modelling uses **2021 onwards**, when weather data exists.
- Training rows with empty lag features were dropped.
- Features trimmed for the model: `SO2` (weak, most gaps), `wind_dir` (an angle), day of week (no effect). Tested: dropping them changed error by about 0.05 MAE.

## Key findings (SQL and Python EDA)
| Finding | Result |
|---|---|
| Worst / best season | Winter 144.2, post-monsoon 129.3, summer 101.6, monsoon 71.5 |
| Worst / best month | Dec 156.5, Nov 147.9, Jan 143.6; Jul and Aug about 69 |
| Days above 150 | 636 of 3,783 (16.8%) |
| Long-term trend | No clear improvement or worsening |
| Weekday effect | None (average 105-108 on every day) |
| Correlation with AQI | PM10 0.86, PM2.5 0.85, humidity -0.58, wind -0.46, rain -0.34 |
| Rain (2021 onwards) | No rain 128.9, light rain 78.8, heavy rain 65.3 (season also contributes) |

Seasons follow a simple convention: winter Dec-Feb, summer Mar-May, monsoon Jun-Sep, post-monsoon Oct-Nov. November (147.9) is almost as polluted as winter, and Nov-Feb together average 145.2.

### Diwali effect
Average AQI in the 4-day window around Diwali, against the 10 days before and the 10 days after (Diwali dates used: 2021-11-04, 2022-10-24, 2023-11-12, 2024-11-01, 2025-10-20, 2026-11-08):

| Year | Before | Diwali | After |
|---|---|---|---|
| 2021 | 97.7 | 118.5 | 164.8 |
| 2023 | 161.5 | 179.5 | 140.4 |
| 2024 | 85.9 | 145.8 | 141.4 |
| 2025 | 103.8 | 144.3 | 58.0 |
| 2026 | 102.8 | 200.0 | 157.8 |

A clear spike appears in 2023, 2025 and 2026. In 2024 the spike lasted one day (208 on the day after Diwali) and AQI stayed high afterwards, so the Diwali window looks similar to the days after it. In 2021 there was no spike: the festival week was windy and showery (4.6 mm rain), and AQI kept rising afterwards as winter set in. 2022 is excluded because most days are missing. With five usable years, the evidence is suggestive, not conclusive.

## Forecasting
Validation uses expanding-window folds (train on earlier years only; test years 2023, 2024, 2025-26). Splits are by time, never random.

**Regression: next-day AQI (average of 3 folds)**
| Model | MAE | RMSE |
|---|---|---|
| Naive (tomorrow = today) | 13.04 | 21.02 |
| Tuned Random Forest (predicts change from today) | **12.47** | **19.40** |
| LSTM (TensorFlow, 14-day window) | 12.52 (naive 12.87 on its windows) | 19.78 (naive 20.86) |

On the 2025-26 test period alone (698 days), the Random Forest has MAE 10.73 against 11.66 for naive. The model mostly reduces errors on high-pollution days; on calm days "tomorrow = today" is just as good. Diwali/season flags did not help.

**Classification: will tomorrow's AQI exceed 150? (average of 3 folds)**
| Metric | Naive | Random Forest |
|---|---|---|
| Recall | 0.67 | **0.89** |
| Precision | 0.67 | 0.62 |
| F1 | 0.67 | **0.73** |
| ROC-AUC | n/a | **0.96** |

On the 2025-26 test period: 101 of 114 high-pollution days caught (recall 88.6%), 101 of 151 alerts correct (precision 66.9%).

**What matters most** (permutation importance): PM2.5 is the key feature for spotting high-pollution days (AUC drop 0.038), followed by PM10 (0.018). For the AQI value, today's AQI dominates, followed by PM2.5 and PM10. Other pollutants and weather contribute little.

## Dashboard (Power BI)
| Page | Preview |
|---|---|
| Overview | ![Overview](<Dashboard/Overview.png>) |
| Patterns | ![Patterns](<Dashboard/Patterns.png>) |
| Diwali and forecast | ![Forecast](<Dashboard/Diwali & Forecast.png>) |

The file is in `Dashboard/pune_aqi_dashboard.pbix` and reads from PostgreSQL tables `aqi_daily`, `forecast_results` and `diwali_summary`.

## Limitations
- AQI is largely missing from Aug to Dec 2022 (145 days; the longest gap is 22 Jul - 14 Sep), so 2022 is excluded from the Diwali analysis.
- The number of stations behind the city AQI changes over time (1 station in 2015-2019, about 3-6 in 2021-2023, 7-9 in 2024-2026), so early years are not directly comparable. Models and the Diwali analysis use 2021 onwards, and the seasonal pattern was checked on 2021-2026 and 2024-2026 as well.
- CPCB data for recent months is provisional and may be revised.
- A few extreme PM2.5 readings (May 2020, Aug 2022) look like sensor errors or conflict with the reported AQI. They were kept and do not affect model training.
- AQI and a single pollutant can disagree on a given day, since AQI is a city-level figure.
- Sudden jumps (for example fireworks nights) are hard to forecast from daily data. Adding a Diwali-date feature, or even perfect next-day weather as an upper bound, did not improve results. A 90% upper-bound forecast covered 91% of days but none of the 31 one-day rises of 40+ AQI points in the test periods, so the model should be read as a warning for generally bad days, not a spike predictor.
- The rain-AQI link is confounded by season. Only about five Diwali years are available.

## Repository structure
```
pune-air-quality/
├── Raw Data/              # not tracked: download source files here
├── Clean Data/            # cleaned datasets written by the notebook
├── Notebooks/
│   └── 01_data_understanding.ipynb
├── SQL queries/
│   ├── 01_basic_queries.sql
│   └── 02_diwali_and_data_gaps.sql
├── Dashboard/
│   ├── pune_aqi_dashboard.pbix
│   └── Overview.png, Patterns.png, Diwali & Forecast.png
├── requirements.txt
└── README.md
```

## How to run
1. Clone the repository and install dependencies: `pip install -r requirements.txt`
2. Download the source files into the `Raw Data/` folder (links above).
3. Open the notebook in `Notebooks/` with Jupyter (set the data path at the top of the notebook to your `Raw Data` folder). The step "Load into PostgreSQL" asks for your PostgreSQL password and creates the tables used by the SQL files and the dashboard (create a database named `pune_aqi` first).
4. Run the SQL files from `SQL queries/` in pgAdmin, and open the `.pbix` file in Power BI Desktop (update the data source to your own server).

## Tools
Python (pandas, NumPy, scikit-learn, TensorFlow, Matplotlib, Seaborn), PostgreSQL, SQL (window functions, CTEs, gaps-and-islands), Power BI (DAX), Git.

## Author
Sangeeta Borana | [LinkedIn](https://www.linkedin.com/in/sangeeta-borana-27b48326b) | [GitHub](https://github.com/sangeetaborana27)
