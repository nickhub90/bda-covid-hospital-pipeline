# 01_spark_rolling_join.R | Phase 3 pipeline step: Spark (sparklyr)
# AI-assisted (Claude), 2026-11-25
#
# What this does
#   1. Starts a local Spark session
#   2. Loads the cleaned hospital data (CSV) and the bed-capacity registry (JSON)
#   3. Computes a 7-day rolling average of COVID-19 inpatients per state (window function)
#   4. Joins the daily data to the yearly registry by state + year
#   5. Checks the Spark result against the R result, then saves it
#
# Before running (once):
#   - Install Java 17 and check:  java -version
#   - install.packages("sparklyr")
#   - sparklyr::spark_install(version = "3.5")
# Run from the project root (the PHASE 3 folder), after R/01_ingest_clean.R.
#
# Be ready to explain each step in Q&A.

library(sparklyr)
library(dplyr)
library(dbplyr)   # window_order() and window_frame()
library(readr)
library(jsonlite)

if (basename(getwd()) %in% c("R", "spark", "sql")) setwd("..")

csv_path  <- "data/processed/hospital_clean.csv"
json_path <- "data/raw/hospital_facilities.json"
stopifnot(file.exists(csv_path), file.exists(json_path))

# ------------------------------------------------------------ 1. Spark session
sc <- spark_connect(master = "local")
cat("Spark version:", as.character(spark_version(sc)), "\n")

# ------------------------------------------------------------------ 2. Load
# Spark wants absolute file URIs on Windows
to_uri <- function(p) paste0("file:///", normalizePath(p, winslash = "/", mustWork = TRUE))

hosp_tbl <- spark_read_csv(sc, name = "hosp", path = to_uri(csv_path),
                           infer_schema = TRUE, header = TRUE, null_value = "NA") |>
  mutate(date = to_date(date))

# hospital_facilities.json is ONE line (a JSON array), so Spark needs multiLine = true.
# If that fails on your setup, fall back to reading it in R and copying it to Spark.
cap_tbl <- tryCatch(
  spark_read_json(sc, name = "cap", path = to_uri(json_path),
                  options = list(multiLine = "true")),
  error = function(e) {
    message("spark_read_json failed (", conditionMessage(e), ") -> reading with jsonlite instead")
    copy_to(sc, fromJSON(json_path), name = "cap", overwrite = TRUE)
  }
)

cat("Hospital rows in Spark:", hosp_tbl |> count() |> pull(n), "\n")
cat("Registry rows in Spark:", cap_tbl  |> count() |> pull(n), "\n")

# ----------------------------------------------- 3. 7-day rolling average (Spark)
# Window = this row and the 6 rows before it, per state, ordered by date.
# Same rule as the R version: NA until 7 rows are available.
hosp_roll <- hosp_tbl |>
  group_by(state) |>
  window_order(date) |>
  window_frame(-6, 0) |>
  mutate(
    hosp_covid_7d_spark = mean(hosp_covid, na.rm = TRUE),
    n_in_window         = sum(1L, na.rm = TRUE)   # rows inside the 7-row frame
  ) |>
  ungroup() |>
  mutate(hosp_covid_7d_spark = ifelse(n_in_window < 7, NA, hosp_covid_7d_spark)) |>
  select(-n_in_window)

# ------------------------------------------------------ 4. Join with the registry
# State-level yearly bed totals: rows with district "All Districts" and type "all".
# (Rows for "Malaysia" are national totals, so they are left out.)
registry <- cap_tbl |>
  filter(district == "All Districts", type == "all", state != "Malaysia") |>
  mutate(registry_year = year(to_date(date))) |>
  select(state, registry_year, registry_beds = beds)

# The registry stops at 2024 but the hospital data runs to 2025-05, so 2025 uses 2024.
joined <- hosp_roll |>
  mutate(registry_year = ifelse(year(date) > 2024L, 2024L, year(date))) |>
  left_join(registry, by = c("state", "registry_year")) |>
  mutate(covid_per_1000_registry_beds = 1000 * hosp_covid / registry_beds)

# ------------------------------------------------- 5. Check, collect and save
result <- joined |> arrange(state, date) |> collect()
cat("Rows after join:", nrow(result), "(expect 29765)\n")
cat("Rows with no registry match:", sum(is.na(result$registry_beds)), "\n")

# Compare with the R version (hosp_covid_7d from R/01_ingest_clean.R)
if ("hosp_covid_7d" %in% names(result)) {
  d <- abs(result$hosp_covid_7d - result$hosp_covid_7d_spark)
  cat("Max difference Spark vs R 7-day average:", max(d, na.rm = TRUE), "\n")
}

write_csv(result, "data/processed/hospital_spark.csv")
cat("Saved -> data/processed/hospital_spark.csv\n")

# The first 6 rows of each state must be NA (fewer than 7 rows in the window)
cat("NA rolling values:", sum(is.na(result$hosp_covid_7d_spark)), "(expect 16 states x 6 = 96)", fill = TRUE)

spark_disconnect(sc)
