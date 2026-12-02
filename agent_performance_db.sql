
CREATE DATABASE IF NOT EXISTS agent_performance_db;

USE agent_performance_db;

-- 1. Benchmark questions
CREATE TABLE questions (
    question_id VARCHAR(50) PRIMARY KEY,
    domain VARCHAR(50) NOT NULL,
    environment VARCHAR(100) NOT NULL,
    question_type VARCHAR(100) NOT NULL,
    question_text LONGTEXT NOT NULL,
    image LONGTEXT,
    answer LONGTEXT NOT NULL,
    eval_function TEXT
);

-- 2. Agent task execution records
CREATE TABLE trajectories (
    trajectory_id VARCHAR(50) PRIMARY KEY,
    domain VARCHAR(50) NOT NULL,
    environment VARCHAR(100) NOT NULL,
    outcome VARCHAR(30) NOT NULL,
    total_states INT NOT NULL
);

-- 3. Individual steps within each trajectory
CREATE TABLE trajectory_states (
    state_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    trajectory_id VARCHAR(50) NOT NULL,
    state_index INT NOT NULL,
    step_number INT,
    page_url TEXT,
    action_details LONGTEXT,
    agent_thought LONGTEXT,
    accessibility_tree LONGTEXT,

    CONSTRAINT fk_state_trajectory
        FOREIGN KEY (trajectory_id)
        REFERENCES trajectories(trajectory_id),

    UNIQUE KEY unique_trajectory_state
        (trajectory_id, state_index)
);

-- Useful indexes for analytical queries
CREATE INDEX idx_question_domain
ON questions(domain);

CREATE INDEX idx_question_type
ON questions(question_type);

CREATE INDEX idx_trajectory_outcome
ON trajectories(outcome);

CREATE INDEX idx_trajectory_environment
ON trajectories(environment);

CREATE INDEX idx_state_trajectory
ON trajectory_states(trajectory_id);

-- Verify database and tables
SHOW TABLES;
SELECT CURRENT_USER();


USE agent_performance_db;

SELECT 'Questions' AS table_name, COUNT(*) AS total_records
FROM questions

UNION ALL

SELECT 'Trajectories', COUNT(*)
FROM trajectories

UNION ALL

SELECT 'Trajectory States', COUNT(*)
FROM trajectory_states;


USE agent_performance_db;

SELECT
    outcome,
    COUNT(*) AS total_tasks,
    ROUND(
        COUNT(*) * 100.0 / (SELECT COUNT(*) FROM trajectories),
        2
    ) AS percentage
FROM trajectories
GROUP BY outcome;



USE agent_performance_db;


-- =====================================================
-- 1. OVERALL AGENT PERFORMANCE
-- Success vs Failure
-- =====================================================

SELECT
    outcome,
    COUNT(*) AS total_tasks,
    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*) FROM trajectories),
        2
    ) AS percentage
FROM trajectories
GROUP BY outcome;


-- =====================================================
-- 2. ENVIRONMENT-WISE PERFORMANCE
-- Which environment has the highest success rate?
-- =====================================================

SELECT
    environment,
    COUNT(*) AS total_tasks,
    SUM(CASE WHEN outcome = 'success' THEN 1 ELSE 0 END)
        AS successful_tasks,
    SUM(CASE WHEN outcome = 'failure' THEN 1 ELSE 0 END)
        AS failed_tasks,
    ROUND(
        SUM(CASE WHEN outcome = 'success' THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*),
        2
    ) AS success_rate
FROM trajectories
GROUP BY environment
ORDER BY success_rate DESC;


-- =====================================================
-- 3. DOMAIN-WISE PERFORMANCE
-- Web vs Enterprise
-- =====================================================

SELECT
    domain,
    COUNT(*) AS total_tasks,
    SUM(CASE WHEN outcome = 'success' THEN 1 ELSE 0 END)
        AS successful_tasks,
    SUM(CASE WHEN outcome = 'failure' THEN 1 ELSE 0 END)
        AS failed_tasks,
    ROUND(
        SUM(CASE WHEN outcome = 'success' THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*),
        2
    ) AS success_rate
