-- ============================================================================
-- EduMetrics SQL Analytics Platform - 02_intermediate.sql
-- ============================================================================
-- SQL Skills Demonstrated: INNER JOIN, LEFT JOIN, FULL JOIN, HAVING, CASE, COALESCE
-- Target: Relational analysis of grades, enrollment outcomes, and demographics
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Q9: What is the average number of credits studied per student by region?
-- Business Explanation: Understands if regional registration requirements or
-- student profiles drive heavier course loads.
-- ----------------------------------------------------------------------------
SELECT 
    s.region, 
    ROUND(AVG(r.studied_credits), 2) AS avg_credits_studied,
    MIN(r.studied_credits) AS min_credits,
    MAX(r.studied_credits) AS max_credits
FROM students s
JOIN student_registrations r ON s.id_student = r.id_student
GROUP BY s.region
ORDER BY avg_credits_studied DESC;


-- ----------------------------------------------------------------------------
-- Q10: How many students withdrew from courses before they started vs after?
-- Business Explanation: Early dropouts (before day 0) represent friction during
-- onboarding. Late dropouts (day 0+) represent academic or personal difficulties.
-- ----------------------------------------------------------------------------
SELECT 
    code_module,
    code_presentation,
    SUM(CASE WHEN date_unregistration < 0 THEN 1 ELSE 0 END) AS withdrawn_before_start,
    SUM(CASE WHEN date_unregistration >= 0 THEN 1 ELSE 0 END) AS withdrawn_after_start,
    COUNT(date_unregistration) AS total_withdrawals
FROM student_registrations
WHERE date_unregistration IS NOT NULL
GROUP BY code_module, code_presentation
ORDER BY total_withdrawals DESC;


-- ----------------------------------------------------------------------------
-- Q11: What is the average assessment score for each type of assessment?
-- Business Explanation: Measures performance across TMAs (Tutor Marked), CMAs
-- (Computer Marked), and Exams to assess difficulty and feedback loops.
-- ----------------------------------------------------------------------------
SELECT 
    a.assessment_type,
    COUNT(sa.id_student) AS total_submissions,
    ROUND(AVG(sa.score), 2) AS average_score,
    ROUND(AVG(COALESCE(sa.score, 0)), 2) AS average_score_coalesced -- Treats missing scores as zero
FROM assessments a
JOIN student_assessments sa ON a.id_assessment = sa.id_assessment
GROUP BY a.assessment_type
ORDER BY average_score DESC;


-- ----------------------------------------------------------------------------
-- Q12: Which course presentations had the highest dropout rates?
-- Business Explanation: Identifies cohorts or terms that experienced severe attrition
-- to trigger retrospective course revisions. Shows LEFT JOIN on registration dates.
-- ----------------------------------------------------------------------------
SELECT 
    c.code_module,
    c.code_presentation,
    COUNT(r.id_student) AS initial_enrolled,
    COUNT(r.date_unregistration) AS total_withdrawn,
    ROUND((COUNT(r.date_unregistration) * 100.0) / COUNT(r.id_student), 2) AS dropout_rate_pct
FROM courses c
LEFT JOIN student_registrations r ON c.code_module = r.code_module AND c.code_presentation = r.code_presentation
GROUP BY c.code_module, c.code_presentation
ORDER BY dropout_rate_pct DESC;


-- ----------------------------------------------------------------------------
-- Q13: What is the pass rate by student gender?
-- Business Explanation: Compares academic performance (excluding withdrawals)
-- between male and female students to monitor equity.
-- ----------------------------------------------------------------------------
SELECT 
    s.gender,
    COUNT(r.id_student) AS total_active_enrolled,
    SUM(CASE WHEN r.final_result IN ('Pass', 'Distinction') THEN 1 ELSE 0 END) AS total_passed,
    ROUND(
        (SUM(CASE WHEN r.final_result IN ('Pass', 'Distinction') THEN 1 ELSE 0 END) * 100.0) / COUNT(r.id_student), 
        2
    ) AS pass_rate_pct
FROM students s
JOIN student_registrations r ON s.id_student = r.id_student
WHERE r.final_result != 'Withdrawn'
GROUP BY s.gender;


-- ----------------------------------------------------------------------------
-- Q14: How does the presence of a disability affect a student's final result?
-- Business Explanation: Evaluates if students with disabilities receive adequate
-- accommodations or face higher failure/withdrawal rates.
-- ----------------------------------------------------------------------------
SELECT 
    s.disability,
    COUNT(r.id_student) AS total_enrollments,
    ROUND(AVG(CASE WHEN r.final_result = 'Distinction' THEN 100.0 ELSE 0.0 END), 2) AS distinction_rate_pct,
    ROUND(AVG(CASE WHEN r.final_result = 'Pass' THEN 100.0 ELSE 0.0 END), 2) AS pass_rate_pct,
    ROUND(AVG(CASE WHEN r.final_result = 'Fail' THEN 100.0 ELSE 0.0 END), 2) AS fail_rate_pct,
    ROUND(AVG(CASE WHEN r.final_result = 'Withdrawn' THEN 100.0 ELSE 0.0 END), 2) AS withdrawal_rate_pct
FROM students s
JOIN student_registrations r ON s.id_student = r.id_student
GROUP BY s.disability;


-- ----------------------------------------------------------------------------
-- Q15: What is the average number of previous attempts by student final result?
-- Business Explanation: Measures if students repeating a course are more likely to 
-- withdraw or fail again, identifying repetition risk.
-- ----------------------------------------------------------------------------
SELECT 
    final_result,
    COUNT(*) AS student_count,
    ROUND(AVG(num_of_prev_attempts), 3) AS avg_previous_attempts,
    MAX(num_of_prev_attempts) AS max_previous_attempts
FROM student_registrations
GROUP BY final_result
ORDER BY avg_previous_attempts DESC;


-- ----------------------------------------------------------------------------
-- Q16: Show courses where the average assessment score is above 75.
-- Business Explanation: Demonstrates HAVING filter to flag high-performing
-- course-presentations.
-- ----------------------------------------------------------------------------
SELECT 
    a.code_module,
    a.code_presentation,
    COUNT(DISTINCT sa.id_student) AS participating_students,
    ROUND(AVG(sa.score), 2) AS avg_assessment_score
FROM assessments a
JOIN student_assessments sa ON a.id_assessment = sa.id_assessment
GROUP BY a.code_module, a.code_presentation
HAVING AVG(sa.score) > 75.0
ORDER BY avg_assessment_score DESC;


-- ----------------------------------------------------------------------------
-- Q17: List the distinct activity types in VLE and the count of items of each type.
-- Business Explanation: Understands the distribution of different content types
-- (folders, quizzes, subpages) in the VLE curriculum structure.
-- ----------------------------------------------------------------------------
SELECT 
    activity_type, 
    COUNT(*) AS material_count
FROM vle
GROUP BY activity_type
ORDER BY material_count DESC;
