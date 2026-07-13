-- ============================================================================
-- EduMetrics SQL Analytics Platform - 04_business_questions.sql
-- ============================================================================
-- SQL Skills Demonstrated: Multi-table joins, subqueries, grouping, mathematical 
-- calculations, and materialized view queries.
-- Target: Direct business answers regarding student engagement and outcomes.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Q26: Which course has the highest dropout rate?
-- Business Explanation: Identifies which course presents the greatest barrier 
-- to student completion, signaling potential structural issues in content.
-- ----------------------------------------------------------------------------
SELECT 
    code_module,
    code_presentation,
    total_enrolled_students,
    total_withdrawn_students,
    dropout_rate_pct
FROM v_course_performance_summary
ORDER BY dropout_rate_pct DESC
LIMIT 5;


-- ----------------------------------------------------------------------------
-- Q27: Which specific active students are currently at "High Risk"?
-- Business Explanation: Identifies active (non-withdrawn) students with low
-- grades and low engagement to feed into an advisor's daily outreach dashboard.
-- ----------------------------------------------------------------------------
SELECT 
    rp.code_module,
    rp.code_presentation,
    rp.id_student,
    rp.average_score,
    rp.total_clicks,
    rp.assessments_failed,
    d.region,
    d.highest_education
FROM mv_student_risk_profile rp
JOIN v_student_demographics d ON rp.id_student = d.id_student 
    AND rp.code_module = d.code_module 
    AND rp.code_presentation = d.code_presentation
WHERE rp.risk_tier = 'High Risk'
  AND d.final_result != 'Withdrawn'
ORDER BY rp.average_score ASC, rp.total_clicks ASC
LIMIT 15;


-- ----------------------------------------------------------------------------
-- Q28: Regional student performance ranking.
-- Business Explanation: Determines if specific geographical regions suffer 
-- from poorer connectivity, lower engagement, or lower pass rates.
-- ----------------------------------------------------------------------------
SELECT 
    d.region,
    COUNT(d.id_student) AS total_enrollments,
    ROUND(AVG(d.studied_credits), 1) AS avg_credits,
    ROUND(AVG(rp.average_score), 2) AS avg_assessment_score,
    ROUND(AVG(rp.total_clicks), 0) AS avg_vle_clicks,
    ROUND(
        (SUM(CASE WHEN d.final_result IN ('Pass', 'Distinction') THEN 1 ELSE 0 END) * 100.0) / COUNT(d.id_student), 
        2
    ) AS pass_rate_pct
FROM v_student_demographics d
LEFT JOIN mv_student_risk_profile rp ON d.id_student = rp.id_student 
    AND d.code_module = rp.code_module 
    AND d.code_presentation = rp.code_presentation
GROUP BY d.region
ORDER BY pass_rate_pct DESC;


-- ----------------------------------------------------------------------------
-- Q29: Rank the top 10 performing courses by distinction rate.
-- Business Explanation: Highlights "flagship" courses that produce high academic
-- achievers, which can be analyzed for pedagogy best practices.
-- ----------------------------------------------------------------------------
SELECT 
    code_module,
    code_presentation,
    total_enrolled_students,
    distinction_rate_pct
FROM v_course_performance_summary
ORDER BY distinction_rate_pct DESC
LIMIT 10;


-- ----------------------------------------------------------------------------
-- Q30: Identify the bottom 5 course presentations with the lowest average score.
-- Business Explanation: Flags classes with unexpectedly low average grades,
-- highlighting assessments that might have been graded too harshly.
-- ----------------------------------------------------------------------------
SELECT 
    a.code_module,
    a.code_presentation,
    COUNT(DISTINCT sa.id_student) AS student_count,
    ROUND(AVG(sa.score), 2) AS avg_assessment_score
FROM assessments a
JOIN student_assessments sa ON a.id_assessment = sa.id_assessment
GROUP BY a.code_module, a.code_presentation
ORDER BY avg_assessment_score ASC
LIMIT 5;


