-- NHS Operational Performance Dashboard
-- Adela Mark Pinto
-- Data: NHS England HCHS Workforce Statistics (March 2026) + synthetic incident data


-- create tables

CREATE TABLE workforce_timeseries (
    id               SERIAL PRIMARY KEY,
    data_type        VARCHAR(10),
    main_staff_group VARCHAR(100),
    staff_group      VARCHAR(100),
    report_date      DATE,
    year             INT,
    month_label      VARCHAR(10),
    value            NUMERIC(12,2)
);

CREATE TABLE workforce_by_org (
    id                                    SERIAL PRIMARY KEY,
    snapshot_date                         DATE,
    data_type                             VARCHAR(10),
    region_code                           VARCHAR(10),
    region_name                           VARCHAR(100),
    ics_code                              VARCHAR(10),
    ics_name                              VARCHAR(150),
    organisation_name                     VARCHAR(200),
    organisation_code                     VARCHAR(20),
    all_staff_fte                         NUMERIC(12,2),
    professionally_qualified_clinical_fte NUMERIC(12,2),
    hchs_doctors_fte                      NUMERIC(12,2),
    nurses_health_visitors_fte            NUMERIC(12,2),
    midwives_fte                          NUMERIC(12,2),
    ambulance_staff_fte                   NUMERIC(12,2),
    scientific_therapeutic_technical_fte  NUMERIC(12,2),
    support_to_clinical_fte               NUMERIC(12,2),
    nhs_infrastructure_support_fte        NUMERIC(12,2)
);

CREATE TABLE workforce_turnover (
    id               SERIAL PRIMARY KEY,
    period           VARCHAR(20),
    year_end         INT,
    main_staff_group VARCHAR(100),
    staff_group      VARCHAR(100),
    fte_start        NUMERIC(12,2),
    leavers_fte      NUMERIC(12,2),
    joiners_fte      NUMERIC(12,2),
    fte_end          NUMERIC(12,2),
    leaver_rate_pct  NUMERIC(6,2),
    joiner_rate_pct  NUMERIC(6,2),
    stability_index  NUMERIC(6,2)
);

CREATE TABLE incidents (
    incident_id            VARCHAR(15) PRIMARY KEY,
    incident_date          DATE,
    month_label            VARCHAR(10),
    year                   INT,
    service_area           VARCHAR(60),
    incident_type          VARCHAR(50),
    severity               VARCHAR(10),
    outcome                VARCHAR(60),
    reported_within_24hrs  VARCHAR(3),
    investigation_required VARCHAR(3)
);


-- load data
-- update file paths before running

COPY workforce_timeseries (data_type, main_staff_group, staff_group, report_date, year, month_label, value)
FROM '/your/path/FTE_Headcount_Timeseries.csv'
DELIMITER ',' CSV HEADER;

COPY workforce_by_org (snapshot_date, data_type, region_code, region_name, ics_code, ics_name,
    organisation_name, organisation_code, all_staff_fte, professionally_qualified_clinical_fte,
    hchs_doctors_fte, nurses_health_visitors_fte, midwives_fte, ambulance_staff_fte,
    scientific_therapeutic_technical_fte, support_to_clinical_fte, nhs_infrastructure_support_fte)
FROM '/your/path/FTE_By_Region_Organisation.csv'
DELIMITER ',' CSV HEADER;

COPY workforce_turnover (period, year_end, main_staff_group, staff_group, fte_start,
    leavers_fte, joiners_fte, fte_end, leaver_rate_pct, joiner_rate_pct, stability_index)
FROM '/your/path/Turnover_By_Staff_Group.csv'
DELIMITER ',' CSV HEADER;

COPY incidents (incident_id, incident_date, month_label, year, service_area,
    incident_type, severity, outcome, reported_within_24hrs, investigation_required)
FROM '/your/path/NHS_Synthetic_Incident_Data.csv'
DELIMITER ',' CSV HEADER;


-- monthly FTE trend, all staff
SELECT
    report_date,
    month_label,
    ROUND(value, 0) AS total_fte
FROM workforce_timeseries
WHERE data_type = 'FTE'
  AND staff_group = 'All staff groups'
  AND main_staff_group = 'All staff groups'
ORDER BY report_date;


-- FTE split by staff group at the latest snapshot
SELECT
    staff_group,
    ROUND(value, 0) AS fte,
    ROUND(value * 100.0 / SUM(value) OVER (), 1) AS pct_of_total
FROM workforce_timeseries
WHERE data_type = 'FTE'
  AND report_date = (SELECT MAX(report_date) FROM workforce_timeseries)
  AND main_staff_group != 'All staff groups'
  AND staff_group NOT LIKE '%All staff%'
ORDER BY fte DESC;