FROM trajectories
GROUP BY domain
ORDER BY success_rate DESC;


-- =====================================================
-- 4. QUESTION TYPE ANALYSIS
-- Distribution of benchmark question types
-- =====================================================

SELECT
    question_type,
    COUNT(*) AS total_questions,
    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*) FROM questions),
        2
    ) AS percentage
FROM questions
GROUP BY question_type
ORDER BY total_questions DESC;


-- =====================================================
-- 5. EXECUTION EFFICIENCY
-- Average number of states per environment
-- =====================================================

SELECT
    environment,
    COUNT(*) AS total_tasks,
    ROUND(AVG(total_states), 2) AS average_states,
    MIN(total_states) AS minimum_states,
    MAX(total_states) AS maximum_states
FROM trajectories
GROUP BY environment
ORDER BY average_states;


-- =====================================================
-- 6. SUCCESS VS FAILURE EFFICIENCY
-- Compare execution length
-- =====================================================

SELECT
    outcome,
    COUNT(*) AS total_tasks,
    ROUND(AVG(total_states), 2) AS average_states,
    MIN(total_states) AS minimum_states,
    MAX(total_states) AS maximum_states
FROM trajectories
GROUP BY outcome
ORDER BY average_states;


-- =====================================================
-- 7. AGENT ACTION ANALYSIS
-- Most frequently used actions
-- =====================================================

SELECT
    CASE
        WHEN action_details IS NULL THEN 'Unknown'
        ELSE TRIM(SUBSTRING_INDEX(action_details, '(', 1))
    END AS action_type,
    COUNT(*) AS total_actions
FROM trajectory_states
WHERE action_details IS NOT NULL
GROUP BY action_type
ORDER BY total_actions DESC;


-- =====================================================
-- 8. ENVIRONMENT + OUTCOME ANALYSIS
-- Detailed success and failure comparison
-- =====================================================

SELECT
    environment,
    outcome,
    COUNT(*) AS total_tasks,
    ROUND(AVG(total_states), 2) AS average_states,
    ROUND(
        COUNT(*) * 100.0 /
        SUM(COUNT(*)) OVER (PARTITION BY environment),
        2
    ) AS outcome_percentage
FROM trajectories
GROUP BY environment, outcome
ORDER BY environment, outcome;


-- =====================================================
-- 9. LONG-RUNNING TASK ANALYSIS
-- Find the 20 tasks with the most execution states
-- =====================================================

SELECT
    trajectory_id,
    domain,
    environment,
    outcome,
    total_states
FROM trajectories
ORDER BY total_states DESC
LIMIT 20;


-- =====================================================
-- 10. FINAL PERFORMANCE SUMMARY
-- Combined project KPIs
-- =====================================================

SELECT
    COUNT(*) AS total_tasks,

    SUM(CASE WHEN outcome = 'success' THEN 1 ELSE 0 END)
        AS successful_tasks,

    SUM(CASE WHEN outcome = 'failure' THEN 1 ELSE 0 END)
        AS failed_tasks,

    ROUND(
        SUM(CASE WHEN outcome = 'success' THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*),
        2
    ) AS overall_success_rate,

    ROUND(AVG(total_states), 2)
        AS average_execution_states,

    MAX(total_states)
        AS maximum_execution_states

FROM trajectories;



USE agent_performance_db;


-- =====================================================
-- 11. JOIN: TRAJECTORY AND EXECUTION STATE ANALYSIS
-- =====================================================

SELECT
    t.trajectory_id,
    t.environment,
    t.outcome,
    t.total_states,
    COUNT(s.state_id) AS actual_state_records
FROM trajectories t
LEFT JOIN trajectory_states s
    ON t.trajectory_id = s.trajectory_id
GROUP BY
    t.trajectory_id,
    t.environment,
    t.outcome,
    t.total_states
