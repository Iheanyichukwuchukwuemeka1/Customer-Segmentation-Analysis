
CREATE DATABASE gym_segmentation;
USE gym_segmentation;

CREATE TABLE transactions (
    TransactionID INT,
    MemberID      VARCHAR(20),
    TransactionDate DATE,
    Amount        DECIMAL(10,2)
);

/*DATA EXPLORATION & VALIDATION*/

-- Row count
SELECT COUNT(*) AS total_transactions FROM transactions;

-- Unique members
SELECT COUNT(DISTINCT MemberID) AS total_members FROM transactions;

-- Date range
SELECT MIN(TransactionDate) AS first_txn, MAX(TransactionDate) AS last_txn FROM transactions;

-- Any NULLs?
SELECT * FROM transactions
WHERE MemberID IS NULL OR TransactionDate IS NULL OR Amount IS NULL;

-- Calculate RFM Metrics

CREATE VIEW rfm_raw AS
SELECT
    MemberID,
    DATEDIFF((SELECT MAX(TransactionDate) FROM transactions) + INTERVAL 1 DAY, MAX(TransactionDate)) AS Recency,
    COUNT(TransactionID)        AS Frequency,
    ROUND(SUM(Amount), 2)       AS Monetary
FROM transactions
GROUP BY MemberID;

SELECT * FROM rfm_raw ORDER BY Monetary DESC LIMIT 20;

-- Score Each Member 1–4 on Every RFM Dimension

CREATE VIEW rfm_scores AS
SELECT
    MemberID,
    Recency,
    Frequency,
    Monetary,

    -- Recency: lower days = better = higher score
    NTILE(4) OVER (ORDER BY Recency DESC)    AS R_Score,
    NTILE(4) OVER (ORDER BY Frequency ASC)   AS F_Score,
    NTILE(4) OVER (ORDER BY Monetary ASC)    AS M_Score
FROM rfm_raw;

SELECT * FROM rfm_scores;

-- Create the Combined RFM Score & Segments
CREATE VIEW rfm_segments AS
SELECT
    MemberID,
    Recency,
    Frequency,
    Monetary,
    R_Score,
    F_Score,
    M_Score,
    CONCAT(R_Score, F_Score, M_Score) AS RFM_Code,
    (R_Score + F_Score + M_Score)     AS RFM_Total,

    CASE
        WHEN (R_Score + F_Score + M_Score) >= 10 THEN 'Champion'
        WHEN (R_Score + F_Score + M_Score) >= 8  THEN 'Loyal'
        WHEN (R_Score + F_Score + M_Score) >= 6  AND R_Score >= 3 THEN 'Potential Loyalist'
        WHEN R_Score = 4 AND (F_Score + M_Score) <= 4 THEN 'New Member'
        WHEN R_Score <= 2 AND (F_Score + M_Score) >= 6 THEN 'At Risk'
        WHEN R_Score = 1 AND (F_Score + M_Score) >= 8 THEN 'Cannot Lose Them'
        WHEN (R_Score + F_Score + M_Score) <= 4  THEN 'Lost'
        ELSE 'Needs Attention'
    END AS Segment

FROM rfm_scores;

SELECT * FROM rfm_segments ORDER BY RFM_Total DESC;

-- Segment Summary 
CREATE VIEW segment_summary AS
SELECT
    Segment,
    COUNT(MemberID)          AS Member_Count,
    ROUND(AVG(Recency), 1)   AS Avg_Recency_Days,
    ROUND(AVG(Frequency), 1) AS Avg_Frequency,
    ROUND(AVG(Monetary), 2)  AS Avg_Monetary,
    ROUND(SUM(Monetary), 2)  AS Total_Revenue
FROM rfm_segments
GROUP BY Segment
ORDER BY Total_Revenue DESC;

SELECT * FROM segment_summary;

-- Export for VIZ
SELECT * FROM rfm_segments;