# Data Dictionary - EduMetrics SQL Analytics Platform

This document describes the structure, data types, keys, constraints, and descriptions of all tables in the normalized **EduMetrics** PostgreSQL database.

---

## 1. Table: `courses`
*   **Description**: A dimension table storing details of courses (modules) and their presentations (cohort terms).
*   **Grain**: One row per course module and term presentation.

| Column Name | Data Type | Nullable? | Key | References | Constraints | Description |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `code_module` | VARCHAR(10) | No | PK | - | - | Unique code for the course module (subject). |
| `code_presentation` | VARCHAR(10) | No | PK | - | - | Unique code for the term/semester (e.g., 2013J). |
| `module_presentation_length` | INT | No | - | - | > 0 | Length of the presentation in days. |

---

## 2. Table: `students`
*   **Description**: A dimension table containing invariant demographic details of unique students.
*   **Grain**: One row per unique student ID.

| Column Name | Data Type | Nullable? | Key | References | Constraints | Description |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `id_student` | INT | No | PK | - | - | Unique identifier for the student. |
| `gender` | CHAR(1) | No | - | - | IN ('M', 'F') | Gender of the student. |
| `region` | VARCHAR(100) | No | - | - | - | Geographic region where the student resides. |
| `highest_education` | VARCHAR(100) | No | - | - | - | Highest educational qualification on entry. |
| `imd_band` | VARCHAR(20) | Yes | - | - | - | Index of Multiple Deprivation (IMD) band (decile). |
| `disability` | CHAR(1) | No | - | - | IN ('Y', 'N') | Indicates if the student has a registered disability. |

---

## 3. Table: `student_registrations`
*   **Description**: An enrollment table capturing student registrations in course presentations, outcomes, and transient demographics.
*   **Grain**: One row per student per course presentation.

| Column Name | Data Type | Nullable? | Key | References | Constraints | Description |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `code_module` | VARCHAR(10) | No | PK, FK | `courses` | - | Course module code. |
| `code_presentation` | VARCHAR(10) | No | PK, FK | `courses` | - | Course presentation code. |
| `id_student` | INT | No | PK, FK | `students` | - | Student ID. |
| `num_of_prev_attempts` | INT | No | - | - | >= 0 | Number of times this student previously attempted this module. |
| `studied_credits` | INT | No | - | - | > 0 | Total credits the student is studying in their current program. |
| `age_band` | VARCHAR(20) | No | - | - | IN ('0-35', '35-55', '55<=') | Student's age band at registration. |
| `final_result` | VARCHAR(20) | No | - | - | IN ('Pass', 'Fail', 'Withdrawn', 'Distinction') | Final academic outcome. |
| `date_registration` | INT | Yes | - | - | - | Registration day offset (negative is days before start). |
| `date_unregistration` | INT | Yes | - | - | >= `date_registration` | Day offset when student withdrew. NULL if they completed. |

---

## 4. Table: `assessments`
*   **Description**: A dimension table storing the assessments required for each course presentation.
*   **Grain**: One row per unique assessment.

| Column Name | Data Type | Nullable? | Key | References | Constraints | Description |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `id_assessment` | INT | No | PK | - | - | Unique assessment identifier. |
| `code_module` | VARCHAR(10) | No | FK | `courses` | - | Module to which the assessment belongs. |
| `code_presentation` | VARCHAR(10) | No | FK | `courses` | - | Presentation to which the assessment belongs. |
| `assessment_type` | VARCHAR(10) | No | - | - | IN ('TMA', 'CMA', 'Exam') | Tutor Marked, Computer Marked, or Final Exam. |
| `date` | INT | Yes | - | - | - | Deadline day offset from the start of presentation. |
| `weight` | DECIMAL(5,2) | No | - | - | 0.00 to 300.00 | Percent weight of the assessment (normally sums to 100). |

---

## 5. Table: `student_assessments`
*   **Description**: A fact table storing student submissions and scores for assessments.
*   **Grain**: One row per student per assessment.

| Column Name | Data Type | Nullable? | Key | References | Constraints | Description |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `id_assessment` | INT | No | PK, FK | `assessments` | - | Assessment identifier. |
| `id_student` | INT | No | PK, FK | `students` | - | Student ID. |
| `date_submitted` | INT | No | - | - | - | Day offset of submission. |
| `is_banked` | BOOLEAN | No | - | - | - | TRUE if assessment was transferred from a previous attempt. |
| `score` | INT | Yes | - | - | 0 to 100 | Numeric score (0-100). NULL if ungraded. |

---

## 6. Table: `vle`
*   **Description**: A dimension table representing online learning materials (sites/components) in the VLE.
*   **Grain**: One row per VLE resource.

| Column Name | Data Type | Nullable? | Key | References | Constraints | Description |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `id_site` | INT | No | PK | - | - | Unique VLE resource identifier. |
| `code_module` | VARCHAR(10) | No | FK | `courses` | - | Module which includes this resource. |
| `code_presentation` | VARCHAR(10) | No | FK | `courses` | - | Presentation which includes this resource. |
| `activity_type` | VARCHAR(50) | No | - | - | - | Type of resource (e.g., forum, wiki, pdf, quiz). |
| `week_from` | INT | Yes | - | - | - | Study week when this resource should first be used. |
| `week_to` | INT | Yes | - | - | - | Study week when resource usage concludes. |

---

## 7. Table: `student_vle`
*   **Description**: A fact table capturing student interactions (clicks) with VLE resources.
*   **Grain**: One row per student, per VLE site, per day (rolled up from raw transaction logs).

| Column Name | Data Type | Nullable? | Key | References | Constraints | Description |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `code_module` | VARCHAR(10) | No | FK | `student_registrations` | - | Course module code. |
| `code_presentation` | VARCHAR(10) | No | FK | `student_registrations` | - | Course presentation code. |
| `id_student` | INT | No | PK, FK | `student_registrations` | - | Student ID. |
| `id_site` | INT | No | PK, FK | `vle` | - | VLE resource ID clicked. |
| `date` | INT | No | PK | - | - | Day offset when clicks occurred. |
| `sum_click` | INT | No | - | - | > 0 | Total number of clicks by this student on this site on this day. |
