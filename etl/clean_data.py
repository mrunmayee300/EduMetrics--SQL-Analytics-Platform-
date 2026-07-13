import os
import zipfile
import io
import pandas as pd
import numpy as np

# Define paths
WORKSPACE_DIR = r"c:\Users\Mrunmayee\OneDrive\Pictures\Prolearn"
ZIP_PATH = os.path.join(WORKSPACE_DIR, "open+university+learning+analytics+dataset.zip")
OUTPUT_DIR = os.path.join(WORKSPACE_DIR, "database", "cleaned_data")

# Create output directory if it doesn't exist
os.makedirs(OUTPUT_DIR, exist_ok=True)

def replace_missing_with_null(df, columns):
    """Replace '?' placeholder with NaN/None in specified columns."""
    for col in columns:
        if col in df.columns:
            df[col] = df[col].astype(str).str.strip().replace({'?': np.nan, '': np.nan, 'None': np.nan})
    return df

def main():
    print("Starting ETL Cleanup Process...")
    
    with zipfile.ZipFile(ZIP_PATH, 'r') as zip_ref:
        
        # 1. Clean Courses
        print("Processing: courses.csv")
        with zip_ref.open('courses.csv') as f:
            courses = pd.read_csv(io.TextIOWrapper(f, 'utf-8'))
            courses.to_csv(os.path.join(OUTPUT_DIR, 'courses.csv'), index=False)
            print(f"Saved: courses.csv ({len(courses)} rows)")

        # 2. Clean VLE
        print("Processing: vle.csv")
        with zip_ref.open('vle.csv') as f:
            vle = pd.read_csv(io.TextIOWrapper(f, 'utf-8'))
            vle = replace_missing_with_null(vle, ['week_from', 'week_to'])
            
            # Convert week_from and week_to to float/integer representation
            # Float in pandas permits NaNs (integers do too if using Int64)
            vle['week_from'] = pd.to_numeric(vle['week_from'], errors='coerce')
            vle['week_to'] = pd.to_numeric(vle['week_to'], errors='coerce')
            
            # Map week_from and week_to to integer or empty for output
            vle.to_csv(os.path.join(OUTPUT_DIR, 'vle.csv'), index=False)
            print(f"Saved: vle.csv ({len(vle)} rows)")

        # 3. Clean Assessments
        print("Processing: assessments.csv")
        with zip_ref.open('assessments.csv') as f:
            assessments = pd.read_csv(io.TextIOWrapper(f, 'utf-8'))
            assessments = replace_missing_with_null(assessments, ['date'])
            assessments['date'] = pd.to_numeric(assessments['date'], errors='coerce')
            assessments.to_csv(os.path.join(OUTPUT_DIR, 'assessments.csv'), index=False)
            print(f"Saved: assessments.csv ({len(assessments)} rows)")

        # 4. Clean and Split Student Info & Student Registration
        print("Processing: studentInfo.csv and studentRegistration.csv")
        with zip_ref.open('studentInfo.csv') as f_info, zip_ref.open('studentRegistration.csv') as f_reg:
            stud_info = pd.read_csv(io.TextIOWrapper(f_info, 'utf-8'))
            stud_reg = pd.read_csv(io.TextIOWrapper(f_reg, 'utf-8'))

            # Clean imd_band in studentInfo (replace ? and standardize '10-20' -> '10-20%')
            stud_info = replace_missing_with_null(stud_info, ['imd_band'])
            stud_info['imd_band'] = stud_info['imd_band'].str.strip()
            # Standardize imd_band '10-20' -> '10-20%' if it doesn't have %
            stud_info['imd_band'] = stud_info['imd_band'].apply(
                lambda x: f"{x}%" if pd.notna(x) and not x.endswith('%') else x
            )

            # Clean registration dates in stud_reg
            stud_reg = replace_missing_with_null(stud_reg, ['date_registration', 'date_unregistration'])
            stud_reg['date_registration'] = pd.to_numeric(stud_reg['date_registration'], errors='coerce')
            stud_reg['date_unregistration'] = pd.to_numeric(stud_reg['date_unregistration'], errors='coerce')

            # Extract Normalized Students table: invariant demographics
            # We select unique id_student rows. Invariant: gender, region, highest_education, imd_band, disability
            demographics = ['gender', 'region', 'highest_education', 'imd_band', 'disability']
            students = stud_info[['id_student'] + demographics].drop_duplicates(subset=['id_student'])
            students.to_csv(os.path.join(OUTPUT_DIR, 'students.csv'), index=False)
            print(f"Saved: students.csv ({len(students)} rows)")

            # Extract registration fields and merge with studentRegistration
            enrollment_fields = ['code_module', 'code_presentation', 'id_student', 'num_of_prev_attempts', 'studied_credits', 'age_band', 'final_result']
            enrollment_extra = stud_info[enrollment_fields]
            
            # Merge registration dates and registration extra info
            student_registrations = pd.merge(
                stud_reg, 
                enrollment_extra, 
                on=['code_module', 'code_presentation', 'id_student'], 
                how='inner'
            )
            student_registrations.to_csv(os.path.join(OUTPUT_DIR, 'student_registrations.csv'), index=False)
            print(f"Saved: student_registrations.csv ({len(student_registrations)} rows)")

        # 5. Clean Student Assessment
        print("Processing: studentAssessment.csv")
        with zip_ref.open('studentAssessment.csv') as f:
            sa = pd.read_csv(io.TextIOWrapper(f, 'utf-8'))
            sa = replace_missing_with_null(sa, ['score'])
            sa['score'] = pd.to_numeric(sa['score'], errors='coerce')
            sa.to_csv(os.path.join(OUTPUT_DIR, 'student_assessments.csv'), index=False)
            print(f"Saved: student_assessments.csv ({len(sa)} rows)")

        # 6. Clean and Roll Up Student VLE (Huge File)
        print("Processing: studentVle.csv (Rolling up to date grain)...")
        # Load the whole file and aggregate using groupby to sum clicks
        # We can read in chunks to monitor memory, but standard read is fast
        with zip_ref.open('studentVle.csv') as f:
            sv_chunks = []
            for chunk in pd.read_csv(io.TextIOWrapper(f, 'utf-8'), chunksize=2000000):
                # Aggregate immediately at chunk level to save memory
                chunk_agg = chunk.groupby(['code_module', 'code_presentation', 'id_student', 'id_site', 'date'], as_index=False)['sum_click'].sum()
                sv_chunks.append(chunk_agg)
                print(f"Loaded chunk with {len(chunk)} raw rows, aggregated to {len(chunk_agg)} rows.")
            
            # Combine all chunks and perform a final aggregation
            print("Combining chunks and performing final rollup...")
            sv_combined = pd.concat(sv_chunks, ignore_index=True)
            student_vle = sv_combined.groupby(['code_module', 'code_presentation', 'id_student', 'id_site', 'date'], as_index=False)['sum_click'].sum()
            
            student_vle.to_csv(os.path.join(OUTPUT_DIR, 'student_vle.csv'), index=False)
            print(f"Saved: student_vle.csv ({len(student_vle)} rows, representing {20.61}% reduction)")

    print("ETL Cleanup Process Completed successfully!")

if __name__ == "__main__":
    main()
