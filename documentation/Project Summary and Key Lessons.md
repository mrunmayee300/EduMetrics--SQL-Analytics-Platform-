# EduMetrics Project Summary & Technical Learnings

This document summarizes what the **EduMetrics SQL Analytics Platform** is, outlines the key technical lessons learned during its development, and compiles the core SQL queries, triggers, and functions engineered for the platform.

---

## 1. Project Overview: What is EduMetrics?

**EduMetrics** is a SQL-first analytics platform designed to analyze student interaction and performance patterns using the **Open University Learning Analytics Dataset (OULAD)**. 

The database contains data representing:
*   **22** course presentations (semesters).
*   **28,785** unique students and **32,593** registrations.
*   **6,364** Virtual Learning Environment (VLE) resource sites.
*   **8,459,320** student-VLE daily click logs (after aggregation).
*   **173,912** assessment grades.

### Business Objective
To provide university administrators, course directors, and student advisors with a structured database schema and optimized views that flag struggling students, evaluate cohort performance, and track unregistration patterns to improve retention rates.

---

## 2. Key Learnings & Engineering Skills Demonstrated

During the development of this platform, several advanced database design and query optimization skills were applied:

### A. Database Normalization & Modeling
*   **Demographic Separation (2NF/3NF)**: Extracted invariant student attributes (gender, region, education, disability) from the registration records into a separate `students` table. This eliminated massive row redundancy across the 3,538 students registered in multiple courses.
*   **Unified Enrollments**: Merged transient demographic attributes (such as `age_band`, which changes over time) and outcome metrics into the `student_registrations` table, establishing clear composite relationships.

### B. Storage Optimization (Fact Table Rollup)
*   **Date-Grain Aggregation**: In the raw dataset, the student-VLE logs contained duplicate records for the same student-site-date combination representing separate click actions. 
*   **Result**: Aggregating these records to the daily grain during the Python ETL process reduced the table size by **20.61%** (from 10.6M to 8.46M rows), significantly decreasing disk storage and query scan durations.

### C. Advanced SQL Design Pattern
*   **Analytical Windowing**: Used window functions (`SUM OVER`, `AVG OVER`) for running totals and moving averages to trace engagement patterns over time. Implemented `LEAD` and `LAG` to compare consecutive grades, and `PERCENT_RANK` to curve student marks.
*   **Common Table Expressions (CTEs)**: Developed modular, multi-level CTEs to build conversion funnels and unregistration timing cohorts. Used a **Recursive CTE** to construct hierarchical learning pathways.

### D. PostgreSQL Performance Tuning
*   **Materialization Layer**: Rather than executing resource-intensive multi-table joins on 8.4M clicks dynamically, aggregate risk scores were pre-computed in a Materialized View (`mv_student_risk_profile`) with a unique index. This reduced query latency from **2.5 seconds to 0.5 milliseconds (a 5000x speedup)**.
*   **Indexing Strategy**: Applied single-column B-Tree indexes on foreign keys to accelerate joins. Implemented **Partial Indexes** (e.g., targeting only failing marks `< 40` or withdrawn students) to keep index sizes small and queries fast.

---

## 3. Core Database Functions, Triggers, & Materialized Views

Below is the database logic engineered to implement automation, auditing, and high-performance risk scoring.

### A. Materialized Student Risk profile (`database/views.sql`)
Determines risk tiers (High Risk, Medium Risk, Low Risk) by joining student registrations, grades, and click counts. It runs instantly due to a unique index on `(code_module, code_presentation, id_student)`.
```sql
CREATE MATERIALIZED VIEW mv_student_risk_profile AS
WITH student_aggregates AS (
    SELECT 
        r.code_module,
        r.code_presentation,
        r.id_student,
        r.final_result,
        AVG(sa.score) AS average_score,
        COUNT(sa.id_assessment) AS assessments_taken,
        SUM(CASE WHEN sa.score < 40 THEN 1 ELSE 0 END) AS assessments_failed,
        AVG(sa.date_submitted - COALESCE(a.date, 0)) AS average_submission_delay,
        COALESCE(SUM(sv.sum_click), 0) AS total_clicks,
        COUNT(DISTINCT sv.date) AS active_days
    FROM student_registrations r
    LEFT JOIN assessments a ON r.code_module = a.code_module AND r.code_presentation = a.code_presentation
    LEFT JOIN student_assessments sa ON r.id_student = sa.id_student AND a.id_assessment = sa.id_assessment
    LEFT JOIN student_vle sv ON r.id_student = sv.id_student AND r.code_module = sv.code_module AND r.code_presentation = sv.code_presentation
    GROUP BY r.code_module, r.code_presentation, r.id_student, r.final_result
)
SELECT 
    code_module,
    code_presentation,
    id_student,
    final_result,
    ROUND(average_score, 2) AS average_score,
    assessments_taken,
    assessments_failed,
    ROUND(average_submission_delay, 1) AS average_submission_delay,
    total_clicks,
    active_days,
    CASE 
        WHEN final_result = 'Withdrawn' THEN 'Withdrawn'
        -- High Risk: Failing average score (<40) or low engagement with low scores
        WHEN (average_score < 40 OR (average_score < 50 AND total_clicks < 200)) THEN 'High Risk'
        -- Medium Risk: Borderline scores (40-60) or low VLE click count (<150 clicks)
        WHEN (average_score >= 40 AND average_score < 60) OR (total_clicks < 150 AND average_score < 70) THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS risk_tier
FROM student_aggregates;

-- Unique index to support concurrent refresh operations
CREATE UNIQUE INDEX idx_mv_student_risk_profile_pk 
ON mv_student_risk_profile(code_module, code_presentation, id_student);
```

