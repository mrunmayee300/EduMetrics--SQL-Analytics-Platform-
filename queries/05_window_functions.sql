-- ============================================================================
-- EduMetrics SQL Analytics Platform - 05_window_functions.sql
-- ============================================================================
-- SQL Skills Demonstrated: SUM OVER, AVG OVER, RANK, DENSE_RANK, ROW_NUMBER, 
--                           LAG, LEAD, FIRST_VALUE, LAST_VALUE, NTILE, PERCENT_RANK
-- Target: Student activity trends, rank performance, and time-series analysis
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Q38: Calculate the running total of VLE clicks for each student over time.
-- Business Explanation: Tracks the cumulative engagement growth curve of individual 
-- students to visualize active participation acceleration.
-- ----------------------------------------------------------------------------
SELECT 
    id_student,
    code_module,
    code_presentation,
    date,
    sum_click,
    SUM(sum_click) OVER(
        PARTITION BY id_student, code_module, code_presentation 
        ORDER BY date ASC
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_clicks
FROM student_vle
ORDER BY id_student, date ASC
LIMIT 15;


-- ----------------------------------------------------------------------------
-- Q39: Rank student assessment scores using RANK, DENSE_RANK, and ROW_NUMBER.
-- Business Explanation: Examines difference in ranking behaviors. Useful when
-- building leaderboard panels or determining top-performing percentiles.
-- ----------------------------------------------------------------------------
SELECT 
    id_assessment,
    id_student,
    score,
    ROW_NUMBER() OVER(PARTITION BY id_assessment ORDER BY score DESC) AS row_num,
    RANK() OVER(PARTITION BY id_assessment ORDER BY score DESC) AS rnk,
    DENSE_RANK() OVER(PARTITION BY id_assessment ORDER BY score DESC) AS dense_rnk
FROM student_assessments
WHERE id_assessment = 1752
ORDER BY score DESC
LIMIT 15;


-- ----------------------------------------------------------------------------
-- Q40: Calculate the rolling 7-day average of clicks for a student.
-- Business Explanation: Smooths out wild daily click variations (e.g. weekend
-- spikes or low weekdays) to monitor underlying engagement trends.
-- ----------------------------------------------------------------------------
SELECT 
    id_student,
    code_module,
    code_presentation,
    date,
    sum_click,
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


-- ----------------------------------------------------------------------------
-- Q41: Find the score of the student's next assessment and difference using LEAD.
-- Business Explanation: Compares sequential performance to identify downward 
-- trends immediately, helping trigger alerts if grades begin dropping.
-- ----------------------------------------------------------------------------
WITH ordered_student_grades AS (
    SELECT 
        sa.id_student,
        a.code_module,
        a.code_presentation,
        a.id_assessment,
        a.date AS deadline_day,
        sa.score
    FROM student_assessments sa
    JOIN assessments a ON sa.id_assessment = a.id_assessment
)
SELECT 
    id_student,
    code_module,
    code_presentation,
    id_assessment,
    score AS current_score,
    LEAD(score) OVER(PARTITION BY id_student, code_module, code_presentation ORDER BY deadline_day ASC) AS next_score,
    (LEAD(score) OVER(PARTITION BY id_student, code_module, code_presentation ORDER BY deadline_day ASC) - score) AS score_difference
FROM ordered_student_grades
ORDER BY id_student, deadline_day ASC
LIMIT 15;


-- ----------------------------------------------------------------------------
-- Q42: Find the score of the student's previous assessment and difference using LAG.
-- Business Explanation: Allows assessment-by-assessment progress reviews. 
-- Useful for report cards showing "compared to last assignment, your grade changed by..."
-- ----------------------------------------------------------------------------
WITH ordered_student_grades AS (
    SELECT 
        sa.id_student,
        a.code_module,
        a.code_presentation,
        a.id_assessment,
        a.date AS deadline_day,
        sa.score
    FROM student_assessments sa
    JOIN assessments a ON sa.id_assessment = a.id_assessment
)
SELECT 
    id_student,
    code_module,
    code_presentation,
    id_assessment,
    score AS current_score,
    LAG(score) OVER(PARTITION BY id_student, code_module, code_presentation ORDER BY deadline_day ASC) AS prev_score,
    (score - LAG(score) OVER(PARTITION BY id_student, code_module, code_presentation ORDER BY deadline_day ASC)) AS score_difference
FROM ordered_student_grades
ORDER BY id_student, deadline_day ASC
LIMIT 15;


-- ----------------------------------------------------------------------------
-- Q43: Divide students into deciles (10 groups) based on total VLE clicks.
-- Business Explanation: Allows segmenting the student base into engagement 
-- percentiles (top 10% highly engaged, bottom 10% severely disengaged).
-- ----------------------------------------------------------------------------
WITH student_totals AS (
    SELECT 
        id_student,
        code_module,
        code_presentation,
        SUM(sum_click) AS total_clicks
    FROM student_vle
    GROUP BY id_student, code_module, code_presentation
)
SELECT 
    id_student,
    code_module,
    code_presentation,
    total_clicks,
    NTILE(10) OVER(ORDER BY total_clicks DESC) AS engagement_decile
FROM student_totals
ORDER BY total_clicks DESC
LIMIT 15;


-- ----------------------------------------------------------------------------
-- Q44: Find the first and last assessment scores of each student in a presentation.
-- Business Explanation: Evaluates how students start the course vs how they 
-- finish (on the final assessment or exam).
-- ----------------------------------------------------------------------------
WITH student_assessments_ordered AS (
    SELECT 
        sa.id_student,
        a.code_module,
        a.code_presentation,
        sa.score,
        a.date AS deadline_day
    FROM student_assessments sa
    JOIN assessments a ON sa.id_assessment = a.id_assessment
)
SELECT DISTINCT
    id_student,
    code_module,
    code_presentation,
    FIRST_VALUE(score) OVER(
        PARTITION BY id_student, code_module, code_presentation 
        ORDER BY deadline_day ASC 
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS first_assessment_score,
    LAST_VALUE(score) OVER(
        PARTITION BY id_student, code_module, code_presentation 
        ORDER BY deadline_day ASC 
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS last_assessment_score
FROM student_assessments_ordered
ORDER BY id_student
LIMIT 15;


-- ----------------------------------------------------------------------------
-- Q45: Calculate the percentile rank of student scores within each assessment.
-- Business Explanation: Grades are often curved or normalized. Percentile Rank 
-- shows a student's relative standing (e.g. 0.95 means they scored higher than 
-- 95% of peers).
-- ----------------------------------------------------------------------------
SELECT 
    id_assessment,
    id_student,
    score,
    ROUND(PERCENT_RANK() OVER(PARTITION BY id_assessment ORDER BY score ASC)::numeric, 4) AS score_percentile_rank
FROM student_assessments
WHERE id_assessment = 1752
ORDER BY score DESC
LIMIT 15;
