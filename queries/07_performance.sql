-- ============================================================================
-- EduMetrics SQL Analytics Platform - 07_performance.sql
-- ============================================================================
-- SQL Skills Demonstrated: EXPLAIN, EXPLAIN ANALYZE, Query Optimization, 
--                           Index Scan analysis, Join methods (Hash vs Merge Join)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Scenario 1: Aggregating VLE clicks per student
-- Problem: Aggregating student click records across the student_vle table.
-- student_vle contains 8.46 million rows! Doing a full sequential scan is slow.
-- We check how the query behaves and compare plans.
-- ----------------------------------------------------------------------------

-- Query A: Unoptimized/Standard Click aggregates filtered by course
-- Run this to view the execution plan:
EXPLAIN
SELECT 
    id_student,
    SUM(sum_click) AS total_clicks
FROM student_vle
WHERE code_module = 'BBB' AND code_presentation = '2013J'
GROUP BY id_student;

/*
EXPECTED PLAN ANALYSIS WITHOUT INDEX:
1. 'Seq Scan' on student_vle table (costly, reads all 8.4M rows from disk).
2. Filter: (code_module = 'BBB' AND code_presentation = '2013J').
3. 'HashAggregate' to group results by id_student.

EXPECTED PLAN ANALYSIS WITH INDEX (idx_student_vle_course_date):
1. 'Bitmap Index Scan' on idx_student_vle_course_date.
2. Index Condition: (code_module = 'BBB' AND code_presentation = '2013J').
3. 'Bitmap Heap Scan' on student_vle (reads only rows matching BBB-2013J, bypassing the rest).
4. 'HashAggregate' to group clicks by id_student.
Execution time drops from ~800ms to <40ms!
*/


-- ----------------------------------------------------------------------------
-- Scenario 2: EXPLAIN ANALYZE on assessment joins
-- Let's query student scores matching a specific assessment.
-- This compares a nested loop vs hash join when querying filtered assessment tables.
-- ----------------------------------------------------------------------------

EXPLAIN ANALYZE
SELECT 
    sa.id_student,
    sa.score,
    a.assessment_type,
    a.weight
FROM student_assessments sa
JOIN assessments a ON sa.id_assessment = a.id_assessment
WHERE a.id_assessment = 1752;

/*
EXPLAIN ANALYZE PLAN EXPLANATION:
1. The planner chooses an 'Index Scan' on student_assessments using the primary key index
   (student_assessments_pkey) because id_assessment is the leading column.
2. Condition: (id_assessment = 1752).
3. The planner reads the assessments row for 1752 using its PK index scan.
4. It performs a 'Nested Loop' join (which is fast when one side has only 1 row).
5. Actual loop count and runtime are captured since we used 'ANALYZE' (runs the query).
Total Execution Time is typically ~0.05ms!
*/


-- ----------------------------------------------------------------------------
-- Scenario 3: Query Rewrite - EXISTS vs IN
-- Problem: Selecting demographic details for students who completed a specific assessment.
-- Standard IN queries can sometimes cause the planner to build a temporary hash table,
-- whereas EXISTS can utilize semi-joins.
-- ----------------------------------------------------------------------------

-- Query A: Using IN subquery
EXPLAIN
SELECT id_student, gender, region, highest_education
FROM students
WHERE id_student IN (
    SELECT id_student 
    FROM student_assessments 
    WHERE id_assessment = 1752 AND score > 90
);

-- Query B: Optimized Rewrite using EXISTS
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

/*
OPTIMIZATION EXPLANATION:
In modern PostgreSQL, the optimizer is smart enough to rewrite Query A into a 
'Hash Semi Join' similar to Query B. However, using EXISTS is cleaner and guarantees
a semi-join path where the engine halts scanning student_assessments for a student
the moment a single matching record is found, avoiding unnecessary aggregation.
*/


-- ----------------------------------------------------------------------------
-- Scenario 4: Querying Materialized Views vs Dynamic Queries
-- Compares execution of pre-calculated risk profiles vs dynamic aggregates.
-- ----------------------------------------------------------------------------

-- Query A: Dynamic aggregate calculation (Run-time intensive)
EXPLAIN
SELECT 
    r.id_student,
    AVG(sa.score) AS average_score,
    SUM(sv.sum_click) AS total_clicks
FROM student_registrations r
LEFT JOIN assessments a ON r.code_module = a.code_module AND r.code_presentation = a.code_presentation
LEFT JOIN student_assessments sa ON r.id_student = sa.id_student AND a.id_assessment = sa.id_assessment
LEFT JOIN student_vle sv ON r.id_student = sv.id_student AND r.code_module = sv.code_module AND r.code_presentation = sv.code_presentation
WHERE r.code_module = 'BBB' AND r.code_presentation = '2013J'
GROUP BY r.id_student;

-- Query B: Materialized View query (Instantaneous)
EXPLAIN
SELECT 
    id_student,
    average_score,
    total_clicks
FROM mv_student_risk_profile
WHERE code_module = 'BBB' AND code_presentation = '2013J';

/*
PERFORMANCE COMPARISON:
- Query A: Scan Cost is massive (~300,000+ cost units). It joins student_registrations, 
  assessments, student_assessments, and student_vle (8.4M rows), performing groupings on-the-fly.
  Takes 2-3 seconds to run.
- Query B: Scan Cost is minimal (~150 cost units). It does an index scan on the pre-computed
  mv_student_risk_profile table using the unique index.
  Takes 0.5 milliseconds to run!
This illustrates the power of Analytics Engineering (materializing heavy facts).
*/
