-- ============================================================================
-- EduMetrics SQL Analytics Platform - 06_ctes.sql
-- ============================================================================
-- SQL Skills Demonstrated: Common Table Expressions (CTEs), Recursive CTEs,
--                           aggregation filters, cohort mapping.
-- Target: Cohort analysis, learning pathways, and drop-off funnel modeling.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Q46: Build a student completion funnel.
-- Business Explanation: Shows the conversion funnel stages: Registered -> 
-- Submitted First TMA -> Took Exam -> Passed/Distinction. Helps identify where 
-- students drop out in the learning journey.
-- ----------------------------------------------------------------------------
WITH cohort_registered AS (
    SELECT code_module, code_presentation, COUNT(*) AS registered
    FROM student_registrations
    GROUP BY code_module, code_presentation
),
cohort_submitted_tma AS (
    SELECT a.code_module, a.code_presentation, COUNT(DISTINCT sa.id_student) AS submitted_tma
    FROM student_assessments sa
    JOIN assessments a ON sa.id_assessment = a.id_assessment
    WHERE a.assessment_type = 'TMA'
    GROUP BY a.code_module, a.code_presentation
),
cohort_took_exam AS (
    SELECT a.code_module, a.code_presentation, COUNT(DISTINCT sa.id_student) AS took_exam
    FROM student_assessments sa
    JOIN assessments a ON sa.id_assessment = a.id_assessment
    WHERE a.assessment_type = 'Exam'
    GROUP BY a.code_module, a.code_presentation
),
cohort_completed AS (
    SELECT code_module, code_presentation, COUNT(*) AS completed
    FROM student_registrations
    WHERE final_result IN ('Pass', 'Distinction')
    GROUP BY code_module, code_presentation
)
SELECT 
    cr.code_module,
    cr.code_presentation,
    cr.registered AS stage_1_registered,
    COALESCE(cst.submitted_tma, 0) AS stage_2_submitted_tma,
    ROUND((COALESCE(cst.submitted_tma, 0) * 100.0) / cr.registered, 2) AS pct_tma_conversion,
    COALESCE(cte.took_exam, 0) AS stage_3_took_exam,
    ROUND((COALESCE(cte.took_exam, 0) * 100.0) / cr.registered, 2) AS pct_exam_conversion,
    COALESCE(cc.completed, 0) AS stage_4_passed_or_dist,
    ROUND((COALESCE(cc.completed, 0) * 100.0) / cr.registered, 2) AS final_completion_rate
FROM cohort_registered cr
LEFT JOIN cohort_submitted_tma cst ON cr.code_module = cst.code_module AND cr.code_presentation = cst.code_presentation
LEFT JOIN cohort_took_exam cte ON cr.code_module = cte.code_module AND cr.code_presentation = cte.code_presentation
LEFT JOIN cohort_completed cc ON cr.code_module = cc.code_module AND cr.code_presentation = cc.code_presentation
ORDER BY final_completion_rate DESC;


-- ----------------------------------------------------------------------------
-- Q47: Compare a student's VLE engagement tier against their final exam performance.
-- Business Explanation: Determines if a threshold level of engagement (e.g. High)
-- is a reliable leading indicator of exam success.
-- ----------------------------------------------------------------------------
WITH student_clicks AS (
    SELECT 
        id_student, code_module, code_presentation,
        SUM(sum_click) AS clicks
    FROM student_vle
    GROUP BY id_student, code_module, code_presentation
),
engagement_tiers AS (
    SELECT 
        id_student, code_module, code_presentation, clicks,
        CASE 
            WHEN clicks >= 1000 THEN '3. High Engagement (1000+ Clicks)'
            WHEN clicks >= 250 AND clicks < 1000 THEN '2. Medium Engagement (250-999 Clicks)'
            ELSE '1. Low Engagement (<250 Clicks)'
        END AS engagement_tier
    FROM student_clicks
),
student_exams AS (
    SELECT 
        sa.id_student, a.code_module, a.code_presentation, sa.score AS exam_score
    FROM student_assessments sa
    JOIN assessments a ON sa.id_assessment = a.id_assessment
    WHERE a.assessment_type = 'Exam'
)
SELECT 
    et.engagement_tier,
    COUNT(se.id_student) AS exam_takers,
    ROUND(AVG(se.exam_score), 2) AS average_exam_score,
    SUM(CASE WHEN se.exam_score >= 40 THEN 1 ELSE 0 END) AS exam_passes,
    ROUND(
        (SUM(CASE WHEN se.exam_score >= 40 THEN 1 ELSE 0 END) * 100.0) / COUNT(se.id_student), 
        2
    ) AS exam_pass_rate_pct
FROM engagement_tiers et
JOIN student_exams se ON et.id_student = se.id_student 
    AND et.code_module = se.code_module 
    AND et.code_presentation = se.code_presentation
GROUP BY et.engagement_tier
ORDER BY et.engagement_tier;


-- ----------------------------------------------------------------------------
-- Q48: Analyze weekly engagement patterns (aggregating clicks by ISO week).
-- Business Explanation: Tracks student activity by week number in the course
-- presentation to identify weeks of high stress or sudden drops in attendance.
-- ----------------------------------------------------------------------------
WITH weekly_clicks_raw AS (
    SELECT 
        code_module,
        code_presentation,
        -- Convert days offset into a course week number (0, 1, 2...)
        -- date / 7 gives the integer week index.
        (date / 7) AS course_week,
        sum_click
    FROM student_vle
    WHERE date >= 0 -- Focus only on days after course starts
),
weekly_aggregates AS (
    SELECT 
        code_module,
        code_presentation,
        course_week,
        SUM(sum_click) AS total_clicks,
        COUNT(DISTINCT course_week) OVER(PARTITION BY code_module, code_presentation) as total_weeks
    FROM weekly_clicks_raw
    GROUP BY code_module, code_presentation, course_week
)
SELECT 
    code_module,
    code_presentation,
    course_week,
    total_clicks,
    ROUND((total_clicks * 100.0) / SUM(total_clicks) OVER(PARTITION BY code_module, code_presentation), 2) AS pct_of_term_engagement
