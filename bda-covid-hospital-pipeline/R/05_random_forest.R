
# STEP 3.3: RANDOM FOREST MODEL DEVELOPMENT

# Install Random Forest package if it is not already installed
if (!requireNamespace("randomForest", quietly = TRUE)) {
  install.packages("randomForest")
}

# Load the package
library(randomForest)

# Select the predictor variables and target
rf_features <- c(
  "lag_1",
  "lag_7",
  "rolling_mean_7",
  "day_of_week",
  "month_feature"
)

# Prepare training data
rf_train <- train_data[
  ,
  c("target", rf_features)
]

# Remove rows with missing target or predictor values
rf_train <- rf_train[
  complete.cases(rf_train),
]

# Prepare testing data
rf_test <- test_data[
  ,
  c("target", rf_features)
]

# Check the prepared datasets
cat("Random Forest training observations:",
    nrow(rf_train), "\n")

cat("Random Forest testing observations:",
    nrow(rf_test), "\n")

cat("Missing values in training data:",
    sum(is.na(rf_train)), "\n")

cat("Missing values in testing data:",
    sum(is.na(rf_test)), "\n")

# Check the first few training observations
head(rf_train)


# STEP 3.3.1: TRAIN RANDOM FOREST MODEL

set.seed(123)

rf_model <- randomForest(
  target ~ lag_1 + lag_7 + rolling_mean_7 +
    day_of_week + month_feature,
  data = rf_train,
  ntree = 500,
  importance = TRUE
)

# Display the model summary
print(rf_model)

# Display predictor importance
importance(rf_model)

# Visualise predictor importance
varImpPlot(
  rf_model,
  main = "Random Forest Predictor Importance"
)


# STEP 3.3.2: RANDOM FOREST FORECASTING AND TESTING

# Generate predictions using the testing dataset
rf_predictions <- randomForest:::predict.randomForest(
  rf_model,
  newdata = rf_test
)

# Combine actual and predicted values
rf_results <- data.frame(
  date = test_data$date,
  actual = rf_test$target,
  predicted = as.numeric(rf_predictions)
)

# Display the first 10 predictions
head(rf_results, 10)


# STEP 3.3.3: RANDOM FOREST MODEL EVALUATION

# Extract actual and predicted values
actual_values <- rf_results$actual
predicted_values <- rf_results$predicted

# Mean Absolute Error
MAE_rf <- mean(
  abs(actual_values - predicted_values)
)

# Root Mean Squared Error
RMSE_rf <- sqrt(
  mean((actual_values - predicted_values)^2)
)

# Mean Absolute Percentage Error
# Exclude observations with zero actual values
nonzero_actual_rf <- actual_values != 0

MAPE_rf <- if (any(nonzero_actual_rf)) {
  mean(
    abs(
      (actual_values[nonzero_actual_rf] -
         predicted_values[nonzero_actual_rf]) /
        actual_values[nonzero_actual_rf]
    )
  ) * 100
} else {
  NA_real_
}

# Create the evaluation results table
rf_metrics <- data.frame(
  Model = "Random Forest",
  MAE = MAE_rf,
  RMSE = RMSE_rf,
  MAPE = MAPE_rf
)

# Display the evaluation results
print(rf_metrics)

# Additional checks
cat("Number of Random Forest predictions:",
    length(rf_predictions), "\n")

cat("Testing observations:",
    length(actual_values), "\n")

cat("Zero actual values excluded from MAPE:",
    sum(!nonzero_actual_rf), "\n")

cat("Negative predictions:",
    sum(predicted_values < 0), "\n")


# STEP 3.3.4: INSPECT LARGEST RANDOM FOREST ERRORS

# Calculate absolute prediction errors
rf_results$absolute_error <- abs(
  rf_results$actual - rf_results$predicted
)

# Sort observations from largest to smallest error
rf_largest_errors <- rf_results[
  order(-rf_results$absolute_error),
]

# Display the five largest prediction errors
head(rf_largest_errors, 5)