-- ----------------------------------------------------------------------------
-- Q31: Assessment difficulty ranking (lowest average score).
-- Business Explanation: Isolates specific assessments with the lowest average score, 
-- indicating potential bottlenecks in student understanding or poorly phrased prompts.
-- ----------------------------------------------------------------------------
SELECT 
    a.id_assessment,
    a.code_module,
    a.code_presentation,
    a.assessment_type,
    a.weight,
    COUNT(sa.id_student) AS submissions,
    ROUND(AVG(sa.score), 2) AS average_score
FROM assessments a
JOIN student_assessments sa ON a.id_assessment = sa.id_assessment
GROUP BY a.id_assessment, a.code_module, a.code_presentation, a.assessment_type, a.weight
ORDER BY average_score ASC
LIMIT 10;


-- ----------------------------------------------------------------------------
-- Q32: What is the average student click count on VLE resources prior to their first assessment?
-- Business Explanation: Measures if early course engagement (clicking resources 
-- before the first assessment deadline) correlates with higher grades.
-- ----------------------------------------------------------------------------
WITH first_assessment_date AS (
    -- Find the earliest assessment date for each course presentation
    SELECT 
        code_module, 
        code_presentation, 
        MIN(date) AS first_deadline
    FROM assessments
    WHERE assessment_type = 'TMA' -- Focus on major tutor assessments
    GROUP BY code_module, code_presentation
),
clicks_before_first_deadline AS (
    -- Aggregate clicks for each student before the cohort's first deadline
    SELECT 
        sv.id_student, 
        sv.code_module, 
        sv.code_presentation,
        SUM(sv.sum_click) as early_clicks
    FROM student_vle sv
    JOIN first_assessment_date fad ON sv.code_module = fad.code_module 
        AND sv.code_presentation = fad.code_presentation
    WHERE sv.date < fad.first_deadline
    GROUP BY sv.id_student, sv.code_module, sv.code_presentation
)
SELECT 
    r.final_result,
    COUNT(cbf.id_student) AS student_count,
    ROUND(AVG(cbf.early_clicks), 1) AS avg_early_clicks
FROM student_registrations r
JOIN clicks_before_first_deadline cbf ON r.id_student = cbf.id_student 
    AND r.code_module = cbf.code_module 
    AND r.code_presentation = cbf.code_presentation
GROUP BY r.final_result
ORDER BY avg_early_clicks DESC;


