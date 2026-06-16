# NHS Operational Performance Dashboard

A portfolio project built around publicly available NHS England workforce data, combined with a synthetic patient safety incident dataset. The goal was to build something that reflects the kind of reporting an analyst in an NHS trust would actually produce not a showcase piece, but a functional operational dashboard a manager could use week to week.

Built with SQL (PostgreSQL), Power BI, Python, and Excel. Data covers January 2022 to March 2026.


## What this project covers

The dashboard tracks three things: how the NHS workforce has changed over time, where staff turnover is highest, and what the incident picture looks like across different service areas. The fourth page pulls those threads together to look at whether staffing pressure and incident volumes move in the same direction which is a question NHS operational teams genuinely care about.


## Data

Workforce data comes directly from NHS England's HCHS Workforce Statistics release (March 2026), available at [digital.nhs.uk](https://digital.nhs.uk/data-and-information/publications/statistical/nhs-workforce-statistics). This includes monthly FTE and headcount by staff group going back to 2009, regional and trust-level snapshots, and annual turnover figures covering leaver rates, joiner rates, and staff stability.

Incident data is synthetic. NHS patient safety data at incident level isn't publicly available, so I generated a realistic dataset of 1,200 records covering January 2022 to December 2024. The distributions severity weightings by incident type, reporting compliance rates, investigation thresholds are based on published NHS patient safety frameworks. It's clearly flagged as simulated throughout.


## Project 

```
nhs-operational-dashboard/
├── data/
│   ├── NHS_Dashboard_PowerBI_Data.xlsx   - cleaned and structured, ready to import
│   ├── NHS_Workforce_Cleaned.xlsx        - intermediate cleaned workforce data
│   └── NHS_Synthetic_Incident_Data.xlsx  - synthetic incidents with data notes sheet
├── sql/
│   └── NHS_SQL_Scripts.sql               - table definitions, load scripts, KPI queries
├── powerbi/
│   └── NHS_Dashboard.pbix
└── README.md
```


## Dashboard pages

Page 1 - Workforce overview
Monthly FTE trend from 2022 onwards, breakdown by main staff group, and a trust-level table so you can filter by region or ICS area.

Page 2 - Turnover and retention
Annual leaver and joiner rates over time, with a comparison across staff groups for the most recent year. The stability index sits alongside as a secondary measure It's arguably more useful than raw leaver rate for understanding actual workforce continuity.

Page 3 - Incident trends
Monthly incident volume broken down by severity, type, and service area. Reporting compliance (whether incidents were logged within 24 hours) is tracked separately because it's a governance metric in its own right.

Page 4 - Combined view
Overlays the FTE trend with monthly incident volumes for 2022-2024. The idea is to surface whether periods of lower staffing coincide with higher incident rates. The data doesn't prove causation, but it's the right question to ask and the kind of analysis an operational team would want to see.



## SQL queries

The SQL file covers table creation, data loading, and ten analytical queries. A couple worth noting:
Year-on-year FTE change uses a self-join on the yearly average to avoid point-in-time noise from individual months:

```sql
WITH yearly AS (
    SELECT staff_group, year, ROUND(AVG(value), 0) AS avg_fte
    FROM workforce_timeseries
    WHERE data_type = 'FTE'
      AND staff_group NOT LIKE '%All staff%'
    GROUP BY staff_group, year
)
SELECT
    curr.staff_group,
    curr.year,
    curr.avg_fte - prev.avg_fte AS change,
    ROUND((curr.avg_fte - prev.avg_fte) * 100.0 / NULLIF(prev.avg_fte, 0), 1) AS pct_change
FROM yearly curr
JOIN yearly prev
  ON curr.staff_group = prev.staff_group
 AND curr.year = prev.year + 1
ORDER BY curr.year DESC, change DESC;
```

The combined workforce-incident query uses a LEFT JOIN so months with no incidents still appear in the FTE trend rather than dropping out:

```sql
FROM monthly_fte f
LEFT JOIN monthly_incidents i ON f.month = i.month
```



## Notes

The workforce data is published under the Open Government Licence v3.0.

The incident dataset is entirely synthetic and does not represent real patient data or real NHS incidents. A data notes sheet is included in the file explaining how it was generated.
