-- 1. DDL

CREATE DATABASE IF NOT EXISTS spalek_daniel_sebastian_capstone_raw;

CREATE TABLE spalek_daniel_sebastian_capstone_raw.crime
(
    `dr_no` String,
    `date_reported` Date,
    `date_occurred` Date,
    `time_occurred` String,
    `area_id` UInt8,
    `area_name` LowCardinality(String),
    `reporting_district` UInt16,
    `part_1_2` UInt8,
    `crime_code` UInt16,
    `crime_description` LowCardinality(String),
    `mocodes` String,
    `victim_age` UInt8,
    `victim_sex` LowCardinality(String),
    `victim_descent` LowCardinality(String),
    `premise_code` UInt16,
    `premise_description` LowCardinality(String),
    `weapon_code` UInt16,
    `weapon_description` LowCardinality(String),
    `status` LowCardinality(String),
    `status_description` LowCardinality(String),
    `crime_code_1` UInt16,
    `crime_code_2` UInt16,
    `crime_code_3` UInt16,
    `crime_code_4` UInt16,
    `location` String,
    `cross_street` String,
    `latitude` Float64,
    `longitude` Float64
)
ENGINE = MergeTree
ORDER BY (area_id, date_occurred, dr_no)
SETTINGS index_granularity = 8192

-- 2. Data import

INSERT INTO spalek_daniel_sebastian_capstone_raw.crime
(
    dr_no, date_reported, date_occurred, time_occurred,
    area_id, area_name, reporting_district, part_1_2,
    crime_code, crime_description, mocodes,
    victim_age, victim_sex, victim_descent,
    premise_code, premise_description,
    weapon_code, weapon_description,
    status, status_description,
    crime_code_1, crime_code_2, crime_code_3, crime_code_4,
    location, cross_street, latitude, longitude
)
SELECT
    `DR_NO`,
    toDate(parseDateTimeBestEffort(`Date Rptd`)),
    toDate(parseDateTimeBestEffort(`DATE OCC`)),
    `TIME OCC`,
    toUInt8OrZero(`AREA`),
    `AREA NAME`,
    toUInt16OrZero(`Rpt Dist No`),
    toUInt8OrZero(`Part 1-2`),
    toUInt16OrZero(`Crm Cd`),
    `Crm Cd Desc`,
    `Mocodes`,
    if(
        toUInt16OrNull(`Vict Age`) BETWEEN 1 AND 120,
        toUInt8OrZero(`Vict Age`),
        255
    ),
    `Vict Sex`,
    `Vict Descent`,
    toUInt16OrZero(`Premis Cd`),
    `Premis Desc`,
    toUInt16OrZero(`Weapon Used Cd`),
    `Weapon Desc`,
    `Status`,
    `Status Desc`,
    toUInt16OrZero(`Crm Cd 1`),
    toUInt16OrZero(`Crm Cd 2`),
    toUInt16OrZero(`Crm Cd 3`),
    toUInt16OrZero(`Crm Cd 4`),
    `LOCATION`,
    `Cross Street`,
    toFloat64OrZero(`LAT`),
    toFloat64OrZero(`LON`)
FROM s3(
    capstone_s3,
    url='http://s3-garage-local.storage.svc.cluster.local:3900/capstone-uploads/spalek_daniel_sebastian/data.csv.gz',
    format='CSVWithNames',
    structure='`DR_NO` String, `Date Rptd` String, `DATE OCC` String, `TIME OCC` String, `AREA` String, `AREA NAME` String, `Rpt Dist No` String, `Part 1-2` String, `Crm Cd` String, `Crm Cd Desc` String, `Mocodes` String, `Vict Age` String, `Vict Sex` String, `Vict Descent` String, `Premis Cd` String, `Premis Desc` String, `Weapon Used Cd` String, `Weapon Desc` String, `Status` String, `Status Desc` String, `Crm Cd 1` String, `Crm Cd 2` String, `Crm Cd 3` String, `Crm Cd 4` String, `LOCATION` String, `Cross Street` String, `LAT` String, `LON` String'
)
SETTINGS
    max_threads = 1,
    max_insert_threads = 1,
    max_block_size = 8192,
    max_insert_block_size = 8192,
    input_format_parallel_parsing = 0;

-- 3. Import control

SELECT
    count()                    AS pocet_radku,
    min(date_occurred)         AS od,
    max(date_occurred)         AS do,
    round(sum(victim_age), 2)  AS kontrolni_soucet
FROM spalek_daniel_sebastian_capstone_raw.crime;

SELECT * FROM spalek_daniel_sebastian_capstone_raw.crime LIMIT 20;

-- 4. Analytic sql

-- Dotaz 1: 3 typy nejčetnějších trestných činů v každé oblasti
WITH pocty AS (
    SELECT
        area_name,
        crime_description,
        count() AS pocet
    FROM spalek_daniel_sebastian_capstone_raw.crime
    GROUP BY area_name, crime_description
),
poradi AS (
    SELECT
        area_name,
        crime_description,
        pocet,
        rank() OVER (PARTITION BY area_name ORDER BY pocet DESC) AS poradi
    FROM pocty
)
SELECT *
FROM poradi
WHERE poradi <= 3
ORDER BY area_name, poradi;

-- Dotaz 2: O kolik procent se měsíc od měsíce změnil počet činů
WITH mesicne AS (
    SELECT
        toStartOfMonth(date_occurred) AS mesic,
        count() AS pocet
    FROM spalek_daniel_sebastian_capstone_raw.crime
    GROUP BY mesic
),
s_predchozim AS (
    SELECT
        mesic,
        pocet,
        lag(pocet, 1, NULL) OVER (ORDER BY mesic) AS predchozi
    FROM mesicne
)
SELECT
    mesic,
    pocet,
    predchozi,
    pocet - predchozi AS rozdil,
    round(100 * (pocet - predchozi) / predchozi, 2) AS zmena_procent
FROM s_predchozim
WHERE predchozi IS NOT NULL
ORDER BY mesic;

-- Dotaz 3: Kumulativní počet činů a tříměsíční klouzavý průměr
WITH mesicne AS (
    SELECT
        toStartOfMonth(date_occurred) AS mesic,
        count() AS pocet
    FROM spalek_daniel_sebastian_capstone_raw.crime
    GROUP BY mesic
)
SELECT
    mesic,
    pocet,
    sum(pocet) OVER (ORDER BY mesic ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS kumulativne,
    round(avg(pocet) OVER (ORDER BY mesic ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS klouzavy_prumer
FROM mesicne
ORDER BY mesic;