-- year-on-year FTE change per staff group
WITH yearly AS (
    SELECT
        staff_group,
        year,
        ROUND(AVG(value), 0) AS avg_fte
    FROM workforce_timeseries
    WHERE data_type = 'FTE'
      AND staff_group NOT LIKE '%All staff%'
    GROUP BY staff_group, year
)
SELECT
    curr.staff_group,
    curr.year,
    curr.avg_fte AS fte_this_year,
    prev.avg_fte AS fte_last_year,
    curr.avg_fte - prev.avg_fte AS change,
    ROUND((curr.avg_fte - prev.avg_fte) * 100.0 / NULLIF(prev.avg_fte, 0), 1) AS pct_change
FROM yearly curr
JOIN yearly prev
  ON curr.staff_group = prev.staff_group
 AND curr.year = prev.year + 1
ORDER BY curr.year DESC, change DESC;


-- annual leaver and joiner rates, all staff
SELECT
    period,
    year_end,
    ROUND(leavers_fte, 0)  AS leavers,
    ROUND(joiners_fte, 0)  AS joiners,
    leaver_rate_pct,
    joiner_rate_pct,
    stability_index
FROM workforce_turnover
WHERE staff_group = 'All staff groups'
ORDER BY year_end;


-- top 10 staff groups by leaver rate, most recent year
SELECT
    staff_group,
    leaver_rate_pct,
    joiner_rate_pct,
    stability_index,
    ROUND(leavers_fte, 0) AS leavers
FROM workforce_turnover
WHERE year_end = (SELECT MAX(year_end) FROM workforce_turnover)
  AND staff_group NOT LIKE '%All staff%'
ORDER BY leaver_rate_pct DESC
LIMIT 10;


-- monthly incident volumes by severity
SELECT
    year,
    month_label,
    COUNT(*) AS total,
    SUM(CASE WHEN severity = 'High'   THEN 1 ELSE 0 END) AS high,
    SUM(CASE WHEN severity = 'Medium' THEN 1 ELSE 0 END) AS medium,
    SUM(CASE WHEN severity = 'Low'    THEN 1 ELSE 0 END) AS low
FROM incidents
GROUP BY year, month_label
ORDER BY MIN(incident_date);


-- severity breakdown within each incident type
SELECT
    incident_type,
    severity,
    COUNT(*) AS count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (PARTITION BY incident_type), 1) AS pct_within_type
FROM incidents
GROUP BY incident_type, severity
ORDER BY incident_type, severity;


-- reporting compliance by service area
SELECT
    service_area,
    COUNT(*) AS total_incidents,
    SUM(CASE WHEN reported_within_24hrs = 'Yes' THEN 1 ELSE 0 END) AS reported_on_time,
    ROUND(
        SUM(CASE WHEN reported_within_24hrs = 'Yes' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1
    ) AS compliance_pct
FROM incidents
GROUP BY service_area
ORDER BY compliance_pct;


-- combined workforce and incident trend, 2022-2024
-- used for the cross-dataset page in Power BI
WITH monthly_fte AS (
    SELECT
        DATE_TRUNC('month', report_date) AS month,
        ROUND(AVG(value), 0) AS avg_fte
    FROM workforce_timeseries
    WHERE data_type = 'FTE'
      AND staff_group = 'All staff groups'
      AND main_staff_group = 'All staff groups'
      AND year BETWEEN 2022 AND 2024
    GROUP BY 1
),
monthly_incidents AS (
    SELECT
        DATE_TRUNC('month', incident_date) AS month,
        COUNT(*) AS total,
        SUM(CASE WHEN severity = 'High' THEN 1 ELSE 0 END) AS high_severity
    FROM incidents
    GROUP BY 1
)
SELECT
    f.month,
    TO_CHAR(f.month, 'Mon-YYYY') AS month_label,
    f.avg_fte,
    i.total AS incident_count,
    i.high_severity,
    ROUND(i.high_severity * 100.0 / NULLIF(i.total, 0), 1) AS high_severity_pct
FROM monthly_fte f
LEFT JOIN monthly_incidents i ON f.month = i.month
ORDER BY f.month;


-- views for Power BI direct query connection

CREATE OR REPLACE VIEW vw_workforce_trend AS
SELECT report_date, month_label, year, staff_group, data_type, value
FROM workforce_timeseries
WHERE staff_group NOT LIKE '%All staff%';

CREATE OR REPLACE VIEW vw_turnover_summary AS
SELECT period, year_end, staff_group, leaver_rate_pct, joiner_rate_pct, stability_index
FROM workforce_turnover
WHERE staff_group NOT LIKE '%All staff%';

CREATE OR REPLACE VIEW vw_incident_summary AS
SELECT incident_date, month_label, year, service_area,
       incident_type, severity, outcome,
       reported_within_24hrs, investigation_required
FROM incidents;
