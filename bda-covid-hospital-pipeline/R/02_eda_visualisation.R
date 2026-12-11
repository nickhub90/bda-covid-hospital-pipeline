# GROUP 15 - FINAL EDA VISUALISATIONS
# AI-Assisted

library(tidyverse)
library(jsonlite)
library(scales)
library(lubridate)

# 1. FILE PATHS

spark_path <- "data/processed/hospital_spark.csv"
json_path  <- "data/raw/hospital_facilities.json"
output_dir <- "output"

if (!file.exists(spark_path)) stop("Cannot find: ", spark_path)
if (!file.exists(json_path)) stop("Cannot find: ", json_path)

dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)


# 2. LOAD DATA

hospital <- read_csv(spark_path, show_col_types = FALSE) |>
  mutate(
    date = as.Date(date),
    month = floor_date(date, "month")
  )

cap <- fromJSON(json_path, flatten = TRUE) |>
  as_tibble() |>
  mutate(
    date = as.Date(date),
    year = year(date)
  )

theme_set(theme_minimal(base_size = 12))

# PLOT 1: NATIONAL DAILY INPATIENTS AND SPARK 7-DAY AVERAGE

national <- hospital |>
  group_by(date) |>
  summarise(
    actual_inpatients = sum(hosp_covid, na.rm = TRUE),
    
    spark_7day_average = if (all(is.na(hosp_covid_7d_spark))) {
      NA_real_
    } else {
      sum(hosp_covid_7d_spark, na.rm = TRUE)
    },
    
    .groups = "drop"
  ) |>
  pivot_longer(
    cols = c(actual_inpatients, spark_7day_average),
    names_to = "series",
    values_to = "inpatients"
  ) |>
  mutate(
    series = recode(
      series,
      actual_inpatients = "Daily actual inpatients",
      spark_7day_average = "Spark 7-day rolling average"
    )
  )

p1 <- ggplot(national, aes(date, inpatients, colour = series)) +
  geom_line(linewidth = 0.65, na.rm = TRUE) +
  scale_y_continuous(labels = comma) +
  scale_x_date(
    date_breaks = "1 year",
    date_labels = "%Y"
  ) +
  labs(
    title = "Malaysia: Daily COVID-19 Inpatients and Spark 7-Day Average",
    subtitle = "The Spark rolling average smooths short-term daily changes",
    x = NULL,
    y = "COVID-19 inpatients",
    colour = NULL,
    caption = "Source: hospital_spark.csv"
  ) +
  theme(legend.position = "bottom")

ggsave(
  file.path(output_dir, "plot1_national_trend_spark_7day.png"),
  p1,
  width = 10,
  height = 5.5,
  dpi = 300
)

# PLOT 2: PEAK COVID INPATIENTS AS A SHARE OF TOTAL BEDS

state_peak <- hospital |>
  group_by(state) |>
  summarise(
    peak_utilisation = max(covid_bed_util, na.rm = TRUE),
    .groups = "drop"
  ) |>
  mutate(
    state = fct_reorder(state, peak_utilisation)
  )

p2 <- ggplot(state_peak, aes(state, peak_utilisation)) +
  geom_col(
    fill = "#6FA8DC",
    colour = "white",
    linewidth = 0.3
  ) +
  geom_text(
    aes(label = percent(peak_utilisation, accuracy = 0.1)),
    hjust = -0.12,
    size = 3.2,
    colour = "#2F2F2F"
  ) +
  coord_flip() +
  scale_y_continuous(
    labels = percent,
    expand = expansion(mult = c(0, 0.18))
  ) +
  labs(
    title = "Peak COVID-19 Inpatients as a Share of Total Beds, by State",
    subtitle = "Peak daily inpatient occupancy recorded for each state",
    x = NULL,
    y = "Peak inpatients / total beds",
    caption = "Source: hospital_spark.csv"
  )

ggsave(
  file.path(output_dir, "plot2_peak_bed_utilisation_by_state.png"),
  p2,
  width = 9,
  height = 6,
  dpi = 300
)

# PLOT 3: MONTHLY AVERAGE INPATIENTS BY STATE

monthly <- hospital |>
  group_by(state, month) |>
  summarise(
    average_inpatients = if (all(is.na(hosp_covid))) {
      NA_real_
    } else {
      mean(hosp_covid, na.rm = TRUE)
    },
    .groups = "drop"
  )

