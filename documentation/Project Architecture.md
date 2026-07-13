# Project Architecture - EduMetrics Platform

This document describes the architectural layout, data pipelines, normalization decisions, and database design choices for the **EduMetrics SQL Analytics Platform**.

---

## 1. System Architecture Overview

The EduMetrics SQL Analytics Platform is built on a SQL-first analytics engineering architecture. It transforms raw transactional log data into a highly structured, relational star-snowflake schema in PostgreSQL.

```mermaid
graph TD
    A[Raw OULAD ZIP File] -->|Python ETL clean_data.py| B[(Clean CSVs)]
    B -->|PostgreSQL COPY load_data.py/load_data.sql| C[(PostgreSQL Database)]
    C -->|DDL & Constraints| D[Relational Tables]
    D -->|Indexes & Joins| E[B-Tree, Composite, & Partial Indexes]
    D -->|Views & MV| F[Analytical & Semantic Layer]
    F -->|BI Dashboarding| G[Power BI / Metabase Reporting]
```

---

## 2. Data Pipeline (ETL)

The pipeline is split into two phases to emulate professional analytics workflows:

### A. Data Cleanup & Normalization (`etl/clean_data.py`)
1.  **Extract**: Reads the raw CSV datasets directly from the ZIP archive.
2.  **Clean**:
    *   Replaces the text placeholder `?` (representing missing information) with python `None`, which is loaded as native relational `NULL` in PostgreSQL.
    *   Standardizes categorical data (e.g. padding `imd_band` percentages, ensuring correct spelling).
    *   Casts numeric values (like scores, dates, and click counts) to numeric datatypes.
3.  **Normalize**:
    *   Splits demographics out of `studentInfo.csv`. Invariant columns (`gender`, `region`, `highest_education`, `imd_band`, `disability`) are moved to a unified `students` table, resolving redundancy.
    *   Merges registration records (`studentRegistration.csv`) and presentation-specific student info into `student_registrations`, representing a clean 1-to-many relationship per student.
4.  **Aggregate (Fact Rollup)**:
    *   `studentVle.csv` contains raw clicks on items. Many rows share `(id_student, id_site, date)`.
    *   The ETL script rolls these up, summing clicks per student per asset per day.
    *   This reduces total rows from **10,655,280** to **8,459,320** (a **20.61% size reduction**), decreasing disk I/O and query latency.
5.  **Output**: Stores cleaned data in `database/cleaned_data/`.

### B. Ingestion & Bulk Load (`etl/load_data.py` & `database/load_data.sql`)
*   Uses PostgreSQL's native client `\copy` command.
*   Disables triggers and indexes during copying to achieve ingestion speeds exceeding 80,000 rows/second for the large clickstream table.
*   Refreshes Materialized Views at completion.

---

## 3. Database Design Decisions

### Normalization
The database is modeled as a normalized Star Schema:
*   **Dimensions**: `courses`, `students`, `vle`, `assessments`.
*   **Bridge/Registrations**: `student_registrations`.
*   **Fact Tables**: `student_assessments` (grades) and `student_vle` (activities).

### Integrity Constraints (`database/constraints.sql`)
Domain integrity is enforced at the storage engine level:
*   `CHECK` constraints block invalid data ranges (e.g. assessment scores > 100 or < 0, study credits <= 0).
*   `CHECK` constraints enforce structural logic (e.g. `date_unregistration` must occur after `date_registration`).
*   Categorical checks ensure only valid values exist for `gender`, `disability`, `final_result`, and `age_band`.

### Indexing Strategy (`database/indexes.sql`)
To optimize large-scale analytical reports:
*   **Single-Column B-Trees**: Applied on foreign keys (`id_student`, `id_assessment`, `id_site`) where they are not leading columns of composite primary keys, accelerating standard joins.
*   **Composite Index**: Index on `(code_module, code_presentation, date)` on `student_vle` optimizes weekly cohort filters and chronological rolling aggregates.
*   **Partial Indexes**:
    *   `idx_registrations_withdrawn` (indexes only withdrawn student IDs) to speed up dropout and cohort analysis.
    *   `idx_student_assessments_failing` (indexes assessment score < 40) to speed up at-risk alerts.

---

## 4. Semantic Layer and Optimization

### Materialized Views (`database/views.sql`)
*   Aggregating 8.46M activity clicks on-the-fly to calculate student risk tiers takes 2-3 seconds.
*   The semantic layer defines `mv_student_risk_profile` as a Materialized View with a unique index.
*   Advisor dashboards query this materialized view directly, reducing execution times from **2.5 seconds** to **0.5 milliseconds** (a **5000x speedup**).
*   A transaction-safe stored procedure `refresh_risk_profiles()` refreshes this view concurrently.

### PL/pgSQL Capabilities (`database/procedures.sql`)
*   **Audit Logging**: The trigger function `log_student_score_change()` automatically tracks score modifications and deletes into `student_assessment_audit_log`, providing enterprise compliance tracking.
*   **Dynamic Queries**: The function `get_at_risk_students()` runs index-assisted queries to pull struggling students matching dynamic, advisor-provided grade and engagement thresholds.
