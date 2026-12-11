# 01_ingest_clean.R  |  Phase 3 pipeline step 1: MySQL -> R -> clean
# AI-assisted (Claude), 2026-11-15
# Run from the project root (the repository folder). In RStudio: open the .Rproj or
# Session > Set Working Directory > Choose Directory... > the repository folder.
# Run first: sql/01_mysql_setup.sql, then sql/02_load_json.sql (they fill MySQL).
# Needs: tidyverse, DBI, RMariaDB, rstudioapi, scales

library(tidyverse); library(scales)
if (basename(getwd()) %in% c("R", "spark", "sql")) setwd("..")   # allow running from a subfolder
dir.create("data/processed", showWarnings = FALSE, recursive = TRUE)

# ------------------------------------------------------------------ 1. INGEST (from MySQL)
library(DBI)
con <- dbConnect(
  RMariaDB::MariaDB(),
  host = "127.0.0.1", port = 3306, user = "root",
  password = rstudioapi::askForPassword("MySQL password"),   # typed in a pop-up, never saved
  dbname = "bda_health"
)

hosp <- dbGetQuery(con, "SELECT * FROM hospital_daily") |> as_tibble() |>
  mutate(date = as.Date(date)) |> select(-id)

cap  <- dbGetQuery(con, "SELECT * FROM bed_capacity") |> as_tibble() |>
  mutate(date = as.Date(date)) |> select(-id)

dbDisconnect(con)
cat("hospital_daily rows:", nrow(hosp), "| bed_capacity rows:", nrow(cap), "\n")

# ---------------------------------------------------------------- 2. CLEAN
# Quality report (paste numbers into your progress report)
cat("NA cells:", sum(is.na(hosp)), "| duplicate date+state:",
    sum(duplicated(hosp[, c("date", "state")])), "\n")
hosp |> count(state, name = "days") |> arrange(days) |> print(n = 20)

all_days <- seq(min(hosp$date), max(hosp$date), by = "day")
cat("Calendar days:", length(all_days), "\n")
gaps <- hosp |> group_by(state) |>
  summarise(missing_days = length(all_days) - n()) |> arrange(desc(missing_days))
print(gaps)   # Putrajaya / Labuan / Perlis have gaps -> a "challenge" to report

clean <- hosp |>
  distinct(date, state, .keep_all = TRUE) |>
  filter(beds >= 0, hosp_covid >= 0) |>
  mutate(
    # NOTE: beds_covid (dedicated beds) shrinks to ~30 in 2024-25, so hosp_covid/beds_covid
    # explodes (up to 2660%). Use share of TOTAL beds instead.
    covid_bed_util = if_else(beds > 0, hosp_covid / beds, NA_real_),
    year  = year(date),
    month = floor_date(date, "month")
  ) |>
  arrange(state, date) |>
  group_by(state) |>
  mutate(hosp_covid_7d = as.numeric(stats::filter(hosp_covid, rep(1/7, 7), sides = 1))) |>
  ungroup()

# Document the one real modelling choice: gaps are NOT interpolated; they stay
# missing and 7-day means are computed over available rows (state in report).
write_csv(clean, "data/processed/hospital_clean.csv")
cat("Cleaned rows:", nrow(clean), "-> data/processed/hospital_clean.csv\n")