FROM weekly_aggregates
WHERE course_week BETWEEN 0 AND 25
ORDER BY code_module, code_presentation, course_week
LIMIT 30;


-- ----------------------------------------------------------------------------
-- Q49: Track student unregistration timings: group withdrawals by 30-day cohorts.
-- Business Explanation: Pinpoints exactly when students are most likely to 
-- drop out (e.g. month 1, month 2) so that outreach triggers can be set.
-- ----------------------------------------------------------------------------
WITH withdrawal_groups AS (
    SELECT 
        code_module,
        code_presentation,
        id_student,
        date_unregistration,
        CASE 
            WHEN date_unregistration < 0 THEN '0. Before Start'
            WHEN date_unregistration BETWEEN 0 AND 30 THEN '1. Month 1 (Day 0-30)'
            WHEN date_unregistration BETWEEN 31 AND 60 THEN '2. Month 2 (Day 31-60)'
            WHEN date_unregistration BETWEEN 61 AND 90 THEN '3. Month 3 (Day 61-90)'
            WHEN date_unregistration BETWEEN 91 AND 120 THEN '4. Month 4 (Day 91-120)'
            ELSE '5. Month 5+ (Day 121+)'
        END AS withdrawal_timing
    FROM student_registrations
    WHERE date_unregistration IS NOT NULL
)
SELECT 
    code_module,
    code_presentation,
    withdrawal_timing,
    COUNT(*) AS dropout_count,
    ROUND((COUNT(*) * 100.0) / SUM(COUNT(*)) OVER(PARTITION BY code_module, code_presentation), 2) AS pct_of_total_dropouts
FROM withdrawal_groups
GROUP BY code_module, code_presentation, withdrawal_timing
ORDER BY code_module, code_presentation, withdrawal_timing;


-- ----------------------------------------------------------------------------
-- Q50: Recursive CTE: Model a learning pathway/prerequisites flow.
-- Business Explanation: Demonstrates recursive logic to construct a hierarchy of 
-- assessment sequences. This maps out how a student progresses through a sequential
-- curriculum chain of assessments (TMA 1 -> TMA 2 -> TMA 3 -> Exam).
-- ----------------------------------------------------------------------------
WITH RECURSIVE assessment_sequence AS (
    -- Anchor member: Find the first assessment of each course presentation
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
    
    -- Recursive member: Join with assessments of the same presentation that happen next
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
        -- Next assessment is the one whose deadline is greater and close
        AND a.date > s.deadline_day
    WHERE a.date = (
        -- Subquery to ensure we only pull the immediate next assessment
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


-- ----------------------------------------------------------------------------
-- Q51: Determine the average delay days for assessments submitted late.
-- Business Explanation: Analyzes if late submitters miss deadlines by small margins
-- (1-2 days) or major intervals, informing grace period policies.
-- ----------------------------------------------------------------------------
WITH late_submissions AS (
    SELECT 
        code_module,
        code_presentation,
        assessment_type,
        submission_delay_days
    FROM v_student_assessments_detail
    WHERE is_late_submission = TRUE
)
SELECT 
    code_module,
    code_presentation,
    assessment_type,
    COUNT(*) AS late_submission_count,
    ROUND(AVG(submission_delay_days), 1) AS average_days_late
FROM late_submissions
GROUP BY code_module, code_presentation, assessment_type
ORDER BY average_days_late DESC;


-- ----------------------------------------------------------------------------
-- Q52: Identify students who withdrew but completed assessments beforehand.
-- Business Explanation: Represents a "partial completion" cohort. Students who
-- completed and scored well but withdrew might have had administrative or financial
-- issues rather than academic difficulty.
-- ----------------------------------------------------------------------------
WITH withdrawn_students AS (
    SELECT id_student, code_module, code_presentation, date_unregistration
    FROM student_registrations
    WHERE final_result = 'Withdrawn'
),
completed_assessments_before_withdraw AS (
    SELECT 
        ws.id_student,
        ws.code_module,
        ws.code_presentation,
        ws.date_unregistration,
        COUNT(sa.id_assessment) AS assessments_completed,
        ROUND(AVG(sa.score), 2) AS average_score_before_withdraw
    FROM withdrawn_students ws
    JOIN student_assessments sa ON ws.id_student = sa.id_student
    JOIN assessments a ON sa.id_assessment = a.id_assessment 
        AND a.code_module = ws.code_module 
        AND a.code_presentation = ws.code_presentation
    WHERE sa.date_submitted < ws.date_unregistration -- Assessment was done BEFORE unregistering
    GROUP BY ws.id_student, ws.code_module, ws.code_presentation, ws.date_unregistration
)
SELECT 
    code_module,
    code_presentation,
    id_student,
    date_unregistration AS unregistration_day,
    assessments_completed,
    average_score_before_withdraw
FROM completed_assessments_before_withdraw
WHERE assessments_completed >= 2
  AND average_score_before_withdraw >= 60.00
ORDER BY average_score_before_withdraw DESC, assessments_completed DESC
LIMIT 10;
Loop_Terminator: TRUE
