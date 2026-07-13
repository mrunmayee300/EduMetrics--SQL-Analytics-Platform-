-- ============================================================================
-- EduMetrics SQL Analytics Platform - Data Load Script (PostgreSQL client)
-- ============================================================================
-- Run this script using the psql CLI:
-- psql -h localhost -U username -d edumetrics -f database/load_data.sql
-- ============================================================================

-- Enable timing
\timing on

-- Temporarily disable indexes/triggers for maximum loading speed
ALTER TABLE student_vle DISABLE TRIGGER ALL;
ALTER TABLE student_assessments DISABLE TRIGGER ALL;

RAISE NOTICE 'Loading courses...';
\copy courses FROM 'c:/Users/Mrunmayee/OneDrive/Pictures/Prolearn/database/cleaned_data/courses.csv' WITH CSV HEADER;

RAISE NOTICE 'Loading students...';
\copy students FROM 'c:/Users/Mrunmayee/OneDrive/Pictures/Prolearn/database/cleaned_data/students.csv' WITH CSV HEADER;

RAISE NOTICE 'Loading student_registrations...';
\copy student_registrations FROM 'c:/Users/Mrunmayee/OneDrive/Pictures/Prolearn/database/cleaned_data/student_registrations.csv' WITH CSV HEADER;

RAISE NOTICE 'Loading assessments...';
\copy assessments FROM 'c:/Users/Mrunmayee/OneDrive/Pictures/Prolearn/database/cleaned_data/assessments.csv' WITH CSV HEADER;

RAISE NOTICE 'Loading student_assessments...';
\copy student_assessments FROM 'c:/Users/Mrunmayee/OneDrive/Pictures/Prolearn/database/cleaned_data/student_assessments.csv' WITH CSV HEADER;

RAISE NOTICE 'Loading vle...';
\copy vle FROM 'c:/Users/Mrunmayee/OneDrive/Pictures/Prolearn/database/cleaned_data/vle.csv' WITH CSV HEADER;

RAISE NOTICE 'Loading student_vle (this may take 1-2 minutes for 8.4M rows)...';
\copy student_vle FROM 'c:/Users/Mrunmayee/OneDrive/Pictures/Prolearn/database/cleaned_data/student_vle.csv' WITH CSV HEADER;

-- Re-enable triggers
ALTER TABLE student_vle ENABLE TRIGGER ALL;
ALTER TABLE student_assessments ENABLE TRIGGER ALL;

RAISE NOTICE 'Refreshing Student Risk Materialized View...';
REFRESH MATERIALIZED VIEW mv_student_risk_profile;

RAISE NOTICE 'Data Loading Completed!';
