# STEP 3.4.1: CHECK AVAILABLE MODEL RESULTS

ls(pattern = "metrics|results")


# STEP 3.4.2: COMPARE ALL THREE FORECASTING MODELS

# Check that all models use the same testing dates and actual values
stopifnot(
  identical(naive_results$date, arima_results$date),
  identical(naive_results$date, rf_results$date),
  isTRUE(all.equal(naive_results$actual, arima_results$actual)),
  isTRUE(all.equal(naive_results$actual, rf_results$actual))
)

# Function to calculate evaluation metrics consistently
calculate_metrics <- function(actual, predicted, model_name) {
  
  # Mean Absolute Error
  mae <- mean(abs(actual - predicted))
  
  # Root Mean Squared Error
  rmse <- sqrt(mean((actual - predicted)^2))
  
  # Mean Absolute Percentage Error
  # Exclude zero actual values
  nonzero <- actual != 0
  
  mape <- mean(
    abs(
      (actual[nonzero] - predicted[nonzero]) /
        actual[nonzero]
    )
  ) * 100
  
  # Return evaluation results
  data.frame(
    Model = model_name,
    MAE = mae,
    RMSE = rmse,
    MAPE = mape
  )
}

# Calculate metrics for each model
naive_comparison <- calculate_metrics(
  naive_results$actual,
  naive_results$predicted,
  "Naive"
)

arima_comparison <- calculate_metrics(
  arima_results$actual,
  arima_results$predicted,
  "ARIMA"
)

rf_comparison <- calculate_metrics(
  rf_results$actual,
  rf_results$predicted,
  "Random Forest"
)

# Combine all evaluation results
model_comparison <- rbind(
  naive_comparison,
  arima_comparison,
  rf_comparison
)

# Display the comparison table
print(model_comparison)

# Confirm the number of observations and zero values
cat("Testing observations:", nrow(naive_results), "\n")
cat(
  "Zero actual values excluded from MAPE:",
  sum(naive_results$actual == 0),
  "\n"
)


# STEP 3.4.3: VISUALISE MODEL PREDICTIONS

# GRAPH 1: Full comparison of actual and predicted values

plot(
  naive_results$date,
  naive_results$actual,
  type = "l",
  lwd = 1.5,
  xlab = "Date",
  ylab = "COVID-19 Inpatient Count",
  main = "Actual vs Predicted COVID-19 Inpatient Counts",
  ylim = range(
    naive_results$actual,
    naive_results$predicted,
    arima_results$predicted,
    rf_results$predicted
  )
)

lines(naive_results$date, naive_results$predicted,
      lty = 2, lwd = 1.2)

lines(arima_results$date, arima_results$predicted,
      lty = 3, lwd = 1.2)

lines(rf_results$date, rf_results$predicted,
      lty = 4, lwd = 1.2)

legend(
  "topright",
  legend = c("Actual", "Naive", "ARIMA", "Random Forest"),
  lty = c(1, 2, 3, 4),
  lwd = c(1.5, 1.2, 1.2, 1.2),
  bty = "n"
)


# GRAPH 2: Zoomed-in comparison (0–250 inpatient counts)

plot(
  naive_results$date,
  naive_results$actual,
  type = "l",
  lwd = 1.5,
  xlab = "Date",
  ylab = "COVID-19 Inpatient Count",
  main = "Actual vs Predicted COVID-19 Inpatient Counts (Zoomed)",
  ylim = c(0, 250)
)

lines(naive_results$date, naive_results$predicted,
      lty = 2, lwd = 1.2)

lines(arima_results$date, arima_results$predicted,
      lty = 3, lwd = 1.2)

legend(
  "topright",
  legend = c("Actual", "Naive", "ARIMA"),
  lty = c(1, 2, 3),
  lwd = c(1.5, 1.2, 1.2),
  bty = "n"
)
