/* ---------------------------------------------------------------------
   5. TOP 10 HIGHEST-PAID JOB TITLES 
   --------------------------------------------------------------------- */
SELECT TOP (10)
    jt.JobTitle,
    COUNT(*)                               AS Records,
    CAST(AVG(1.0 * f.SalaryInUSD) AS INT)  AS AvgSalaryUSD,
    MAX(f.SalaryInUSD)                     AS MaxSalaryUSD
FROM dbo.Fact_Salaries f
JOIN dbo.Dim_JobTitle jt ON jt.JobTitleKey = f.JobTitleKey
GROUP BY jt.JobTitle
HAVING COUNT(*) >= 5
ORDER BY AVG(1.0 * f.SalaryInUSD) DESC;
/*---------------------------------------------------------------------
   6. MOST COMMON JOB TITLES (market demand)
 ----------------------------------------------------------------------- */
SELECT TOP (10)
    jt.JobTitle,
    COUNT(*)                                                       AS Records,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS PctOfRecords,
    CAST(AVG(1.0 * f.SalaryInUSD) AS INT)                          AS AvgSalaryUSD
FROM dbo.Fact_Salaries f
JOIN dbo.Dim_JobTitle jt ON jt.JobTitleKey = f.JobTitleKey
GROUP BY jt.JobTitle
ORDER BY COUNT(*) DESC;
/* ---------------------------------------------------------------------
   4. BY EXPERIENCE LEVEL
   --------------------------------------------------------------------- */
SELECT
    el.ExperienceLevelName,
    COUNT(*)                                                       AS Records,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS PctOfRecords,
    CAST(AVG(1.0 * f.SalaryInUSD) AS INT)                          AS AvgSalaryUSD,
    MIN(f.SalaryInUSD)                                             AS MinSalaryUSD,
    MAX(f.SalaryInUSD)                                             AS MaxSalaryUSD
FROM dbo.Fact_Salaries f
JOIN dbo.Dim_ExperienceLevel el ON el.ExperienceLevelKey = f.ExperienceLevelKey
GROUP BY el.ExperienceLevelKey, el.ExperienceLevelName
ORDER BY el.ExperienceLevelKey;
/* ---------------------------------------------------------------------
   3. salary growth by year
   --------------------------------------------------------------------- */
WITH Yearly AS (
    SELECT
        WorkYear,
        COUNT(*)                         AS Records,
        AVG(1.0 * SalaryInUSD)           AS AvgSalary,
        MIN(SalaryInUSD)                 AS MinSalary,
        MAX(SalaryInUSD)                 AS MaxSalary
    FROM dbo.Fact_Salaries
    GROUP BY WorkYear
),
YearlyMedian AS (
    SELECT DISTINCT WorkYear,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY SalaryInUSD) OVER (PARTITION BY WorkYear) AS MedianSalary
    FROM dbo.Fact_Salaries
)
SELECT
    y.WorkYear,
    y.Records,
    CAST(y.AvgSalary AS INT)             AS AvgSalaryUSD,
    CAST(m.MedianSalary AS INT)          AS MedianSalaryUSD,
    y.MinSalary,
    y.MaxSalary,
    CAST(100.0 * (y.AvgSalary - LAG(y.AvgSalary) OVER (ORDER BY y.WorkYear))
               / NULLIF(LAG(y.AvgSalary) OVER (ORDER BY y.WorkYear), 0) AS DECIMAL(6,1)) AS AvgSalaryYoY_Pct
FROM Yearly y
JOIN YearlyMedian m ON m.WorkYear = y.WorkYear
ORDER BY y.WorkYear;
/* ---------------------------------------------------------------------
                                   KPIs 
   --------------------------------------------------------------------- */
WITH Med AS (
    SELECT DISTINCT
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY SalaryInUSD) OVER () AS P25,
        PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY SalaryInUSD) OVER () AS MedianSalary,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY SalaryInUSD) OVER () AS P75,
        PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY SalaryInUSD) OVER () AS P90
    FROM dbo.Fact_Salaries
)
SELECT
    COUNT(*)                                        AS TotalRecords,
    CAST(AVG(1.0 * f.SalaryInUSD) AS INT)           AS AvgSalaryUSD,
    CAST(m.MedianSalary AS INT)                     AS MedianSalaryUSD,
    CAST(m.P25 AS INT)                              AS P25_SalaryUSD,
    CAST(m.P75 AS INT)                              AS P75_SalaryUSD,
    CAST(m.P90 AS INT)                              AS P90_SalaryUSD,
    MIN(f.SalaryInUSD)                              AS MinSalaryUSD,
    MAX(f.SalaryInUSD)                              AS MaxSalaryUSD,
    CAST(STDEV(f.SalaryInUSD) AS INT)               AS StdDevSalaryUSD,
    CAST(100.0 * SUM(CASE WHEN rr.RemoteRatio = 100 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS PctFullyRemote,
    CAST(100.0 * SUM(CASE WHEN rr.RemoteRatio = 0   THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS PctOnSite,
    CAST(100.0 * SUM(CASE WHEN et.EmploymentTypeCode = 'FT' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS PctFullTime,
    CAST(100.0 * SUM(CASE WHEN el.ExperienceLevelCode IN ('SE','EX') THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS PctSeniorOrExec,
    CAST(100.0 * SUM(CASE WHEN cl.CountryCode = 'US' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS PctUSCompanies,
    CAST(100.0 * SUM(CASE WHEN f.EmployeeResidenceKey <> f.CompanyLocationKey THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS PctWorkingAbroadFromCompany
FROM dbo.Fact_Salaries f
JOIN dbo.Dim_RemoteRatio     rr ON rr.RemoteRatioKey     = f.RemoteRatioKey
JOIN dbo.Dim_EmploymentType  et ON et.EmploymentTypeKey  = f.EmploymentTypeKey
JOIN dbo.Dim_ExperienceLevel el ON el.ExperienceLevelKey = f.ExperienceLevelKey
JOIN dbo.Dim_Country         cl ON cl.CountryKey         = f.CompanyLocationKey
CROSS JOIN Med m
GROUP BY m.MedianSalary, m.P25, m.P75, m.P90;
