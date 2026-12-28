#!/usr/bin/env Rscript

suppressPackageStartupMessages({
  library(forecast)
  library(jsonlite)
  library(readr)
  library(dplyr)
  library(tidyr)
  library(lubridate)
})

args <- commandArgs(trailingOnly = TRUE)
input_path <- args[[1]]
output_path <- args[[2]]
range_seconds <- as.numeric(args[[3]])

history <- read_csv(input_path, show_col_types = FALSE) |>
  mutate(timestamp = as.POSIXct(timestamp, origin = "1970-01-01", tz = Sys.timezone())) |>
  arrange(timestamp)

if (nrow(history) < 2) {
  stop("UPower returned too little history for analysis")
}

history <- history |>
  mutate(time_num = as.numeric(timestamp))

smooth_grid <- tibble(
  timestamp = seq(min(history$timestamp), max(history$timestamp), length.out = 200)
) |>
  mutate(
    time_num = as.numeric(timestamp),
    percentage = predict(loess(percentage ~ time_num, data = history, span = 0.5), time_num)
  )

regular <- tibble(
  timestamp = seq(
    floor_date(min(history$timestamp), unit = "minute"),
    ceiling_date(max(history$timestamp), unit = "minute"),
    by = "1 min"
  )
) |>
  mutate(time_num = as.numeric(timestamp)) |>
  left_join(history |> select(timestamp, percentage), by = "timestamp")

regular$percentage <- approx(
  x = history$time_num,
  y = history$percentage,
  xout = regular$time_num,
  rule = 2
)$y

forecast_horizon_limit <- max(30, ceiling(range_seconds / 60))
forecast_fit <- forecast(
  auto.arima(ts(regular$percentage, frequency = 1)),
  h = forecast_horizon_limit
)
forecast_values <- as.numeric(forecast_fit$mean)
zero_crossing <- which(forecast_values <= 0)[1]
forecast_horizon <- if (is.na(zero_crossing)) length(forecast_values) else zero_crossing
forecast_values <- forecast_values[seq_len(forecast_horizon)]
if (!is.na(zero_crossing)) {
  forecast_values[forecast_horizon] <- 0
}
forecast_points <- tibble(
  timestamp = seq(
    max(regular$timestamp) + minutes(1),
    by = "1 min",
    length.out = forecast_horizon
  ),
  percentage = pmin(100, pmax(0, forecast_values)),
  lower = pmin(100, pmax(0, as.numeric(forecast_fit$lower[seq_len(forecast_horizon), 2]))),
  upper = pmin(100, pmax(0, as.numeric(forecast_fit$upper[seq_len(forecast_horizon), 2])))
)
zero_time <- if (is.na(zero_crossing)) {
  NULL
} else {
  forecast_points$timestamp[forecast_horizon]
}


series <- function(frame, cols) {
  frame$timestamp <- as.numeric(frame$timestamp)
  unname(as.matrix(frame[, c("timestamp", cols)]))
}
write_json(list(smooth=series(smooth_grid, "percentage"),
                forecast=series(forecast_points, c("percentage", "lower", "upper"))),
           output_path, digits=4, na="null")