p3 <- ggplot(
  monthly,
  aes(month, fct_rev(state), fill = average_inpatients)
) +
  geom_tile(
    colour = "white",
    linewidth = 0.2
  ) +
  scale_x_date(
    date_breaks = "6 months",
    date_labels = "%b\n%Y"
  ) +
  scale_fill_gradientn(
    colours = c(
      "#B7DCCB",  # low values
      "#78C2A4",  # medium-low
      "#2E8B57",  # medium-high
      "#145A32"   # high values
    ),
    trans = "sqrt",
    labels = comma,
    na.value = "#F2F2F2"
  ) +
  labs(
    title = "Monthly Average COVID-19 Inpatients by State",
    subtitle = "Each tile shows the average daily inpatient count for that state and month",
    x = NULL,
    y = NULL,
    fill = "Average patients",
    caption = "Source: hospital_spark.csv. Blank tiles indicate months with no recorded data."
  )

ggsave(
  file.path(output_dir, "plot3_monthly_heatmap_by_state.png"),
  p3,
  width = 12,
  height = 6.5,
  dpi = 300
)


# PLOT 4: NATIONAL BED CAPACITY BY FACILITY TYPE

capacity <- cap |>
  filter(
    state == "Malaysia",
    district == "All",
    type != "all"
  ) |>
  mutate(
    facility_type = recode(
      type,
      hospital_moh = "MOH hospitals",
      hospital_non_moh = "Non-MOH hospitals",
      special_medical_institution = "Special medical institutions"
    )
  )

p4 <- ggplot(
  capacity,
  aes(year, beds, colour = facility_type)
) +
  geom_line(linewidth = 0.9) +
  geom_point(size = 2) +
  scale_x_continuous(
    breaks = 2015:2024
  ) +
  scale_y_continuous(
    labels = comma
  ) +
  labs(
    title = "Malaysia Hospital Bed Capacity by Facility Type (2015–2024)",
    subtitle = "National bed registry figures by facility category",
    x = NULL,
    y = "Number of beds",
    colour = NULL,
    caption = "Source: hospital_facilities.json"
  ) +
  theme(
    legend.position = "bottom"
  )

ggsave(
  file.path(output_dir, "plot4_national_bed_capacity_json.png"),
  p4,
  width = 10,
  height = 5.5,
  dpi = 300
)

# PLOT 5: DISTRIBUTION OF DAILY COVID-19 INPATIENTS

positive <- hospital |>
  filter(hosp_covid > 0)

p5 <- ggplot(
  positive,
  aes(hosp_covid)
) +
  geom_histogram(
    bins = 50,
    fill = "#79A99A",
    colour = "white",
    linewidth = 0.25
  ) +
  scale_x_log10(
    labels = comma
  ) +
  scale_y_continuous(
    labels = comma
  ) +
  labs(
    title = "Distribution of Daily COVID-19 Inpatients",
    subtitle = "Positive state-day counts only; zero counts are excluded for the log scale",
    x = "Daily inpatients per state (log scale)",
    y = "Number of state-days",
    caption = "Source: hospital_spark.csv"
  )

ggsave(
  file.path(output_dir, "plot5_inpatient_distribution.png"),
  p5,
  width = 9.5,
  height = 5.5,
  dpi = 300
)


# 3. PRINT KEY VALUES FOR REPORT INTERPRETATION

cat("\n====================================\n")
cat("NATIONAL PEAK INPATIENTS\n")
cat("====================================\n")

hospital |>
  group_by(date) |>
  summarise(
    total_inpatients = sum(hosp_covid, na.rm = TRUE),
    .groups = "drop"
  ) |>
  slice_max(total_inpatients, n = 1) |>
  print()


cat("\n====================================\n")
cat("TOP 3 STATES BY PEAK BED UTILISATION\n")
cat("====================================\n")

state_peak |>
  arrange(desc(peak_utilisation)) |>
  slice_head(n = 3) |>
  print()

# 4. COMPLETION MESSAGE

cat("\n====================================\n")
cat("EDA VISUALISATIONS COMPLETED\n")
cat("====================================\n")

cat("Total plots generated: 5\n")
cat("Output folder:", output_dir, "\n")
cat("All five plots have been saved successfully.\n")
