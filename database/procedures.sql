-- ============================================================================
-- EduMetrics SQL Analytics Platform - Stored Procedures & Functions (PostgreSQL)
-- ============================================================================
-- Contains PL/pgSQL stored procedures, user-defined functions (UDFs), and 
-- trigger-based audit tables to showcase enterprise-level SQL development.
-- ============================================================================

-- 1. Create Assessment Audit Log Table
-- Audit table to capture historical changes in grades (e.g. for student grade dispute resolution)
CREATE TABLE IF NOT EXISTS student_assessment_audit_log (
    audit_id SERIAL PRIMARY KEY,
    id_assessment INT NOT NULL,
    id_student INT NOT NULL,
    old_score INT,
    new_score INT,
    changed_by VARCHAR(100) DEFAULT CURRENT_USER,
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    action_taken VARCHAR(10) NOT NULL
);

-- Create trigger function to log changes on update/delete of scores
CREATE OR REPLACE FUNCTION log_student_score_change()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF OLD.score IS DISTINCT FROM NEW.score THEN
            INSERT INTO student_assessment_audit_log (id_assessment, id_student, old_score, new_score, action_taken)
            VALUES (OLD.id_assessment, OLD.id_student, OLD.score, NEW.score, 'UPDATE');
        END IF;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO student_assessment_audit_log (id_assessment, id_student, old_score, new_score, action_taken)
        VALUES (OLD.id_assessment, OLD.id_student, OLD.score, NULL, 'DELETE');
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Apply trigger to student_assessments
DROP TRIGGER IF EXISTS trg_log_score_change ON student_assessments;
CREATE TRIGGER trg_log_score_change
AFTER UPDATE OR DELETE ON student_assessments
FOR EACH ROW
EXECUTE FUNCTION log_student_score_change();


-- 2. Procedure to refresh student risk profiles
-- Since refreshing materialized views aggregates millions of clicks, we encapsulate it in a transaction-safe procedure.
CREATE OR REPLACE PROCEDURE refresh_risk_profiles()
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE NOTICE 'Refreshing Student Risk Profile Materialized View...';
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_student_risk_profile;
    RAISE NOTICE 'Refresh Completed successfully.';
END;
$$;


-- 3. Dynamic Function to fetch at-risk students by customizable thresholds
-- Demonstrates dynamic outputs, dynamic filtering, and cursor handling.
CREATE OR REPLACE FUNCTION get_at_risk_students(
    p_code_module VARCHAR(10),
    p_code_presentation VARCHAR(10),
    p_score_threshold INT DEFAULT 50,
    p_clicks_threshold INT DEFAULT 150
)
RETURNS TABLE (
    student_id INT,
    student_gender CHAR(1),
    student_region VARCHAR(100),
    student_final_result VARCHAR(20),
    avg_score DECIMAL(5,2),
    total_student_clicks INT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        rd.id_student,
        rd.gender,
        rd.region,
        rd.final_result,
        rp.average_score::DECIMAL(5,2),
        rp.total_clicks::INT
    FROM mv_student_risk_profile rp
    JOIN v_student_demographics rd ON rp.id_student = rd.id_student 
        AND rp.code_module = rd.code_module 
        AND rp.code_presentation = rd.code_presentation
    WHERE rp.code_module = p_code_module
      AND rp.code_presentation = p_code_presentation
      AND (rp.average_score < p_score_threshold OR rp.total_clicks < p_clicks_threshold)
      AND rd.final_result != 'Withdrawn';
END;
$$ LANGUAGE plpgsql;
