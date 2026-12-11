# STATE-LEVEL COVID-19 INPATIENT FORECASTING
# STEP 2: DATA PREPARATION
# Worked Example: Selangor
# Forecasting Horizon: Next-Day Forecasting


# STEP 2.0: LOAD AND INSPECT THE CLEANED DATASET

# Load the new cleaned hospital dataset
# Produced by R/01_ingest_clean.R (run from the repository root).
hospital_file <- "data/processed/hospital_clean.csv"

hospital_clean <- read.csv(
  hospital_file,
  stringsAsFactors = FALSE
)

# Convert the ISO date strings (YYYY-MM-DD) into R Date values.
# The uploaded cleaned dataset uses this date format.
hospital_clean$date <- as.Date(
  as.character(hospital_clean$date),
  format = "%Y-%m-%d"
)

# Stop early if any dates could not be interpreted correctly.
if (anyNA(hospital_clean$date)) {
  stop(
    "Some dates could not be parsed. Check that the selected CSV uses YYYY-MM-DD format."
  )
}

# Confirm that the dates were read correctly.
cat("Loaded file:", hospital_file, "\n")
cat("Date range:", as.character(min(hospital_clean$date)),
    "to", as.character(max(hospital_clean$date)), "\n")

# Inspect dataset dimensions, columns and structure
dim(hospital_clean)
names(hospital_clean)
str(hospital_clean)


# STEP 2.1: EXTRACT SELANGOR RECORDS

# Select Selangor observations
selangor <- hospital_clean[
  hospital_clean$state == "Selangor",
]

# Arrange observations chronologically
selangor <- selangor[
  order(selangor$date),
]

# Verify Selangor dataset
nrow(selangor)
min(selangor$date)
max(selangor$date)
sum(duplicated(selangor$date))

# Preview the dataset
head(selangor)


# STEP 2.2: IDENTIFY MISSING CALENDAR DATES

# Generate a complete daily date sequence
all_dates <- seq.Date(
  from = min(selangor$date),
  to = max(selangor$date),
  by = "day"
)

# Identify dates absent from the dataset
missing_dates <- setdiff(
  all_dates,
  selangor$date
)

# Convert numeric date values into Date format
missing_dates <- as.Date(
  missing_dates,
  origin = "1970-01-01"
)

# Display date completeness information
cat("Expected calendar days:", length(all_dates), "\n")
cat("Available observations:", nrow(selangor), "\n")
cat("Missing calendar days:", length(missing_dates), "\n")

# Display missing dates
missing_dates


# STEP 2.3: CREATE A COMPLETE DAILY TIMELINE

# Match actual inpatient records with the complete date sequence
selangor_daily <- merge(
  data.frame(date = all_dates),
  selangor[, c("date", "hosp_covid")],
  by = "date",
  all.x = TRUE,
  sort = TRUE
)

# Add state information
selangor_daily$state <- "Selangor"

# Arrange columns
selangor_daily <- selangor_daily[
  , c("date", "state", "hosp_covid")
]

# Verify the complete timeline
dim(selangor_daily)

# Count missing inpatient observations
sum(is.na(selangor_daily$hosp_covid))

# Display missing observations
selangor_daily[
  is.na(selangor_daily$hosp_covid),
]


# STEP 2.4: HANDLE MISSING OBSERVATIONS

# Create a separate modelling dataset
selangor_model <- selangor_daily

# Preserve original inpatient values
selangor_model$hosp_covid_original <-
  selangor_model$hosp_covid

# Identify originally missing observations
selangor_model$was_imputed <-
  is.na(selangor_model$hosp_covid)

# Create a separate variable for modelling inputs
selangor_model$hosp_covid_model <-
  selangor_model$hosp_covid

# Check consecutive missing observations
missing_runs <- rle(
  is.na(selangor_model$hosp_covid_model)
)

max_missing_run <- if (any(missing_runs$values)) {
  max(missing_runs$lengths[missing_runs$values])
} else {
  0
}

# Apply linear interpolation only to isolated internal gaps
if (max_missing_run == 1) {
  
  missing_index <- which(
    is.na(selangor_model$hosp_covid_model)
  )
  
  observed_index <- which(
    !is.na(selangor_model$hosp_covid_model)
  )
  
  if (length(missing_index) > 0) {
    
    # Ensure missing observations are not at the boundaries
    if (any(missing_index == 1 |
            missing_index == nrow(selangor_model))) {
      stop("Missing values at the beginning or end require separate treatment.")
    }
    
    # Estimate missing values using linear interpolation
    selangor_model$hosp_covid_model[missing_index] <-
      approx(
        x = as.numeric(
          selangor_model$date[observed_index]
        ),
        y = selangor_model$hosp_covid_model[observed_index],
        xout = as.numeric(
          selangor_model$date[missing_index]
        ),
        method = "linear"
      )$y
  }
  
} else if (max_missing_run > 1) {
  
  stop("Consecutive missing dates detected. Review before interpolation.")
  
}

