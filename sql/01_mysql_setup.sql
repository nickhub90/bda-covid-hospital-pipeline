-- Phase 2 | Step 1: MySQL storage (Database Architect: Niqril)
-- Run in MySQL Workbench or:  mysql -u root -p < phase2_01_mysql_setup.sql

CREATE DATABASE IF NOT EXISTS bda_health;
USE bda_health;

DROP TABLE IF EXISTS hospital_daily;
CREATE TABLE hospital_daily (
  id               INT AUTO_INCREMENT PRIMARY KEY,
  `date`           DATE        NOT NULL,
  state            VARCHAR(40) NOT NULL,
  beds             INT, beds_covid INT, beds_noncrit INT,
  admitted_pui     INT, admitted_covid INT, admitted_total INT,
  discharged_pui   INT, discharged_covid INT, discharged_total INT,
  hosp_covid       INT, hosp_pui INT, hosp_noncovid INT,
  UNIQUE KEY uq_date_state (`date`, state),   -- prevents duplicate loads
  INDEX idx_state (state)
);

-- Semi-structured source (document.json) flattened to a table
DROP TABLE IF EXISTS bed_capacity;
CREATE TABLE bed_capacity (
  id        INT AUTO_INCREMENT PRIMARY KEY,
  `date`    DATE        NOT NULL,
  state     VARCHAR(40) NOT NULL,
  district  VARCHAR(60) NOT NULL,
  type      VARCHAR(40) NOT NULL,
  beds      INT
);

-- Load the CSV (edit the path; use forward slashes). If it errors, run:
--   SET GLOBAL local_infile = 1;   and connect with --local-infile=1
LOAD DATA LOCAL INFILE 'C:/Users/User/Documents/BDA/hospital.csv'
INTO TABLE hospital_daily
FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(`date`, state, beds, beds_covid, beds_noncrit, admitted_pui, admitted_covid,
 admitted_total, discharged_pui, discharged_covid, discharged_total,
 hosp_covid, hosp_pui, hosp_noncovid);
-- (bed_capacity is loaded from JSON by the R script, step 2)

-- ===== Verification queries: screenshot these for the demo =====
SELECT COUNT(*) AS total_rows FROM hospital_daily;                 -- expect 29765
SELECT MIN(`date`), MAX(`date`) FROM hospital_daily;               -- 2020-03-24 .. 2025-05-31
SELECT state, COUNT(*) AS days FROM hospital_daily GROUP BY state ORDER BY days;
SELECT state, ROUND(AVG(hosp_covid),1) AS avg_covid_inpatients
FROM hospital_daily GROUP BY state ORDER BY 2 DESC;
SELECT COUNT(*) AS bed_capacity_rows FROM bed_capacity;            -- expect 6828 after R step
