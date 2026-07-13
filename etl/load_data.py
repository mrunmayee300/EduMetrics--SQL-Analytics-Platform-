import os
import psycopg2

# Define paths
WORKSPACE_DIR = r"c:\Users\Mrunmayee\OneDrive\Pictures\Prolearn"
CLEANED_DATA_DIR = os.path.join(WORKSPACE_DIR, "database", "cleaned_data")
SQL_LOAD_FILE = os.path.join(WORKSPACE_DIR, "database", "load_data.sql")

def generate_sql_load_script():
    """Generates a PostgreSQL psql-compatible SQL script to bulk-copy data from CSVs."""
    print("Generating SQL bulk-loading script...")
    
    # We use relative paths for psql shell executions.
    # Note that \copy is a psql client command that reads local files and sends them to server.
    copy_commands = f"""-- ============================================================================
-- EduMetrics SQL Analytics Platform - Data Load Script (PostgreSQL client)
-- ============================================================================
-- Run this script using the psql CLI:
-- psql -h localhost -U username -d edumetrics -f database/load_data.sql
-- ============================================================================

-- Enable timing
\\timing on

-- Temporarily disable indexes/triggers for maximum loading speed
ALTER TABLE student_vle DISABLE TRIGGER ALL;
ALTER TABLE student_assessments DISABLE TRIGGER ALL;

RAISE NOTICE 'Loading courses...';
\\copy courses FROM '{os.path.join(CLEANED_DATA_DIR, 'courses.csv').replace(chr(92), '/')}' WITH CSV HEADER;

RAISE NOTICE 'Loading students...';
\\copy students FROM '{os.path.join(CLEANED_DATA_DIR, 'students.csv').replace(chr(92), '/')}' WITH CSV HEADER;

RAISE NOTICE 'Loading student_registrations...';
\\copy student_registrations FROM '{os.path.join(CLEANED_DATA_DIR, 'student_registrations.csv').replace(chr(92), '/')}' WITH CSV HEADER;

RAISE NOTICE 'Loading assessments...';
\\copy assessments FROM '{os.path.join(CLEANED_DATA_DIR, 'assessments.csv').replace(chr(92), '/')}' WITH CSV HEADER;

RAISE NOTICE 'Loading student_assessments...';
\\copy student_assessments FROM '{os.path.join(CLEANED_DATA_DIR, 'student_assessments.csv').replace(chr(92), '/')}' WITH CSV HEADER;

RAISE NOTICE 'Loading vle...';
\\copy vle FROM '{os.path.join(CLEANED_DATA_DIR, 'vle.csv').replace(chr(92), '/')}' WITH CSV HEADER;

RAISE NOTICE 'Loading student_vle (this may take 1-2 minutes for 8.4M rows)...';
\\copy student_vle FROM '{os.path.join(CLEANED_DATA_DIR, 'student_vle.csv').replace(chr(92), '/')}' WITH CSV HEADER;

-- Re-enable triggers
ALTER TABLE student_vle ENABLE TRIGGER ALL;
ALTER TABLE student_assessments ENABLE TRIGGER ALL;

RAISE NOTICE 'Refreshing Student Risk Materialized View...';
REFRESH MATERIALIZED VIEW mv_student_risk_profile;

RAISE NOTICE 'Data Loading Completed!';
"""
    
    with open(SQL_LOAD_FILE, 'w', encoding='utf-8') as f:
        f.write(copy_commands)
    print(f"Generated: {SQL_LOAD_FILE}")

def main():
    # 1. Always generate the load_data.sql script
    generate_sql_load_script()
    
    # 2. Try loading directly if environment variables are set
    db_host = os.environ.get("DB_HOST")
    db_port = os.environ.get("DB_PORT", "5432")
    db_name = os.environ.get("DB_NAME")
    db_user = os.environ.get("DB_USER")
    db_password = os.environ.get("DB_PASSWORD")
    
    if all([db_host, db_name, db_user, db_password]):
        print(f"DB Credentials found. Attempting connection to host '{db_host}' on port {db_port}...")
        try:
            conn = psycopg2.connect(
                host=db_host,
                port=db_port,
                database=db_name,
                user=db_user,
                password=db_password
            )
            cursor = conn.cursor()
            
            tables = [
                ('courses', 'courses.csv'),
                ('students', 'students.csv'),
                ('student_registrations', 'student_registrations.csv'),
                ('assessments', 'assessments.csv'),
                ('student_assessments', 'student_assessments.csv'),
                ('vle', 'vle.csv'),
                ('student_vle', 'student_vle.csv')
            ]
            
            for table_name, csv_file in tables:
                csv_path = os.path.join(CLEANED_DATA_DIR, csv_file)
                print(f"Loading {table_name} directly from {csv_path}...")
                with open(csv_path, 'r', encoding='utf-8') as f:
                    # Skip header row
                    cursor.copy_expert(f"COPY {table_name} FROM STDIN WITH CSV HEADER", f)
            
            conn.commit()
            print("Refreshing Student Risk Profile Materialized View...")
            cursor.execute("REFRESH MATERIALIZED VIEW mv_student_risk_profile;")
            conn.commit()
            cursor.close()
            conn.close()
            print("Direct Database Loading completed successfully!")
        except Exception as e:
            print(f"Failed to connect/load database: {e}")
            print("Please run load_data.sql manually using the psql CLI instead.")
    else:
        print("Note: Set DB_HOST, DB_NAME, DB_USER, DB_PASSWORD environment variables to load data directly via Python.")

if __name__ == "__main__":
    main()
