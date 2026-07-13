-- ============================================================================
-- EduMetrics SQL Analytics Platform - Database Views (PostgreSQL)
-- ============================================================================
-- This file defines views and materialized views that serve as a clean,
-- dashboard-ready semantic layer for reporting tools like Power BI.
-- ============================================================================

-- 1. Student Enrollment & Demographics View
-- Flattens student demographics with their specific course registration outcomes.
CREATE OR REPLACE VIEW v_student_demographics AS
SELECT 
    r.code_module,
    r.code_presentation,
    r.id_student,
    s.gender,
    s.region,
    s.highest_education,
    s.imd_band,
    r.age_band,
    s.disability,
    r.num_of_prev_attempts,
    r.studied_credits,
    r.final_result,
    r.date_registration,
    r.date_unregistration,
    CASE 
        WHEN r.date_unregistration IS NOT NULL THEN 'Withdrawn'
        WHEN r.final_result = 'Fail' THEN 'Failed'
        WHEN r.final_result = 'Pass' THEN 'Passed'
        WHEN r.final_result = 'Distinction' THEN 'Distinction'
        ELSE 'Active'
    END AS enrollment_status
FROM student_registrations r
JOIN students s ON r.id_student = s.id_student;

-- 2. Student Assessment Details View
-- Provides student grades mapped to assessment details, including date offsets
-- and a flag for late submissions.
CREATE OR REPLACE VIEW v_student_assessments_detail AS
SELECT 
    sa.id_student,
    a.code_module,
    a.code_presentation,
    a.id_assessment,
    a.assessment_type,
    a.date AS deadline_day,
    sa.date_submitted,
    (sa.date_submitted - COALESCE(a.date, 0)) AS submission_delay_days,
    CASE 
        WHEN a.date IS NOT NULL AND sa.date_submitted > a.date THEN TRUE
        ELSE FALSE
    END AS is_late_submission,
    sa.is_banked,
    sa.score,
    a.weight,
    -- Weighted score contributions (weighted score = score * weight / 100)
    -- This handles cases where assessments carry a relative weight.
    ROUND((COALESCE(sa.score, 0) * a.weight) / 100.0, 2) AS weighted_score_contrib
FROM student_assessments sa
JOIN assessments a ON sa.id_assessment = a.id_assessment;

-- 3. Daily VLE Engagement View
-- Flattens activity logs, linking them to VLE activity metadata for engagement dashboards.
CREATE OR REPLACE VIEW v_student_daily_engagement AS
SELECT 
    sv.code_module,
    sv.code_presentation,
    sv.id_student,
    sv.id_site,
    v.activity_type,
    sv.date AS active_day,
    sv.sum_click AS total_clicks
FROM student_vle sv
JOIN vle v ON sv.id_site = v.id_site;

-- 4. Course Enrollment and Performance Summary View
-- Computes aggregate cohort metrics at the course presentation level.
CREATE OR REPLACE VIEW v_course_performance_summary AS
SELECT 
    c.code_module,
    c.code_presentation,
    c.module_presentation_length,
    COUNT(r.id_student) AS total_enrolled_students,
    SUM(CASE WHEN r.date_unregistration IS NOT NULL THEN 1 ELSE 0 END) AS total_withdrawn_students,
    ROUND(
        (SUM(CASE WHEN r.date_unregistration IS NOT NULL THEN 1 ELSE 0 END) * 100.0) / COUNT(r.id_student), 2
    ) AS dropout_rate_pct,
    ROUND(
        AVG(CASE WHEN r.final_result IN ('Pass', 'Distinction') THEN 100.0 ELSE 0.0 END), 2
    ) AS pass_rate_pct,
    ROUND(
        AVG(CASE WHEN r.final_result = 'Distinction' THEN 100.0 ELSE 0.0 END), 2
    ) AS distinction_rate_pct
FROM courses c
LEFT JOIN student_registrations r ON c.code_module = r.code_module AND c.code_presentation = r.code_presentation
GROUP BY c.code_module, c.code_presentation, c.module_presentation_length;

-- 5. Student Risk Scoring Materialized View
-- Analyzes assessment and engagement data to flag students needing intervention.
-- Materialized View is updated via cron/triggers because aggregating 8M+ click logs is resource-heavy.
CREATE MATERIALIZED VIEW mv_student_risk_profile AS
WITH student_aggregates AS (
    SELECT 
        r.code_module,
        r.code_presentation,
        r.id_student,
        r.final_result,
        -- Assessment scores
        AVG(sa.score) AS average_score,
        COUNT(sa.id_assessment) AS assessments_taken,
        SUM(CASE WHEN sa.score < 40 THEN 1 ELSE 0 END) AS assessments_failed,
        AVG(sa.date_submitted - COALESCE(a.date, 0)) AS average_submission_delay,
        -- VLE Clicks engagement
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
    -- Rule-based Risk Model Classification
    CASE 
        WHEN final_result = 'Withdrawn' THEN 'Withdrawn'
        -- High Risk: Failing average score (<50) or extremely low engagement with low scores
        WHEN (average_score < 40 OR (average_score < 50 AND total_clicks < 200)) THEN 'High Risk'
        -- Medium Risk: Borderline scores (40-60) or low VLE click count (<150 clicks)
        WHEN (average_score >= 40 AND average_score < 60) OR (total_clicks < 150 AND average_score < 70) THEN 'Medium Risk'
        -- Low Risk: Doing well
        ELSE 'Low Risk'
    END AS risk_tier
FROM student_aggregates;

-- Unique index required on Materialized View to support concurrent refresh operations
CREATE UNIQUE INDEX idx_mv_student_risk_profile_pk ON mv_student_risk_profile(code_module, code_presentation, id_student);