ORDER BY actual_state_records DESC
LIMIT 20;


-- =====================================================
-- 12. CTE: SUCCESS RATE BY ENVIRONMENT
-- =====================================================

WITH environment_stats AS (
    SELECT
        environment,
        COUNT(*) AS total_tasks,
        SUM(outcome = 'success') AS successful_tasks
    FROM trajectories
    GROUP BY environment
)
SELECT
    environment,
    total_tasks,
    successful_tasks,
    ROUND(
        successful_tasks * 100.0 / total_tasks,
        2
    ) AS success_rate
FROM environment_stats
ORDER BY success_rate DESC;


-- =====================================================
-- 13. WINDOW FUNCTION: RANK ENVIRONMENTS
-- =====================================================

WITH environment_stats AS (
    SELECT
        environment,
        COUNT(*) AS total_tasks,
        ROUND(
            SUM(outcome = 'success') * 100.0 / COUNT(*),
            2
        ) AS success_rate
    FROM trajectories
    GROUP BY environment
)
SELECT
    environment,
    total_tasks,
    success_rate,
    RANK() OVER (
        ORDER BY success_rate DESC
    ) AS performance_rank
FROM environment_stats;


-- =====================================================
-- 14. SUBQUERY: TASKS ABOVE AVERAGE EXECUTION LENGTH
-- =====================================================

SELECT
    trajectory_id,
    environment,
    outcome,
    total_states
FROM trajectories
WHERE total_states > (
    SELECT AVG(total_states)
    FROM trajectories
)
ORDER BY total_states DESC;


-- =====================================================
-- 15. ACTION FREQUENCY BY ENVIRONMENT
-- JOIN + GROUP BY
-- =====================================================

SELECT
    t.environment,
    TRIM(SUBSTRING_INDEX(s.action_details, '(', 1))
        AS action_type,
    COUNT(*) AS action_count
FROM trajectories t
JOIN trajectory_states s
    ON t.trajectory_id = s.trajectory_id
WHERE s.action_details IS NOT NULL
GROUP BY
    t.environment,
    action_type
ORDER BY
    t.environment,
    action_count DESC;
    
    
    
    
    
    
USE agent_performance_db;


-- 1. Overall performance KPIs
CREATE OR REPLACE VIEW vw_overall_performance AS
SELECT
    COUNT(*) AS total_tasks,
    SUM(outcome = 'success') AS successful_tasks,
    SUM(outcome = 'failure') AS failed_tasks,
    ROUND(
        SUM(outcome = 'success') * 100.0 / COUNT(*), 2
    ) AS success_rate,
    ROUND(AVG(total_states), 2) AS avg_execution_states
FROM trajectories;


-- 2. Environment performance
CREATE OR REPLACE VIEW vw_environment_performance AS
SELECT
    environment,
    COUNT(*) AS total_tasks,
    SUM(outcome = 'success') AS successful_tasks,
    SUM(outcome = 'failure') AS failed_tasks,
    ROUND(
        SUM(outcome = 'success') * 100.0 / COUNT(*), 2
    ) AS success_rate
FROM trajectories
GROUP BY environment;


-- 3. Execution efficiency
CREATE OR REPLACE VIEW vw_execution_efficiency AS
SELECT
    outcome,
    COUNT(*) AS total_tasks,
    ROUND(AVG(total_states), 2) AS avg_states,
    MIN(total_states) AS min_states,
    MAX(total_states) AS max_states
FROM trajectories
GROUP BY outcome;


-- 4. Agent action frequency
CREATE OR REPLACE VIEW vw_action_frequency AS
SELECT
    TRIM(SUBSTRING_INDEX(action_details, '(', 1))
        AS action_type,
    COUNT(*) AS total_actions
FROM trajectory_states
WHERE action_details IS NOT NULL
GROUP BY action_type;


-- Verify all four views
SHOW FULL TABLES
WHERE Table_type = 'VIEW';