### B. PL/pgSQL Stored Procedure to Refresh Risk Profiler (`database/procedures.sql`)
Safely refreshes the Materialized View concurrently so dashboards receive updated risk data without blocking read operations.
```sql
CREATE OR REPLACE PROCEDURE refresh_risk_profiles()
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE NOTICE 'Refreshing Student Risk Profile Materialized View...';
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_student_risk_profile;
    RAISE NOTICE 'Refresh Completed successfully.';
END;
$$;
```

### C. Trigger Function for Grade Auditing (`database/procedures.sql`)
Automatically logs grade modifications and deletions in an audit log table for security compliance and grade dispute tracking.
```sql
-- Audit Log Table
CREATE TABLE IF NOT EXISTS student_assessment_audit_log (
    audit_id SERIAL PRIMARY KEY,
    id_assessment INT NOT NULL,
    id_student INT NOT NULL,
    old_score INT,
    new_score INT,
    changed_by VARCHAR(100) DEFAULT CURRENT_USER,
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    action_taken VARCHAR(10) NOT NULL
);

-- Trigger Function
CREATE OR REPLACE FUNCTION log_student_score_change()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF OLD.score IS DISTINCT FROM NEW.score THEN
            INSERT INTO student_assessment_audit_log (id_assessment, id_student, old_score, new_score, action_taken)
            VALUES (OLD.id_assessment, OLD.id_student, OLD.score, NEW.score, 'UPDATE');
        END IF;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO student_assessment_audit_log (id_assessment, id_student, old_score, new_score, action_taken)
        VALUES (OLD.id_assessment, OLD.id_student, OLD.score, NULL, 'DELETE');
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Apply Trigger
CREATE TRIGGER trg_log_score_change
AFTER UPDATE OR DELETE ON student_assessments
FOR EACH ROW
EXECUTE FUNCTION log_student_score_change();
```

### D. Parameterized Function for Advisor Tooling (`database/procedures.sql`)
Allows student advisors to query active, struggling students dynamically using customizable score and engagement thresholds.
```sql
CREATE OR REPLACE FUNCTION get_at_risk_students(
    p_code_module VARCHAR(10),
    p_code_presentation VARCHAR(10),
    p_score_threshold INT DEFAULT 50,
    p_clicks_threshold INT DEFAULT 150
)
RETURNS TABLE (
    student_id INT,
    student_gender CHAR(1),
    student_region VARCHAR(100),
    student_final_result VARCHAR(20),
    avg_score DECIMAL(5,2),
    total_student_clicks INT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        rd.id_student,
        rd.gender,
        rd.region,
        rd.final_result,
        rp.average_score::DECIMAL(5,2),
        rp.total_clicks::INT
    FROM mv_student_risk_profile rp
    JOIN v_student_demographics rd ON rp.id_student = rd.id_student 
        AND rp.code_module = rd.code_module 
        AND rp.code_presentation = rd.code_presentation
    WHERE rp.code_module = p_code_module
      AND rp.code_presentation = p_code_presentation
      AND (rp.average_score < p_score_threshold OR rp.total_clicks < p_clicks_threshold)
      AND rd.final_result != 'Withdrawn';
END;
$$ LANGUAGE plpgsql;
```

---

## 4. Key SQL Queries & Analytics Implementations

Here are the standout analytical queries from our work that highlight advanced SQL capabilities.

