-- ============================================================================
-- EduMetrics SQL Analytics Platform - 03_advanced.sql
-- ============================================================================
-- SQL Skills Demonstrated: Subqueries, Correlated Subqueries, EXISTS, IN
-- Target: Student grade comparisons, cohort benchmarks, and outlier tracking
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Q18: Find the students who have scored higher than the average score of all 
-- students for that specific assessment (Correlated Subquery).
-- Business Explanation: Identifies students who are performing above average on 
-- each specific task, highlighting high flyers relative to their immediate peer group.
-- ----------------------------------------------------------------------------
SELECT 
    sa.id_student,
    sa.id_assessment,
    sa.score,
    ROUND(avg_sa.avg_score, 2) AS assessment_average
FROM student_assessments sa
JOIN (
    -- Pre-calculate average score per assessment to optimize join performance
    SELECT id_assessment, AVG(score) AS avg_score
    FROM student_assessments
    GROUP BY id_assessment
) avg_sa ON sa.id_assessment = avg_sa.id_assessment
WHERE sa.score > avg_sa.avg_score
ORDER BY sa.id_assessment, sa.score DESC
LIMIT 10; -- Limit results for illustration


-- ----------------------------------------------------------------------------
-- Q19: Identify students who have completed all assessments for their course presentation.
-- Business Explanation: Pinpoints highly diligent students who never missed a single 
-- deadline or requirement, which is a major driver of retention.
-- ----------------------------------------------------------------------------
SELECT 
    r.id_student,
    r.code_module,
    r.code_presentation,
    COUNT(sa.id_assessment) AS assessments_completed,
    (
        SELECT COUNT(*) 
        FROM assessments a 
        WHERE a.code_module = r.code_module 
          AND a.code_presentation = r.code_presentation
    ) AS total_assessments_required
FROM student_registrations r
JOIN student_assessments sa ON r.id_student = sa.id_student
JOIN assessments a ON sa.id_assessment = a.id_assessment 
    AND a.code_module = r.code_module 
    AND a.code_presentation = r.code_presentation
GROUP BY r.id_student, r.code_module, r.code_presentation
HAVING COUNT(sa.id_assessment) = (
    SELECT COUNT(*) 
    FROM assessments a 
    WHERE a.code_module = r.code_module 
      AND a.code_presentation = r.code_presentation
)
ORDER BY r.id_student
LIMIT 10;


-- ----------------------------------------------------------------------------
-- Q20: Find students who had more VLE interactions than the average VLE interactions 
-- for their specific cohort (Correlated Subquery).
-- Business Explanation: Highlights highly active self-studiers who exceed their 
-- cohort's baseline level of online interaction.
-- ----------------------------------------------------------------------------
SELECT 
    sv.id_student,
    sv.code_module,
    sv.code_presentation,
    SUM(sv.sum_click) AS student_total_clicks
FROM student_vle sv
GROUP BY sv.id_student, sv.code_module, sv.code_presentation
HAVING SUM(sv.sum_click) > (
    -- Correlated Subquery: average clicks for this specific course presentation cohort
    SELECT AVG(cohort_clicks)
    FROM (
        SELECT id_student, SUM(sum_click) AS cohort_clicks
        FROM student_vle inner_sv
        WHERE inner_sv.code_module = sv.code_module
          AND inner_sv.code_presentation = sv.code_presentation
        GROUP BY id_student
    ) sub
)
ORDER BY student_total_clicks DESC
LIMIT 10;


-- ----------------------------------------------------------------------------
-- Q21: List the courses where the average score of students with a disability 
-- is higher than the average score of students without a disability.
-- Business Explanation: Identifies courses where accessibility accommodations or
-- support systems are exceptionally effective.
-- ----------------------------------------------------------------------------
SELECT 
    a.code_module,
    a.code_presentation,
    ROUND(AVG(CASE WHEN s.disability = 'Y' THEN sa.score ELSE NULL END), 2) AS disabled_avg_score,
    ROUND(AVG(CASE WHEN s.disability = 'N' THEN sa.score ELSE NULL END), 2) AS non_disabled_avg_score
FROM student_assessments sa
JOIN assessments a ON sa.id_assessment = a.id_assessment
JOIN students s ON sa.id_student = s.id_student
GROUP BY a.code_module, a.code_presentation
HAVING AVG(CASE WHEN s.disability = 'Y' THEN sa.score ELSE NULL END) > 
       AVG(CASE WHEN s.disability = 'N' THEN sa.score ELSE NULL END)
ORDER BY a.code_module;


-- ----------------------------------------------------------------------------
-- Q22: Select the student who submitted their assessment earliest for each assessment.
-- Business Explanation: Identifies speed-runners/highly proactive students. Shows 
-- subquery using ROW_NUMBER() in a subquery block.
-- ----------------------------------------------------------------------------
SELECT id_assessment, id_student, date_submitted
FROM (
    SELECT 
        id_assessment,
        id_student,
        date_submitted,
        ROW_NUMBER() OVER(PARTITION BY id_assessment ORDER BY date_submitted ASC) as rn
    FROM student_assessments
) sub
WHERE rn = 1
ORDER BY id_assessment;


-- ----------------------------------------------------------------------------
-- Q23: Find courses with more assessments than the average number of assessments 
-- per course presentation.
-- Business Explanation: Helps academic departments balance course workloads. 
-- Highlights course presentations that may be over-assessing students.
-- ----------------------------------------------------------------------------
SELECT 
    code_module,
    code_presentation,
    COUNT(*) AS assessment_count
FROM assessments
GROUP BY code_module, code_presentation
HAVING COUNT(*) > (
    SELECT AVG(course_assessment_count)
    FROM (
        SELECT COUNT(*) AS course_assessment_count
        FROM assessments
        GROUP BY code_module, code_presentation
    ) sub
)
ORDER BY assessment_count DESC;


-- ----------------------------------------------------------------------------
-- Q24: What is the average score of students who withdrew, compared to those 
-- who remained registered?
-- Business Explanation: Verifies the hypothesis that students who drop out 
-- have lower grade performance prior to their withdrawal.
-- ----------------------------------------------------------------------------
SELECT 
    CASE WHEN r.date_unregistration IS NOT NULL THEN 'Withdrew' ELSE 'Remained' END AS status,
    COUNT(DISTINCT sa.id_student) AS student_count,
    ROUND(AVG(sa.score), 2) AS average_score,
    ROUND(AVG(sa.date_submitted - COALESCE(a.date, 0)), 1) AS average_delay
FROM student_registrations r
JOIN student_assessments sa ON r.id_student = sa.id_student
JOIN assessments a ON sa.id_assessment = a.id_assessment 
    AND a.code_module = r.code_module 
    AND a.code_presentation = r.code_presentation
GROUP BY CASE WHEN r.date_unregistration IS NOT NULL THEN 'Withdrew' ELSE 'Remained' END;


-- ----------------------------------------------------------------------------
-- Q25: List students registered in multiple courses who passed all of them.
-- Business Explanation: Identifies elite multi-taskers who took multiple modules 
-- in the same term or across terms and passed every single enrollment.
-- ----------------------------------------------------------------------------
SELECT 
    id_student,
    COUNT(*) AS total_registrations,
    ARRAY_TO_STRING(ARRAY_AGG(code_module || '-' || code_presentation), ', ') AS courses_taken
FROM student_registrations
GROUP BY id_student
HAVING COUNT(*) > 1 
   AND COUNT(*) = SUM(CASE WHEN final_result IN ('Pass', 'Distinction') THEN 1 ELSE 0 END)
ORDER BY total_registrations DESC, id_student
LIMIT 10;
