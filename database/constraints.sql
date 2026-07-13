-- ============================================================================
-- EduMetrics SQL Analytics Platform - Constraints (PostgreSQL)
-- ============================================================================
-- Enforces business domain integrity rules across all tables.
-- ============================================================================

-- 1. Courses Constraints
ALTER TABLE courses
    ADD CONSTRAINT chk_module_presentation_length CHECK (module_presentation_length > 0);

-- 2. Students Constraints
ALTER TABLE students
    ADD CONSTRAINT chk_students_gender CHECK (gender IN ('M', 'F')),
    ADD CONSTRAINT chk_students_disability CHECK (disability IN ('Y', 'N'));

-- 3. Student Registrations Constraints
ALTER TABLE student_registrations
    ADD CONSTRAINT chk_num_of_prev_attempts CHECK (num_of_prev_attempts >= 0),
    ADD CONSTRAINT chk_studied_credits CHECK (studied_credits > 0),
    ADD CONSTRAINT chk_age_band CHECK (age_band IN ('0-35', '35-55', '55<=')),
    ADD CONSTRAINT chk_final_result CHECK (final_result IN ('Pass', 'Fail', 'Withdrawn', 'Distinction')),
    ADD CONSTRAINT chk_unregistration_after_registration CHECK (
        date_unregistration IS NULL OR 
        date_registration IS NULL OR 
        date_unregistration >= date_registration
    );

-- 4. Assessments Constraints
ALTER TABLE assessments
    ADD CONSTRAINT chk_assessment_type CHECK (assessment_type IN ('TMA', 'CMA', 'Exam')),
    ADD CONSTRAINT chk_assessment_weight CHECK (weight >= 0.00 AND weight <= 300.00);

-- 5. Student Assessments Constraints
ALTER TABLE student_assessments
    ADD CONSTRAINT chk_student_score CHECK (score IS NULL OR (score >= 0 AND score <= 100));

-- 6. Student VLE Constraints
ALTER TABLE student_vle
    ADD CONSTRAINT chk_sum_click CHECK (sum_click > 0);
