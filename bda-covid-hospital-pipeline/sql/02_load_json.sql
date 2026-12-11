-- Phase 2 | Step 2 (SQL version): load the semi-structured source (document.json) into bed_capacity


USE bda_health;

-- 1. Stage the raw JSON document (one row holding the whole JSON array)
DROP TABLE IF EXISTS json_raw;
CREATE TABLE json_raw (doc LONGTEXT);

LOAD DATA LOCAL INFILE 'C:/Users/User/Documents/BDA/document.json'
INTO TABLE json_raw
FIELDS TERMINATED BY '\t' ESCAPED BY ''
LINES TERMINATED BY '\n'
(doc);

-- 2. Flatten the JSON array into rows (semi-structured -> structured)
TRUNCATE TABLE bed_capacity;
INSERT INTO bed_capacity (`date`, state, district, type, beds)
SELECT jt.`date`, jt.state, jt.district, jt.type, jt.beds
FROM json_raw,
     JSON_TABLE(json_raw.doc, '$[*]' COLUMNS (
       `date`   DATE        PATH '$.date',
       state    VARCHAR(40) PATH '$.state',
       district VARCHAR(60) PATH '$.district',
       type     VARCHAR(40) PATH '$.type',
       beds     INT         PATH '$.beds'
     )) AS jt;

-- 3. Check
SELECT COUNT(*) AS bed_capacity_rows FROM bed_capacity;                     
SELECT MIN(`date`), MAX(`date`) FROM bed_capacity;                          
SELECT state, beds FROM bed_capacity
WHERE `date` = '2024-01-01' AND type = 'all' AND district = 'All Districts'
ORDER BY beds DESC;