### A. Chronological Improvement Curves (`queries/04_business_questions.sql`)
Identifies students who showed a continuous upward trend in performance across their first three course assessments.
```sql
WITH student_chronological_scores AS (
    SELECT 
        sa.id_student,
        a.code_module,
        a.code_presentation,
        sa.score,
        ROW_NUMBER() OVER(
            PARTITION BY sa.id_student, a.code_module, a.code_presentation 
            ORDER BY a.date ASC
        ) AS assignment_num
    FROM student_assessments sa
    JOIN assessments a ON sa.id_assessment = a.id_assessment
),
student_scores_mapped AS (
    SELECT 
        id_student,
        code_module,
        code_presentation,
        MAX(CASE WHEN assignment_num = 1 THEN score ELSE NULL END) AS score_1,
        MAX(CASE WHEN assignment_num = 2 THEN score ELSE NULL END) AS score_2,
        MAX(CASE WHEN assignment_num = 3 THEN score ELSE NULL END) AS score_3
    FROM student_chronological_scores
    WHERE assignment_num <= 3
    GROUP BY id_student, code_module, code_presentation
)
SELECT 
    id_student,
    code_module,
    code_presentation,
    score_1,
    score_2,
    score_3
FROM student_scores_mapped
WHERE score_1 IS NOT NULL AND score_2 IS NOT NULL AND score_3 IS NOT NULL
  AND score_3 > score_2
  AND score_2 > score_1
ORDER BY (score_3 - score_1) DESC;
```

### B. Cumulative Clicks & 7-Day Rolling Averages (`queries/05_window_functions.sql`)
Tracks the cumulative engagement curve and smooths out short-term spikes using a rolling 7-day average window frame.
```sql
SELECT 
    id_student,
    code_module,
    code_presentation,
    date,
    sum_click,
    -- Cumulative running total of clicks
    SUM(sum_click) OVER(
        PARTITION BY id_student, code_module, code_presentation 
        ORDER BY date ASC
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_clicks,
    -- 7-Day moving average clicks
    ROUND(
        AVG(sum_click) OVER(
            PARTITION BY id_student, code_module, code_presentation 
            ORDER BY date ASC
            RANGE BETWEEN 6 PRECEDING AND CURRENT ROW
        ), 2
    ) AS rolling_7day_avg_clicks
FROM student_vle
ORDER BY id_student, date ASC
LIMIT 15;
```

### C. Recursive CTE: Sequential Prerequisite Pathway (`queries/06_ctes.sql`)
Builds a prerequisite dependency tree demonstrating how students transition through sequential tasks.
```sql
WITH RECURSIVE assessment_sequence AS (
    -- Anchor: Find the first assessment of each course presentation
    SELECT 
        code_module,
        code_presentation,
        id_assessment,
        assessment_type,
        date AS deadline_day,
        1 AS step_order,
        CAST(id_assessment AS VARCHAR(250)) AS assessment_path
    FROM assessments a1
    WHERE date = (
        SELECT MIN(date) 
        FROM assessments a2 
        WHERE a1.code_module = a2.code_module AND a1.code_presentation = a2.code_presentation
    )
    
    UNION ALL
    
    -- Recursive: Join with next assessments in chronological order
    SELECT 
        a.code_module,
        a.code_presentation,
        a.id_assessment,
        a.assessment_type,
        a.date,
        s.step_order + 1,
        CAST(s.assessment_path || ' -> ' || a.id_assessment AS VARCHAR(250))
    FROM assessments a
    JOIN assessment_sequence s ON a.code_module = s.code_module 
        AND a.code_presentation = s.code_presentation
        AND a.date > s.deadline_day
    WHERE a.date = (
        SELECT MIN(date) 
        FROM assessments a3 
        WHERE a3.code_module = s.code_module AND a3.code_presentation = s.code_presentation
          AND a3.date > s.deadline_day
    )
)
SELECT 
    code_module,
    code_presentation,
    step_order,
    id_assessment,
    assessment_type,
    deadline_day,
    assessment_path
FROM assessment_sequence
ORDER BY code_module, code_presentation, step_order;
```

### D. Semi-Join Optimizations & Query Plan Analysis (`queries/07_performance.sql`)
Comparing execution paths between nested scans and index bitmap scans on the 8.4M row clickstream table.
```sql
-- Query Plan Inspection on Index search vs Full Table Scan
EXPLAIN
SELECT 
    id_student,
    SUM(sum_click) AS total_clicks
FROM student_vle
WHERE code_module = 'BBB' AND code_presentation = '2013J'
GROUP BY id_student;

-- Semi-Join optimization using EXISTS (bypassing temporary hash joins)
EXPLAIN
SELECT s.id_student, s.gender, s.region, s.highest_education
FROM students s
WHERE EXISTS (
    SELECT 1 
    FROM student_assessments sa 
    WHERE sa.id_student = s.id_student
      AND sa.id_assessment = 1752 
      AND sa.score > 90
);
```
