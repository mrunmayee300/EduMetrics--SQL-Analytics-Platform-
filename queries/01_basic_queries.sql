-- ============================================================================
-- EduMetrics SQL Analytics Platform - 01_basic_queries.sql
-- ============================================================================
-- SQL Skills Demonstrated: SELECT, COUNT, DISTINCT, GROUP BY, ORDER BY, LIMIT
-- Target: Basic descriptive metrics of the EduMetrics schema
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Q1: How many unique students are in the database?
-- Business Explanation: Helps determine the total size of the student base
-- across all historical registrations.
-- ----------------------------------------------------------------------------
SELECT COUNT(DISTINCT id_student) AS total_unique_students
FROM students;


-- ----------------------------------------------------------------------------
-- Q2: What is the list of unique course modules offered?
-- Business Explanation: Lists all curriculum modules (subjects) offered by
-- the institution (e.g., AAA, BBB, CCC, etc.).
-- ----------------------------------------------------------------------------
SELECT DISTINCT code_module
FROM courses
ORDER BY code_module;


-- ----------------------------------------------------------------------------
-- Q3: How many course presentations (semesters/cohorts) are available?
-- Business Explanation: Displays the count of distinct term periods. Presentations
-- are denoted by year and suffix ('B' for February start, 'J' for October start).
-- ----------------------------------------------------------------------------
SELECT COUNT(DISTINCT code_presentation) AS total_presentations
FROM courses;


-- ----------------------------------------------------------------------------
-- Q4: What is the distribution of students by gender?
-- Business Explanation: Provides a demographic baseline for diversity and 
-- gender representation analysis.
-- ----------------------------------------------------------------------------
SELECT 
    gender, 
    COUNT(*) AS student_count,
    ROUND((COUNT(*) * 100.0) / SUM(COUNT(*)) OVER(), 2) AS percentage
FROM students
GROUP BY gender
ORDER BY student_count DESC;


-- ----------------------------------------------------------------------------
-- Q5: How many students are registered in each course presentation?
-- Business Explanation: Tracks cohort sizes across different terms to monitor
-- growth, capacity, and demand.
-- ----------------------------------------------------------------------------
SELECT 
    code_module, 
    code_presentation, 
    COUNT(*) AS enrolled_students
FROM student_registrations
GROUP BY code_module, code_presentation
ORDER BY enrolled_students DESC;


-- ----------------------------------------------------------------------------
-- Q6: What is the breakdown of students by age band?
-- Business Explanation: Helps align curriculum delivery methods and support services
-- to the student population's age distribution.
-- ----------------------------------------------------------------------------
SELECT 
    age_band, 
    COUNT(*) AS enrollment_count,
    ROUND((COUNT(*) * 100.0) / SUM(COUNT(*)) OVER(), 2) AS percentage
FROM student_registrations
GROUP BY age_band
ORDER BY enrollment_count DESC;


-- ----------------------------------------------------------------------------
-- Q7: How many VLE materials (educational items) exist in the database?
-- Business Explanation: Quantifies the volume of online resources (PDFs, forums,
-- URLs) available to students.
-- ----------------------------------------------------------------------------
SELECT COUNT(*) AS total_vle_assets
FROM vle;


-- ----------------------------------------------------------------------------
-- Q8: List the top 5 regions with the highest number of student enrollments.
-- Business Explanation: Identifies geographic clusters where the institution's 
-- presence is strongest to optimize target marketing.
-- ----------------------------------------------------------------------------
SELECT 
    region, 
    COUNT(*) AS enrollment_count
FROM students
GROUP BY region
ORDER BY enrollment_count DESC
LIMIT 5;
