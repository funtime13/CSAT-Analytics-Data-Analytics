USE project_csat_analytics;

-- 0. Confirm schema and data volume
SHOW COLUMNS FROM CSAT;
SELECT COUNT(*) AS total_rows FROM CSAT;
SELECT COUNT(DISTINCT id) AS unique_ids, COUNT(*)-COUNT(DISTINCT id) AS duplicate_id_rows FROM CSAT;

-- 1. Null / blank checks. The dump declares most fields NOT NULL; still validate after import.
SELECT
 SUM(id IS NULL OR TRIM(id)='') AS id_missing,
 SUM(customer_name IS NULL OR TRIM(customer_name)='') AS customer_name_missing,
 SUM(sentiment IS NULL OR TRIM(sentiment)='') AS sentiment_missing,
 SUM(csat_score IS NULL) AS csat_score_null,
 SUM(call_timestamp IS NULL OR TRIM(call_timestamp)='') AS call_timestamp_missing,
 SUM(Call_Day IS NULL) AS call_day_null,
 SUM(reason IS NULL OR TRIM(reason)='') AS reason_missing,
 SUM(city IS NULL OR TRIM(city)='') AS city_missing,
 SUM(state IS NULL OR TRIM(state)='') AS state_missing,
 SUM(channel IS NULL OR TRIM(channel)='') AS channel_missing,
 SUM(response_time IS NULL OR TRIM(response_time)='') AS response_time_missing,
 SUM(call_duration_in_minutes IS NULL) AS duration_null,
 SUM(call_center IS NULL OR TRIM(call_center)='') AS call_center_missing
FROM CSAT;

-- 2. Exact duplicate full rows. Expected: no rows returned.
SELECT id, customer_name, sentiment, csat_score, call_timestamp, Call_Day,
       reason, city, state, channel, response_time, call_duration_in_minutes, call_center,
       COUNT(*) AS copies
FROM CSAT
GROUP BY id, customer_name, sentiment, csat_score, call_timestamp, Call_Day,
         reason, city, state, channel, response_time, call_duration_in_minutes, call_center
HAVING COUNT(*) > 1;


-- 3. Unexpected values / numeric range checks
SELECT sentiment, COUNT(*) AS rows_count FROM CSAT GROUP BY sentiment ORDER BY rows_count DESC;
SELECT reason, COUNT(*) AS rows_count FROM CSAT GROUP BY reason ORDER BY rows_count DESC;
SELECT channel, COUNT(*) AS rows_count FROM CSAT GROUP BY channel ORDER BY rows_count DESC;
SELECT response_time, COUNT(*) AS rows_count FROM CSAT GROUP BY response_time ORDER BY rows_count DESC;
SELECT call_center, COUNT(*) AS rows_count FROM CSAT GROUP BY call_center ORDER BY rows_count DESC;
SELECT MIN(csat_score) AS min_score, MAX(csat_score) AS max_score,
       SUM(csat_score < 0 OR csat_score > 10) AS scores_outside_0_10,
       MIN(call_duration_in_minutes) AS min_duration,
       MAX(call_duration_in_minutes) AS max_duration,
       SUM(call_duration_in_minutes <= 0) AS nonpositive_durations
FROM CSAT;

-- 4. Date normalization checks. Source mixes MM/DD/YYYY and MM-DD-YYYY strings.
SELECT call_timestamp, COUNT(*) AS rows_count
FROM CSAT
GROUP BY call_timestamp
ORDER BY call_timestamp;
SELECT COUNT(*) AS rows_total,
       SUM(STR_TO_DATE(REPLACE(call_timestamp,'-','/'), '%m/%d/%Y') IS NULL) AS date_parse_failures,
       MIN(STR_TO_DATE(REPLACE(call_timestamp,'-','/'), '%m/%d/%Y')) AS first_date,
       MAX(STR_TO_DATE(REPLACE(call_timestamp,'-','/'), '%m/%d/%Y')) AS last_date,
       SUM(DAY(STR_TO_DATE(REPLACE(call_timestamp,'-','/'), '%m/%d/%Y')) <> Call_Day) AS call_day_mismatches
FROM CSAT;

-- 5. CSAT scores: inspect before deciding whether zero means "not rated".
SELECT csat_score, COUNT(*) AS rows_count,
       ROUND(100.0*COUNT(*)/(SELECT COUNT(*) FROM CSAT),2) AS pct_of_all_rows