-- ----------------------------------------------------------------------------
-- Q33: Identify "improving students" whose assessment scores increased 
-- between their 1st, 2nd, and 3rd assessments.
-- Business Explanation: Highlights students showing a positive learning curve
-- who may have struggled initially but adapted to the course requirements.
-- ----------------------------------------------------------------------------
WITH student_chronological_scores AS (
    SELECT 
        sa.id_student,
        a.code_module,
        a.code_presentation,
        sa.score,
        ROW_NUMBER() OVER(PARTITION BY sa.id_student, a.code_module, a.code_presentation ORDER BY a.date ASC) AS assignment_num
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
ORDER BY (score_3 - score_1) DESC
LIMIT 10;


-- ----------------------------------------------------------------------------
-- Q34: Identify "disengaged students" whose weekly click count dropped 
-- by more than 50% from the first half of the course to the second half.
-- Business Explanation: Predicts mid-course withdrawals. If clicks drop off 
-- drastically, the student is likely disengaging and needs prompt advisor contact.
-- ----------------------------------------------------------------------------
WITH course_halfways AS (
    -- Calculate midpoint length for each course presentation
    SELECT 
        code_module, 
        code_presentation,
        (module_presentation_length / 2) AS midpoint
    FROM courses
),
student_halfway_clicks AS (
    SELECT 
        sv.id_student,
        sv.code_module,
        sv.code_presentation,
        SUM(CASE WHEN sv.date <= ch.midpoint THEN sv.sum_click ELSE 0 END) AS clicks_first_half,
        SUM(CASE WHEN sv.date > ch.midpoint THEN sv.sum_click ELSE 0 END) AS clicks_second_half
    FROM student_vle sv
    JOIN course_halfways ch ON sv.code_module = ch.code_module AND sv.code_presentation = ch.code_presentation
    GROUP BY sv.id_student, sv.code_module, sv.code_presentation
)
SELECT 
    shc.id_student,
    shc.code_module,
    shc.code_presentation,
    shc.clicks_first_half,
    shc.clicks_second_half,
    ROUND(((shc.clicks_first_half - shc.clicks_second_half) * 100.0) / NULLIF(shc.clicks_first_half, 0), 2) AS click_drop_pct
FROM student_halfway_clicks shc
JOIN student_registrations r ON shc.id_student = r.id_student 
    AND shc.code_module = r.code_module 
    AND shc.code_presentation = r.code_presentation
WHERE shc.clicks_first_half > 100 -- Ensure they were active in the first place
  AND shc.clicks_second_half < (shc.clicks_first_half * 0.50)
  AND r.final_result = 'Pass' -- Filter active students who still managed to pass, to study resilience, or active risk
LIMIT 10;


-- ----------------------------------------------------------------------------
-- Q35: Analyze retention by age group: does retention differ significantly?
-- Business Explanation: Evaluates whether older or younger cohorts require
-- different retention strategies or supportive communication schedules.
-- ----------------------------------------------------------------------------
SELECT 
    age_band,
    COUNT(*) AS total_enrollments,
    SUM(CASE WHEN final_result = 'Withdrawn' THEN 1 ELSE 0 END) AS dropouts,
    ROUND((SUM(CASE WHEN final_result = 'Withdrawn' THEN 1 ELSE 0 END) * 100.0) / COUNT(*), 2) AS dropout_rate_pct,
    ROUND(AVG(CASE WHEN final_result IN ('Pass', 'Distinction') THEN 100.0 ELSE 0.0 END), 2) AS pass_rate_pct
FROM student_registrations
GROUP BY age_band
ORDER BY age_band;


-- ----------------------------------------------------------------------------
-- Q36: Disability support analysis.
-- Business Explanation: Examines key performance metrics of students who
-- identified as disabled to audit the efficacy of accessibility programs.
-- ----------------------------------------------------------------------------
SELECT 
    d.disability,
    COUNT(d.id_student) AS student_count,
    ROUND(AVG(rp.average_score), 2) AS avg_assessment_score,
    ROUND(AVG(rp.total_clicks), 1) AS avg_vle_clicks,
    ROUND(AVG(d.num_of_prev_attempts), 3) AS avg_prev_attempts,
    ROUND(AVG(CASE WHEN d.final_result = 'Distinction' THEN 100.0 ELSE 0.0 END), 2) AS distinction_rate_pct,
    ROUND(AVG(CASE WHEN d.final_result IN ('Pass', 'Distinction') THEN 100.0 ELSE 0.0 END), 2) AS completion_rate_pct
FROM v_student_demographics d
LEFT JOIN mv_student_risk_profile rp ON d.id_student = rp.id_student 
    AND d.code_module = rp.code_module 
    AND d.code_presentation = rp.code_presentation
GROUP BY d.disability;


-- ----------------------------------------------------------------------------
-- Q37: Average study duration for students who withdrew.
-- Business Explanation: Measures how deep into the course term students tend
-- to survive before officially withdrawing, showing key dropping thresholds.
-- ----------------------------------------------------------------------------
SELECT 
    code_module,
    code_presentation,
    COUNT(id_student) AS withdrawn_count,
    -- Positive registration offsets happen, unregistration represents course offset.
    -- The difference is the actual number of days the student was active.
    ROUND(AVG(date_unregistration - COALESCE(date_registration, 0)), 1) AS average_days_active_before_dropout,
    MIN(date_unregistration - COALESCE(date_registration, 0)) AS min_days_active,
    MAX(date_unregistration - COALESCE(date_registration, 0)) AS max_days_active
FROM student_registrations
WHERE date_unregistration IS NOT NULL
GROUP BY code_module, code_presentation
ORDER BY average_days_active_before_dropout DESC;
