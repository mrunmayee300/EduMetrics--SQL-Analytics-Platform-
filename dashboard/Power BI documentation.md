# Power BI Dashboard Ingestion & Modeling Documentation

This document describes how to connect the PostgreSQL semantic layer of the **EduMetrics SQL Analytics Platform** to Power BI, configure the analytical model, write key DAX measures, and design executive reporting pages.

---

## 1. Connecting Power BI to PostgreSQL

To ingest the PostgreSQL data:
1.  Open Power BI Desktop and select **Get Data** -> **PostgreSQL Database**.
2.  Enter the server details (e.g. `localhost`) and database name (`edumetrics`).
3.  Choose **Import** mode (recommended for high-performance dashboards, as Power BI's VertiPaq engine will compress the 8M+ click rows for fast visual rendering).
4.  In the Navigator window, select the following clean views from the semantic layer rather than raw tables:
    *   `v_student_demographics` (Student Dimension)
    *   `v_student_assessments_detail` (Grades Fact Table)
    *   `v_student_daily_engagement` (VLE Activity Fact Table)
    *   `v_course_performance_summary` (Course Cohort Aggregates)
    *   `mv_student_risk_profile` (Materialized View for Student Risk Alerts)

---

## 2. Power BI Data Model (Star Schema)

In the Model view, arrange the tables in a **Star Schema** layout. Avoid complex snowflaking to ensure maximum DAX performance:

```
                  +--------------------------+
                  |         courses          | (Dimension)
                  +--------------------------+
                               | 1
                               |
                               | *
               +-------------------------------+
               |  v_student_assessments_detail | (Fact Table: Grades)
               +-------------------------------+
                               *
                               |
                               | 1
                  +--------------------------+
                  |  v_student_demographics  | (Dimension: Student Details)
                  +--------------------------+
                               | 1
                               |
                               | *
               +-------------------------------+
               |  v_student_daily_engagement   | (Fact Table: Clicks)
               +-------------------------------+
                               *
                               |
                               | 1
                  +--------------------------+
                  |           vle            | (Dimension: VLE materials)
                  +--------------------------+
```

### Relationships:
1.  `v_student_demographics` (1) to `v_student_assessments_detail` (*) on `id_student` (Active, Single cross-filter).
2.  `v_student_demographics` (1) to `v_student_daily_engagement` (*) on `id_student` (Active, Single cross-filter).
3.  `courses` (1) to `v_student_assessments_detail` (*) on composite key or `(code_module, code_presentation)` (Active).
4.  `vle` (1) to `v_student_daily_engagement` (*) on `id_site` (Active).

---

## 3. Key DAX Measures

Create a dedicated measures table `_Measures` and implement these calculations:

### Enrollment & Retention
*   **Total Enrollments**:
    ```dax
    Total Enrollments = COUNT(v_student_demographics[id_student])
    ```
*   **Total Active Students** (excluding dropouts):
    ```dax
    Total Active Students = CALCULATE(
        [Total Enrollments], 
        v_student_demographics[final_result] <> "Withdrawn"
    )
    ```
*   **Total Dropouts**:
    ```dax
    Total Dropouts = CALCULATE(
        [Total Enrollments], 
        v_student_demographics[final_result] = "Withdrawn"
    )
    ```
*   **Dropout Rate %**:
    ```dax
    Dropout Rate % = DIVIDE([Total Dropouts], [Total Enrollments], 0)
    ```

### Academic Performance
*   **Average Score**:
    ```dax
    Average Score = AVERAGE(v_student_assessments_detail[score])
    ```
*   **Weighted Grade Contribution**:
    ```dax
    Weighted Grade = SUM(v_student_assessments_detail[weighted_score_contrib])
    ```
*   **Pass Rate %**:
    ```dax
    Pass Rate % = DIVIDE(
        CALCULATE([Total Enrollments], v_student_demographics[final_result] IN {"Pass", "Distinction"}), 
        [Total Active Students], 
        0
    )
    ```

### Engagement Logs
*   **Total VLE Clicks**:
    ```dax
    Total VLE Clicks = SUM(v_student_daily_engagement[total_clicks])
    ```
*   **Average Clicks per Student**:
    ```dax
    Avg Clicks per Student = DIVIDE([Total VLE Clicks], [Total Enrollments], 0)
    ```

### Risk Profiling
*   **Students Classified High Risk**:
    ```dax
    High Risk Student Count = CALCULATE(
        DISTINCTCOUNT(mv_student_risk_profile[id_student]), 
        mv_student_risk_profile[risk_tier] = "High Risk"
    )
    ```

---

## 4. Visual Layout & Wireframe Plan

We recommend designing a **3-page dashboard** aimed at Course Directors and Student Advisors.

### Page 1: Cohort Overview (Executive Dashboard)
*   **KPI Cards**: Total Enrollments, Pass Rate %, Dropout Rate %, Avg Clicks.
*   **Donut Chart**: Student Outcomes (Distinction, Pass, Fail, Withdrawn).
*   **Bar Chart**: Dropout Rate % by Course Presentation.
*   **Line Chart**: Cumulative Clicks over Course Term Day (colored by student final result to show separation).

### Page 2: VLE Engagement Analytics
*   **Scatter Plot**: Average Score (Y-axis) vs. Total VLE Clicks (X-axis) grouped by student cohorts.
*   **Bar Chart**: Total Clicks by Activity Type (forum, oucontent, resource, quiz).
*   **Heatmap Calendar**: Daily Clicks count over weeks to spot cramming or holidays.

### Page 3: Advisor Intervention Panel (At-Risk Dashboard)
*   **KPI Card**: High Risk Students Count.
*   **Risk Tier Slicer**: High Risk, Medium Risk, Low Risk.
*   **Table Grid (Drill-through ready)**:
    `Student ID` | `Course` | `Avg Score` | `Total Clicks` | `Risk Classification` | `Disability Status`
*   **Actionable Trigger**: A button linking to the advisor's email client, passing student IDs with performance summaries for quick outreach.