FROM CSAT GROUP BY csat_score ORDER BY csat_score;
SELECT COUNT(*) AS total_calls,
       SUM(csat_score=0) AS zero_scores,
       ROUND(100.0*SUM(csat_score=0)/COUNT(*),2) AS zero_score_pct,
       SUM(csat_score>0) AS nonzero_scores,
       ROUND(100.0*SUM(csat_score>0)/COUNT(*),2) AS nonzero_score_pct,
       ROUND(AVG(NULLIF(csat_score,0)),2) AS avg_nonzero_score_assuming_zero_means_unrated,
       ROUND(AVG(csat_score),2) AS avg_including_zero_do_not_use_without_confirmation
FROM CSAT;
SELECT sentiment, COUNT(*) AS calls,
       SUM(csat_score=0) AS zero_score_calls,
       ROUND(AVG(NULLIF(csat_score,0)),2) AS avg_nonzero_score
FROM CSAT GROUP BY sentiment ORDER BY calls DESC;

-- 6. TASK: line chart - calls by calendar date. Use parsed date, not text sorting or Call_Day alone.
SELECT STR_TO_DATE(REPLACE(call_timestamp,'-','/'), '%m/%d/%Y') AS call_date,
       COUNT(*) AS calls
FROM CSAT
GROUP BY STR_TO_DATE(REPLACE(call_timestamp,'-','/'), '%m/%d/%Y')
ORDER BY call_date;
-- Investigate the exceptional last-day count in the line chart.
SELECT DAY(STR_TO_DATE(REPLACE(call_timestamp,'-','/'), '%m/%d/%Y')) AS day_of_month,
       COUNT(*) AS calls
FROM CSAT
GROUP BY DAY(STR_TO_DATE(REPLACE(call_timestamp,'-','/'), '%m/%d/%Y'))
ORDER BY day_of_month;

-- 7. TASK: doughnut chart - share of calls by channel.
SELECT channel, COUNT(*) AS calls,
       ROUND(100.0*COUNT(*)/(SELECT COUNT(*) FROM CSAT),2) AS call_pct
FROM CSAT GROUP BY channel ORDER BY calls DESC;

-- 8. TASK: map - call volume by state. In Power BI set state data category to State or Province and country to United States.
SELECT state, COUNT(*) AS calls,
       ROUND(100.0*COUNT(*)/(SELECT COUNT(*) FROM CSAT),2) AS call_pct
FROM CSAT GROUP BY state ORDER BY calls DESC;

-- 9. TASK: column chart - call reason.
SELECT reason, COUNT(*) AS calls,
       ROUND(100.0*COUNT(*)/(SELECT COUNT(*) FROM CSAT),2) AS call_pct
FROM CSAT GROUP BY reason ORDER BY calls DESC;

-- 10. TASK: bar chart - response_time is categorical SLA status, so chart call count by SLA category.
SELECT response_time, COUNT(*) AS calls,
       ROUND(100.0*COUNT(*)/(SELECT COUNT(*) FROM CSAT),2) AS call_pct
FROM CSAT GROUP BY response_time ORDER BY calls DESC;

-- 11. Extra analysis for insights: SLA category by channel and reason.
SELECT channel, response_time, COUNT(*) AS calls
FROM CSAT GROUP BY channel, response_time ORDER BY channel, calls DESC;
SELECT reason, response_time, COUNT(*) AS calls
FROM CSAT GROUP BY reason, response_time ORDER BY reason, calls DESC;

-- 12. Additional useful cuts: duration by reason/channel and satisfaction coverage.
SELECT reason, COUNT(*) AS calls,
       ROUND(AVG(call_duration_in_minutes),2) AS avg_call_duration_minutes,
       ROUND(AVG(NULLIF(csat_score,0)),2) AS avg_nonzero_csat,
       SUM(csat_score>0) AS scored_calls
FROM CSAT GROUP BY reason ORDER BY calls DESC;
SELECT channel, COUNT(*) AS calls,
       ROUND(AVG(call_duration_in_minutes),2) AS avg_call_duration_minutes,
       SUM(csat_score>0) AS scored_calls,
       ROUND(100.0*SUM(csat_score>0)/COUNT(*),2) AS score_coverage_pct,
       ROUND(AVG(NULLIF(csat_score,0)),2) AS avg_nonzero_csat
FROM CSAT GROUP BY channel ORDER BY calls DESC;
SELECT call_center, COUNT(*) AS calls,
       ROUND(AVG(call_duration_in_minutes),2) AS avg_duration_minutes,
       ROUND(AVG(NULLIF(csat_score,0)),2) AS avg_nonzero_csat
FROM CSAT GROUP BY call_center ORDER BY calls DESC;

