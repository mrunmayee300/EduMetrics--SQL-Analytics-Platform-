-- ============================================================================
-- EduMetrics SQL Analytics Platform - Schema Definition (PostgreSQL)
-- ============================================================================
-- Design Decision:
-- 1. Invariant Student Demographics are stored in the 'students' dimension table,
--    ensuring each student has a single unique record (1NF/2NF/3NF optimization).
-- 2. Student Registrations contain the composite key (code_module, code_presentation, id_student)
--    which uniquely identifies an enrollment instance. Transient demographics like 'age_band'
--    which can vary over time are kept here.
-- 3. Clicks in 'student_vle' are aggregated to the date grain during ETL to minimize storage.
-- ============================================================================

-- Drop tables in reverse dependency order
DROP TABLE IF EXISTS student_vle;
DROP TABLE IF EXISTS student_assessments;
DROP TABLE IF EXISTS student_registrations;
DROP TABLE IF EXISTS vle;
DROP TABLE IF EXISTS assessments;
DROP TABLE IF EXISTS students;
DROP TABLE IF EXISTS courses;

-- 1. Courses Dimension Table
CREATE TABLE courses (
    code_module VARCHAR(10) NOT NULL,
    code_presentation VARCHAR(10) NOT NULL,
    module_presentation_length INT NOT NULL,
    PRIMARY KEY (code_module, code_presentation)
);

-- 2. Students Invariant Demographics Dimension Table
CREATE TABLE students (
    id_student INT NOT NULL PRIMARY KEY,
    gender CHAR(1) NOT NULL,
    region VARCHAR(100) NOT NULL,
    highest_education VARCHAR(100) NOT NULL,
    imd_band VARCHAR(20), -- Nullable, since '?' in raw was mapped to NULL
    disability CHAR(1) NOT NULL
);

-- 3. Student Registrations / Enrollments Table
CREATE TABLE student_registrations (
    code_module VARCHAR(10) NOT NULL,
    code_presentation VARCHAR(10) NOT NULL,
    id_student INT NOT NULL,
    num_of_prev_attempts INT NOT NULL,
    studied_credits INT NOT NULL,
    age_band VARCHAR(20) NOT NULL,
    final_result VARCHAR(20) NOT NULL,
    date_registration INT, -- Nullable, day offset from presentation start
    date_unregistration INT, -- Nullable, day offset when student dropped
    PRIMARY KEY (code_module, code_presentation, id_student),
    FOREIGN KEY (code_module, code_presentation) REFERENCES courses(code_module, code_presentation) ON DELETE CASCADE,
    FOREIGN KEY (id_student) REFERENCES students(id_student) ON DELETE CASCADE
);

-- 4. Assessments Dimension Table
CREATE TABLE assessments (
    id_assessment INT NOT NULL PRIMARY KEY,
    code_module VARCHAR(10) NOT NULL,
    code_presentation VARCHAR(10) NOT NULL,
    assessment_type VARCHAR(10) NOT NULL,
    date INT, -- Nullable day offset of the deadline
    weight DECIMAL(5, 2) NOT NULL, -- Weight of assessment (0-100, exam/TMA weights)
    FOREIGN KEY (code_module, code_presentation) REFERENCES courses(code_module, code_presentation) ON DELETE CASCADE
);

-- 5. Student Assessments Fact Table (Bridge/Transaction Table)
CREATE TABLE student_assessments (
    id_assessment INT NOT NULL,
    id_student INT NOT NULL,
    date_submitted INT NOT NULL,
    is_banked BOOLEAN NOT NULL DEFAULT FALSE,
    score INT, -- Nullable, e.g., missing score is NULL
    PRIMARY KEY (id_assessment, id_student),
    FOREIGN KEY (id_assessment) REFERENCES assessments(id_assessment) ON DELETE CASCADE,
    FOREIGN KEY (id_student) REFERENCES students(id_student) ON DELETE CASCADE
);

-- 6. VLE (Virtual Learning Environment) Materials Dimension Table
CREATE TABLE vle (
    id_site INT NOT NULL PRIMARY KEY,
    code_module VARCHAR(10) NOT NULL,
    code_presentation VARCHAR(10) NOT NULL,
    activity_type VARCHAR(50) NOT NULL,
    week_from INT, -- Nullable, starting week of material usage
    week_to INT, -- Nullable, ending week of material usage
    FOREIGN KEY (code_module, code_presentation) REFERENCES courses(code_module, code_presentation) ON DELETE CASCADE
);

-- 7. Student VLE Interaction Fact Table
CREATE TABLE student_vle (
    code_module VARCHAR(10) NOT NULL,
    code_presentation VARCHAR(10) NOT NULL,
    id_student INT NOT NULL,
    id_site INT NOT NULL,
    date INT NOT NULL, -- Day offset of activity
    sum_click INT NOT NULL, -- Daily summed clicks
    PRIMARY KEY (id_student, id_site, date),
    FOREIGN KEY (id_site) REFERENCES vle(id_site) ON DELETE CASCADE,
    FOREIGN KEY (code_module, code_presentation, id_student) REFERENCES student_registrations(code_module, code_presentation, id_student) ON DELETE CASCADE
);
