# Business Questions Index - EduMetrics Platform

This document index categorizes all **52 business questions** answered in the analytical SQL scripts of the **EduMetrics SQL Analytics Platform**, showing which SQL query file contains each answer.

---

## 1. Basic Descriptive Questions (queries/01_basic_queries.sql)
*   **Q1: Total Unique Students** – Establishes the scale of the user base.
*   **Q2: Curriculum Modules** – Lists subjects offered by the institution.
*   **Q3: Term Presentations** – Counts academic terms in the system.
*   **Q4: Gender Breakdown** – Analyzes gender demographics and baseline diversity.
*   **Q5: Enrolled Students per Presentation** – Identifies course registration and class sizes.
*   **Q6: Age Band Distribution** – Maps student ages for accessibility planning.
*   **Q7: Total VLE Material Assets** – Quantifies online materials available.
*   **Q8: Top 5 Regions by Enrollment** – Pinpoints geographic student clusters.

---

## 2. Relational and Descriptive Insights (queries/02_intermediate.sql)
*   **Q9: Average Study Credits by Region** – Identifies if study load varies by student location.
*   **Q10: Early vs. Late Withdrawals** – Captures friction in onboarding versus academic dropouts.
*   **Q11: Score Averages by Assessment Type** – Assesses difficulty differences in TMAs vs. CMAs.
*   **Q12: Course Cohort Dropout Rates** – Lists course presentations with the highest attrition.
*   **Q13: Pass Rate by Gender** – Evaluates differences in final outcomes between male and female students.
*   **Q14: Disability vs. Final Outcomes** – Audits the completion profiles of disabled students.
*   **Q15: Repeat Attempts vs. Final Results** – Explores repetitions and failures.
*   **Q16: High-Scoring Courses (>75)** – Flags top-scoring cohorts using GROUP BY ... HAVING.
*   **Q17: Material Volume by VLE Type** – Shows distribution of digital asset types.

---

## 3. Subqueries and Peer Group Comparisons (queries/03_advanced.sql)
*   **Q18: Scoring Higher than Assessment Average** – Highlights above-average achievers.
*   **Q19: Students Completing All Requirements** – Identifies perfect assignment completion rates.
*   **Q20: Students Exceeding Cohort Clicks Average** – Identifies high-engagement self-studiers.
*   **Q21: Courses where Disabled Students Outperformed** – Highlights course accessibility success.
*   **Q22: Earliest Assignment Submitters** – Pinpoints speed-runners/proactive submitters.
*   **Q23: Modules Over-Assessing Workload** – Finds courses with assessment counts above average.
*   **Q24: Average Grades of Withdrawn vs. Active** – Tests if low grades predict withdrawals.
*   **Q25: Multi-course Achievers** – Identifies students taking multiple courses who passed all.

---

## 4. Analytical Domain Metrics (queries/04_business_questions.sql)
*   **Q26: Absolute and Relative Course Dropouts** – Ranks courses with the worst attrition rates.
*   **Q27: Advisor Risk Profiler (High Risk)** – Provides a list of struggling active students for advisor outreach.
*   **Q28: Region Rank Performance** – Ranks regions by average grades and completion.
*   **Q29: Top 10 Distinction Cohorts** – Highlights courses with high academic excellence.
*   **Q30: Bottom 5 Grading Cohorts** – Identifies courses with low grades.
*   **Q31: Top 10 Most Difficult Assessments** – Targets specific tests causing severe failure rates.
*   **Q32: Clicks Before First Assessment vs. Outcome** – Connects early engagement with final success.
*   **Q33: Monotonically Improving Students** – Isolates positive learning curves between TMA 1, 2, and 3.
*   **Q34: Mid-course Drop-off in Engagement** – Finds students whose clicks dropped >50% mid-course.
*   **Q35: Retention and Pass Rates by Age Group** – Compares student survival by generation.
*   **Q36: Disability Performance Deep Dive** – Explores click counts and attempts for disabled students.
*   **Q37: Average Days Active Before Withdrawal** – Shows average time students persist before dropping out.

---

## 5. Window Functions and Time-Series Trends (queries/05_window_functions.sql)
*   **Q38: Running Total of VLE Clicks** – Shows cumulative student engagement curves over time.
*   **Q39: Student Score Rank comparisons** – Compares ROW_NUMBER, RANK, and DENSE_RANK.
*   **Q40: 7-Day Rolling Clicks Average** – Smooths daily click noise to track long-term engagement.
*   **Q41: Next Assessment Score Comparison (LEAD)** – Tracks if scores drop from one exam to the next.
*   **Q42: Previous Assessment Score Comparison (LAG)** – Computes progress against the student's own history.
*   **Q43: Engagement Deciles (NTILE)** – Segments student body into decile blocks.
*   **Q44: Student Start vs. Finish Grades** – Compares FIRST_VALUE and LAST_VALUE scores.
*   **Q45: Grading Percentile Rank** – Curves scores to find a student's standing.

---

## 6. Complex Funnels and Hierarchies (queries/06_ctes.sql)
*   **Q46: Multi-Stage Conversion Funnel** – Ranks courses by conversion from registry to passed.
*   **Q47: Engagement Tier vs. Exam Grade** – Links click count brackets directly to exam results.
*   **Q48: ISO Weekly Term Engagement** – Maps cohort activity profiles per week.
*   **Q49: Monthly Withdrawal Timings** – Ranks cohorts by peak dropout times (e.g. Month 1, Month 2).
*   **Q50: Recursive Assessment Pathway** – Simulates course sequence paths and dependencies.
*   **Q51: Delay Days Breakdown for Late Hand-ins** – Examines how late late submissions are.
*   **Q52: High-Scoring Dropouts** – Isolates students with good scores who withdrew (admin risk).

---

## 7. Performance and Execution Plans (queries/07_performance.sql)
*   **Query Optimization Scenarios**:
    *   *Scan optimization on large tables (8.4M rows)*: Comparing sequential scans with index scans.
    *   *Nested loop vs Hash join*: Analyzing joins on primary and foreign key indexes.
    *   *EXISTS vs IN Subqueries*: Evaluating semi-join query rewrites.
    *   *Materialized View vs. Dynamic Joins*: Quantifying cost reduction using pre-aggregated data.
