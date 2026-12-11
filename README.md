# KD44103 Big Data Analytics: COVID-19 Hospital Pipeline (Group 15)

End-to-end big data analytics pipeline for **Topic A: Public Health Analytics**
(Universiti Malaysia Sabah, Semester 1, 2026/2027).

**Pipeline:** ingestion (CSV + JSON) → **MySQL** storage → **R** cleaning → **Spark** (sparklyr) rolling average and join → **R** EDA plots → **R** forecasting (Naive, ARIMA, Random Forest)

## Data

| Source file | Type | Rows | MySQL table | Origin |
|---|---|---|---|---|
| `data/raw/hospital.csv` | Structured (CSV) | 29,765 (2020-03-24 to 2025-05-31, 16 states) | `hospital_daily` | Daily hospital admissions, discharges and bed use by state |
| `data/raw/hospital_facilities.json` | Semi-structured (JSON) | 6,828 (2015 to 2024) | `bed_capacity` | Hospital beds by state, district and type, from the data.gov.my `hospital_beds` API |

Notes for anyone using the data:
- In `bed_capacity`, `state = 'Malaysia'`, `district = 'All Districts'` and `type = 'all'` are **summary rows**. Filter them out or you will count beds more than once.
- Every state is missing a few calendar days (for example 2023-11-14), W.P. Labuan is missing 43, and W.P. Putrajaya starts in 2021-05. Gaps are not interpolated in the cleaning step.

## Repository layout

```
.
├── README.md
├── data/
│   ├── raw/          hospital.csv, hospital_facilities.json
│   └── processed/    hospital_clean.csv, hospital_spark.csv   (generated)
├── sql/              01_mysql_setup.sql, 02_load_json.sql
├── R/                01_ingest_clean.R, 02_eda_visualisation.R, 03-06 forecasting scripts
├── spark/            01_spark_rolling_join.R
└── output/           plots (generated)
```

## Get the project

Download or clone this repository first:

- **Download:** on the GitHub page click **Code → Download ZIP**, then unzip it and keep the folder structure as it is.
- **Clone:** `git clone https://github.com/nickhub90/<repo-name>.git` (replace `<repo-name>` with this repository's name).

The data files are already included in `data/raw/`.

## Requirements

- MySQL Server 8.0 and MySQL Workbench
- R 4.x and RStudio
- Java 17 (check with `java -version`) for Spark
- R packages:
  ```r
  install.packages(c("tidyverse", "jsonlite", "scales", "lubridate", "DBI", "RMariaDB",
                     "rstudioapi", "sparklyr", "dbplyr", "forecast", "randomForest"))
  sparklyr::spark_available_versions()      # pick the newest 3.5.x
  sparklyr::spark_install(version = "3.5.x")  # replace x with that version
  ```

## How to run (in this order)

Open the project folder in RStudio (or set the working directory to the repository root with `setwd()`). All R scripts use paths relative to that folder. Check with `getwd()`, which must end with the repository folder name.

To run an R script, open it in RStudio and click **Source** (Ctrl+Shift+S) so the whole script runs from the top.

### 1. Set up MySQL
1. In Workbench, connect to your local server and enable CSV loading:
   - Edit the connection → **Advanced** → add `OPT_LOCAL_INFILE=1` to **Others**.
   - Run once: `SET PERSIST local_infile = 1;`
2. Open `sql/01_mysql_setup.sql`. Edit the file path in the `LOAD DATA LOCAL INFILE` line to the location of `data/raw/hospital.csv` on **your** computer (forward slashes, for example `C:/Users/you/project/data/raw/hospital.csv`). Run the whole script.
3. Open `sql/02_load_json.sql`. Edit the path in its `LOAD DATA` line the same way (`data/raw/hospital_facilities.json`). Run the whole script.
4. Always run 01 before 02. Script 01 recreates `bed_capacity` empty.

Expected checks:

| Query | Expected |
|---|---|
| `SELECT COUNT(*) FROM hospital_daily;` | 29765 |
| `SELECT MIN(date), MAX(date) FROM hospital_daily;` | 2020-03-24 and 2025-05-31 |
| `SELECT COUNT(*) FROM bed_capacity;` | 6828 |

### 2. Read from MySQL and clean (R)
`R/01_ingest_clean.R` reads both tables from MySQL, cleans the hospital data and writes `data/processed/hospital_clean.csv`. A pop-up asks for your MySQL password. It is never saved to a file.

### 3. Spark rolling average and join
`spark/01_spark_rolling_join.R` computes a 7-day rolling average of COVID-19 inpatients per state, joins the daily data to the yearly bed registry, and writes `data/processed/hospital_spark.csv`.

### 4. EDA plots
`R/02_eda_visualisation.R` creates five plots in `output/`.

### 5. Forecasting (worked example: Selangor)
Run these in order in the same R session, because each script uses objects created by the one before:
1. `R/03_forecast_data_prep.R`
2. `R/04_forecast_models.R` (Naive baseline and ARIMA)
3. `R/05_random_forest.R`
4. `R/06_compare_models.R` (MAE, RMSE and MAPE table, and prediction plots)

## What you should have at the end

| Location | Contents |
|---|---|
| `data/processed/hospital_clean.csv` | Cleaned hospital data (from step 2) |
| `data/processed/hospital_spark.csv` | Data with the Spark 7-day average and bed-registry join (from step 3) |
| `output/` | Five PNG plots (from step 4) |
| R console (step 5) | MAE, RMSE and MAPE table comparing the Naive, ARIMA and Random Forest models, plus two prediction plots |

## Troubleshooting

| Problem | Fix |
|---|---|
| Error 3948 "Loading local data is disabled" | Add `OPT_LOCAL_INFILE=1` to the Workbench connection and run `SET PERSIST local_infile = 1;` |
| `cannot open file 'data/raw/...'` | The working directory is wrong. `getwd()` must end with the repository folder |
| MySQL authentication plugin error in R | Create a user with `mysql_native_password` and use it instead of `root` |
| `object 'sc' not found` | `spark_connect` failed. Check Java 17 and the installed Spark version |

## AI usage

AI tools were used to help write and debug some of the code. Those scripts carry an `# AI-assisted` comment with the tool and date. The full AI Usage Declaration is in the technical report.

## Team

| Name | Matric no. | Role |
|---|---|---|
| Niqril Faizran Amril | _fill in_ | Database Architect (MySQL storage, SQL scripts, README) |
| _fill in_ | _fill in_ | _fill in_ |
| _fill in_ | _fill in_ | _fill in_ |
