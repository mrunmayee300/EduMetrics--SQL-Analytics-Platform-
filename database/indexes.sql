-- ============================================================================
-- EduMetrics SQL Analytics Platform - Indexing Strategy (PostgreSQL)
-- ============================================================================
-- This file defines B-Tree, composite, and partial indexes designed to
-- optimize analytical queries, joins, and aggregations on large tables.
-- ============================================================================

-- 1. Foreign Key and Join Optimization Indexes
-- Multi-column PK on student_registrations is (code_module, code_presentation, id_student).
-- PostgreSQL does not automatically index the tail columns of a composite primary key.
-- Creating an index on id_student accelerates joins from student_registrations back to students.
CREATE INDEX idx_student_registrations_student ON student_registrations(id_student);

-- In assessments, the PK is id_assessment. We index the course FK to optimize
-- joins when grouping assessments by course module and presentation.
CREATE INDEX idx_assessments_course ON assessments(code_module, code_presentation);

-- Multi-column PK on student_assessments is (id_assessment, id_student).
-- Indexing the second column (id_student) accelerates joining student results back to demographics.
CREATE INDEX idx_student_assessments_student ON student_assessments(id_student);

-- In vle, PK is id_site. Indexing course FK ensures quick lookups for course-specific material listings.
CREATE INDEX idx_vle_course ON vle(code_module, code_presentation);

-- Multi-column PK on student_vle is (id_student, id_site, date).
-- Indexing id_site accelerates joining interaction logs back to VLE materials (vle).
CREATE INDEX idx_student_vle_site ON student_vle(id_site);

-- Indexing the date on student_vle is crucial for chronological aggregates,
-- weekly activity logs, and cohort analysis.
CREATE INDEX idx_student_vle_date ON student_vle(date);

-- 2. Composite Indexes for Analytics
-- Accelerates grouping of student engagement by course and date
CREATE INDEX idx_student_vle_course_date ON student_vle(code_module, code_presentation, date);

-- 3. Partial Indexes for Performance Optimization
-- In studentInfo, a common analytical query filters for withdrawn students or failures.
-- Creating partial indexes targets index scans only to records of interest, reducing index size.
CREATE INDEX idx_registrations_withdrawn 
    ON student_registrations(id_student) 
    WHERE final_result = 'Withdrawn';

-- In student_assessments, analytical reports often check low or failing marks (< 40)
CREATE INDEX idx_student_assessments_failing 
    ON student_assessments(id_assessment, score) 
    WHERE score < 40;