# Verify interpolation results
sum(is.na(selangor_model$hosp_covid_model))

# Display estimated observations
selangor_model[
  selangor_model$was_imputed,
  c("date", "hosp_covid_original",
    "hosp_covid_model", "was_imputed")
]


# STEP 2.5: FEATURE ENGINEERING AND LAG VARIABLES

# Get total number of observations
n <- nrow(selangor_model)

# Use the interpolated inpatient series for historical features
y <- selangor_model$hosp_covid_model

# Ensure the modelling input series contains no missing values
if (anyNA(y)) {
  stop("Missing inpatient values remain in the modelling series.")
}

# 1. Previous-day inpatient count (Lag 1)

selangor_model$lag_1 <- c(
  NA_real_,
  y[seq_len(n - 1)]
)

# 2. Inpatient count seven days earlier (Lag 7)

selangor_model$lag_7 <- c(
  rep(NA_real_, 7),
  y[seq_len(n - 7)]
)

# 3. Previous seven-day rolling average

selangor_model$rolling_mean_7 <- NA_real_

for (i in 8:n) {
  
  selangor_model$rolling_mean_7[i] <-
    mean(y[(i - 7):(i - 1)])
  
}

# 4. Day-of-week feature

weekday_num <- as.integer(
  format(selangor_model$date, "%u")
)

selangor_model$day_of_week <- factor(
  weekday_num,
  levels = 1:7,
  labels = c(
    "Mon", "Tue", "Wed", "Thu",
    "Fri", "Sat", "Sun"
  )
)

# 5. Month feature

month_num <- as.integer(
  format(selangor_model$date, "%m")
)

selangor_model$month_feature <- factor(
  month_num,
  levels = 1:12,
  labels = month.abb
)

# 6. Preserve original inpatient counts as prediction target

selangor_model$target <-
  selangor_model$hosp_covid_original


# FINAL CHECK: PREPARED SELANGOR FORECASTING DATASET

# Display first ten observations
head(
  selangor_model[
    , c("date", "target", "lag_1", "lag_7",
        "rolling_mean_7", "day_of_week",
        "month_feature")
  ],
  10
)

# Check missing values in important variables
colSums(
  is.na(
    selangor_model[
      , c("target", "lag_1", "lag_7",
          "rolling_mean_7")
    ]
  )
)

# Check number of observations
nrow(selangor_model)

# Check number of interpolated observations
sum(selangor_model$was_imputed)

# Preview the completed modelling dataset
View(selangor_model)


# STEP 2.6: CHRONOLOGICAL TRAINING AND TESTING SPLIT

# Calculate total number of observations
total_rows <- nrow(selangor_model)

# Determine the training dataset size (80%)
train_size <- floor(total_rows * 0.80)

# Split the dataset chronologically
train_data <- selangor_model[
  seq_len(train_size),
]

test_data <- selangor_model[
  (train_size + 1):total_rows,
]

# ------------------------------------------------------------
# Check training dataset
# ------------------------------------------------------------

cat("TRAINING DATASET\n")

cat("Number of observations:", nrow(train_data), "\n")

cat(
  "Date range:",
  as.character(min(train_data$date)),
  "to",
  as.character(max(train_data$date)),
  "\n"
)

# ------------------------------------------------------------
# Check testing dataset
# ------------------------------------------------------------

cat("\nTESTING DATASET\n")

cat("Number of observations:", nrow(test_data), "\n")

cat(
  "Date range:",
  as.character(min(test_data$date)),
  "to",
  as.character(max(test_data$date)),
  "\n"
)

# ------------------------------------------------------------
# Verify chronological separation
# ------------------------------------------------------------

cat(
  "\nTraining ends before testing begins:",
  max(train_data$date) < min(test_data$date),
  "\n"
)

# ------------------------------------------------------------
# Check original target availability
# ------------------------------------------------------------

cat(
  "\nMissing original targets in training:",
  sum(is.na(train_data$target)),
  "\n"
)

cat(
  "Missing original targets in testing:",
  sum(is.na(test_data$target)),
  "\n"
)

# Check dataset dimensions
dim(train_data)
dim(test_data)
