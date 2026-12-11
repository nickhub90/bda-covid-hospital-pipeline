
# STATE-LEVEL COVID-19 INPATIENT FORECASTING
# STEP 3: FORECASTING MODEL DEVELOPMENT
# Worked Example: Selangor
# Forecasting Horizon: Next-Day Forecasting


# STEP 3.1: BASELINE FORECASTING MODEL

# 1. Generate Naive Forecast predictions

naive_predictions <- test_data$lag_1

# 2. Retrieve actual inpatient counts

actual_values <- test_data$target

# 3. Calculate evaluation metrics

MAE_naive <- mean(
  abs(actual_values - naive_predictions)
)

RMSE_naive <- sqrt(
  mean((actual_values - naive_predictions)^2)
)

# Calculate MAPE while excluding zero actual values
nonzero_actual_naive <- actual_values != 0

MAPE_naive <- if (any(nonzero_actual_naive)) {
  mean(
    abs(
      (actual_values[nonzero_actual_naive] -
         naive_predictions[nonzero_actual_naive]) /
        actual_values[nonzero_actual_naive]
    )
  ) * 100
} else {
  NA_real_
}

# 4. Display baseline performance

naive_metrics <- data.frame(
  Model = "Naive Forecast",
  MAE = MAE_naive,
  RMSE = RMSE_naive,
  MAPE = MAPE_naive
)

print(naive_metrics)

# 5. Create prediction results

naive_results <- data.frame(
  date = test_data$date,
  actual = actual_values,
  predicted = naive_predictions
)

# 6. Preview predictions

head(naive_results, 10)


# STEP 3.2: ARIMA MODEL DEVELOPMENT

# STEP 3.2.1: PREPARE THE TRAINING TIME SERIES

# Install forecast package if not already installed
if (!requireNamespace("forecast", quietly = TRUE)) {
  install.packages("forecast")
}

# Load forecast package
library(forecast)

# Convert training observations into a time-series object
train_ts <- ts(
  train_data$hosp_covid_model,
  frequency = 7
)

# Check for missing values
sum(is.na(train_ts))

# Display time-series information
print(train_ts)

# Inspect time-series structure
frequency(train_ts)
start(train_ts)
end(train_ts)

# Plot training data using actual calendar dates

plot(
  train_data$date,
  train_data$hosp_covid_model,
  type = "l",
  xaxt = "n",
  main = "Daily COVID-19 Inpatient Trends in Selangor (2020–2024)",
  xlab = "Date",
  ylab = "Number of COVID-19 Inpatients",
  lwd = 1
)

# Display calendar dates at six-month intervals
axis.Date(
  side = 1,
  at = seq.Date(
    from = min(train_data$date),
    to = max(train_data$date),
    by = "6 months"
  ),
  format = "%b %Y",
  las = 2,
  cex.axis = 0.8
)

# Add reference grid lines
grid()


# STEP 3.2.2: ARIMA MODEL IDENTIFICATION
# AND PARAMETER SELECTION

# Automatically identify suitable ARIMA parameters
arima_model <- auto.arima(
  train_ts,
  seasonal = TRUE,
  stepwise = TRUE,
  approximation = FALSE
)

# Display selected ARIMA model
summary(arima_model)

# Display selected ARIMA orders
arimaorder(arima_model)

# Display model AICc
arima_model$aicc


# STEP 3.2.3: ARIMA MODEL DIAGNOSTIC CHECKING

# Check residual patterns and autocorrelation
forecast::checkresiduals(arima_model)


# STEP 3.2.4: ARIMA ROLLING ONE-STEP-AHEAD FORECASTING


# Check that testing targets contain actual observations
if (anyNA(test_data$target)) {
  stop("Missing actual target values detected in the testing dataset.")
}

# Store the historical observations from the training dataset
history_values <- train_data$hosp_covid_model

# Create an empty vector to store ARIMA predictions
arima_predictions <- numeric(nrow(test_data))

# Generate predictions one day at a time
for (i in seq_len(nrow(test_data))) {
  
  # Convert the available historical observations into a time series
  history_ts <- ts(
    history_values,
    frequency = frequency(train_ts)
  )
  
  # Update the ARIMA model using the available historical observations
  updated_model <- forecast::Arima(
    history_ts,
    model = arima_model
  )
  
  # Forecast the next day
  arima_predictions[i] <- as.numeric(
    forecast::forecast(updated_model, h = 1)$mean[1]
  )
  
  # Add the actual observation to the history for the next prediction
  history_values <- c(
    history_values,
    test_data$target[i]
  )
}

# Store actual and predicted values together
arima_results <- data.frame(
  date = test_data$date,
  actual = test_data$target,
  predicted = arima_predictions
)

# Display the first 10 predictions
head(arima_results, 10)

# Calculate evaluation metrics
actual_values <- arima_results$actual
predicted_values <- arima_results$predicted

MAE_arima <- mean(abs(actual_values - predicted_values))

RMSE_arima <- sqrt(
  mean((actual_values - predicted_values)^2)
)

# Calculate MAPE while excluding zero actual values
nonzero_actual <- actual_values != 0

MAPE_arima <- if (any(nonzero_actual)) {
  mean(
    abs(
      (actual_values[nonzero_actual] -
         predicted_values[nonzero_actual]) /
        actual_values[nonzero_actual]
    )
  ) * 100
} else {
  NA_real_
}

# Display ARIMA evaluation results
arima_metrics <- data.frame(
  Model = "ARIMA",
  MAE = MAE_arima,
  RMSE = RMSE_arima,
  MAPE = MAPE_arima
)

print(arima_metrics)

# Check the number of testing predictions generated
cat("Number of ARIMA predictions:", length(arima_predictions), "\n")
cat("Number of testing observations:", nrow(test_data), "\n")
cat("Number of zero actual values excluded from MAPE:",
    sum(!nonzero_actual), "\n")

# Check the range of ARIMA predictions
summary(arima_results$predicted)

# Count negative predictions
sum(arima_results$predicted < 0)

# Identify the five largest absolute prediction errors
arima_results$absolute_error <- abs(
  arima_results$actual - arima_results$predicted
)

arima_results[
  order(-arima_results$absolute_error),
][1:5, ]


