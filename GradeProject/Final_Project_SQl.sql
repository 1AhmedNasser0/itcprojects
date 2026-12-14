-- Q01. Headline KPIs: average vs median
-- Insight: Median is $101,570 and average is $112,298: high outliers pull the average up, so prefer the median.
SELECT DISTINCT
       COUNT(*) OVER () AS Records,
       CAST(AVG(1.0 * SalaryInUSD) OVER () AS INT) AS AvgSalary,
       CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY SalaryInUSD) OVER () AS INT) AS MedianSalary,
       MIN(SalaryInUSD) OVER () AS MinSalary,
       MAX(SalaryInUSD) OVER () AS MaxSalary
FROM Fact_Salaries;

-- Q02. Salary by experience level
-- Insight: Median rises from $56,500 (Entry) to $171,438 (Executive). The biggest jump is Mid to Senior (+76%).
--          Only 26 Executive records, so read that level with care.
SELECT DISTINCT
       e.ExperienceLevelName,
       COUNT(*) OVER (PARTITION BY e.ExperienceLevelName) AS Records,
       CAST(AVG(1.0 * f.SalaryInUSD) OVER (PARTITION BY e.ExperienceLevelName) AS INT) AS AvgSalary,
       CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.SalaryInUSD)
            OVER (PARTITION BY e.ExperienceLevelName) AS INT) AS MedianSalary
FROM Fact_Salaries f
JOIN Dim_ExperienceLevel e ON e.ExperienceLevelKey = f.ExperienceLevelKey
ORDER BY MedianSalary;

-- Q03. Year-over-year change per experience level
-- Insight: Overall average rose from about $96K (2020) to $125K (2022), but much of that is mix:
--          Senior records went from 25% to 61% of the data, and US companies from 42% to 71%.
--          In 2022 vs 2021: Senior +13%, Entry +11%, Mid +7%, Executive -20% (small sample).
WITH y AS (
    SELECT e.ExperienceLevelName, f.WorkYear, COUNT(*) AS Records,
           AVG(1.0 * f.SalaryInUSD) AS AvgSalary
    FROM Fact_Salaries f
    JOIN Dim_ExperienceLevel e ON e.ExperienceLevelKey = f.ExperienceLevelKey
    GROUP BY e.ExperienceLevelName, f.WorkYear
)
SELECT ExperienceLevelName, WorkYear, Records,
       CAST(AvgSalary AS INT) AS AvgSalary,
       CAST(100.0 * (AvgSalary / LAG(AvgSalary) OVER (PARTITION BY ExperienceLevelName ORDER BY WorkYear) - 1)
            AS DECIMAL(6,1)) AS YoY_Pct
FROM y
ORDER BY ExperienceLevelName, WorkYear;

-- Q04. Best paying job titles (at least 10 records, to avoid one-person outliers)
-- Insight: Data Architect (~$178K) and Data Science Manager (~$158K) lead the common titles.
SELECT j.JobTitle, COUNT(*) AS Records,
       CAST(AVG(1.0 * f.SalaryInUSD) AS INT) AS AvgSalary
FROM Fact_Salaries f
JOIN Dim_JobTitle j ON j.JobTitleKey = f.JobTitleKey
GROUP BY j.JobTitle
HAVING COUNT(*) >= 10
ORDER BY AvgSalary DESC;

-- Q05. Most frequent job titles and their share of the data
-- Insight: Data Scientist, Data Engineer and Data Analyst make up about 61% of all records.
SELECT TOP (5) j.JobTitle, COUNT(*) AS Records,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS SharePct
FROM Fact_Salaries f
JOIN Dim_JobTitle j ON j.JobTitleKey = f.JobTitleKey
GROUP BY j.JobTitle
ORDER BY Records DESC;

-- Q06. US vs non-US companies, level by level
-- Insight: US companies pay roughly 1.6x to 2.1x more than non-US ones at every experience level.
SELECT e.ExperienceLevelName,
       CASE WHEN c.CountryCode = 'US' THEN 'US' ELSE 'Non-US' END AS Market,
       COUNT(*) AS Records,
       CAST(AVG(1.0 * f.SalaryInUSD) AS INT) AS AvgSalary
FROM Fact_Salaries f
JOIN Dim_ExperienceLevel e ON e.ExperienceLevelKey = f.ExperienceLevelKey
JOIN Dim_Country c ON c.CountryKey = f.CompanyLocationKey
GROUP BY e.ExperienceLevelName, CASE WHEN c.CountryCode = 'US' THEN 'US' ELSE 'Non-US' END
ORDER BY e.ExperienceLevelName, Market;

-- Q07. Countries ranked by average salary (at least 10 records)
-- Insight: US ($144K) is far ahead of Canada ($100K). India is lowest among these at about $29K.
--          Figures are nominal USD, not adjusted for cost of living.
SELECT c.CountryName, COUNT(*) AS Records,
       CAST(AVG(1.0 * f.SalaryInUSD) AS INT) AS AvgSalary,
       DENSE_RANK() OVER (ORDER BY AVG(1.0 * f.SalaryInUSD) DESC) AS SalaryRank
FROM Fact_Salaries f
JOIN Dim_Country c ON c.CountryKey = f.CompanyLocationKey
GROUP BY c.CountryName
HAVING COUNT(*) >= 10
ORDER BY SalaryRank;

-- Q08. Work mode mix per year
-- Insight: Fully remote grew from 50% to 72%, while Hybrid fell from 29% to 4% in 2022.
SELECT f.WorkYear, r.RemoteCategory, COUNT(*) AS Records,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY f.WorkYear) AS DECIMAL(5,1)) AS SharePct
FROM Fact_Salaries f
JOIN Dim_RemoteRatio r ON r.RemoteRatioKey = f.RemoteRatioKey
GROUP BY f.WorkYear, r.RemoteCategory
ORDER BY f.WorkYear, SharePct DESC;

-- Q09. Work mode vs salary, split by market to reduce location bias
-- Insight: Overall, Hybrid looks much lower paid than Fully remote, but that is mostly location.
--          Outside the US the three modes are within about $2.4K. In the US, remote is about $9K above on-site.
SELECT CASE WHEN c.CountryCode = 'US' THEN 'US' ELSE 'Non-US' END AS Market,
       r.RemoteCategory, COUNT(*) AS Records,
       CAST(AVG(1.0 * f.SalaryInUSD) AS INT) AS AvgSalary
FROM Fact_Salaries f
JOIN Dim_RemoteRatio r ON r.RemoteRatioKey = f.RemoteRatioKey
JOIN Dim_Country c ON c.CountryKey = f.CompanyLocationKey
GROUP BY CASE WHEN c.CountryCode = 'US' THEN 'US' ELSE 'Non-US' END, r.RemoteCategory
ORDER BY Market, AvgSalary DESC;

-- Q10. Company size vs salary
-- Insight: Small companies pay far less (~$78K). Medium and Large are almost equal (~$117K-119K).
SELECT s.CompanySizeName, COUNT(*) AS Records,
       CAST(AVG(1.0 * f.SalaryInUSD) AS INT) AS AvgSalary
FROM Fact_Salaries f
JOIN Dim_CompanySize s ON s.CompanySizeKey = f.CompanySizeKey
GROUP BY s.CompanySizeName
ORDER BY AvgSalary DESC;

-- Q11. Working for a company abroad vs locally
-- Insight: Cross-border hires average $77K vs $116K for local ones.
--          This is descriptive only: country and experience mix are not controlled here.
SELECT CASE WHEN f.EmployeeResidenceKey = f.CompanyLocationKey THEN 'Local' ELSE 'Cross-border' END AS HiringType,
       COUNT(*) AS Records,
       CAST(AVG(1.0 * f.SalaryInUSD) AS INT) AS AvgSalary
FROM Fact_Salaries f
GROUP BY CASE WHEN f.EmployeeResidenceKey = f.CompanyLocationKey THEN 'Local' ELSE 'Cross-border' END;

-- Q12. Data quality: rows that are identical in every attribute
-- Insight: 42 extra rows across 29 groups look identical. There is no person ID, so they may be real
--          different people; confirm with the data source before removing them.
WITH d AS (
    SELECT COUNT(*) AS Copies
    FROM Fact_Salaries
    GROUP BY WorkYear, ExperienceLevelKey, EmploymentTypeKey, JobTitleKey, CurrencyKey,
             EmployeeResidenceKey, CompanyLocationKey, RemoteRatioKey, CompanySizeKey, Salary, SalaryInUSD
)
SELECT COUNT(*) AS DuplicatedGroups, SUM(Copies - 1) AS ExtraRows
FROM d
WHERE Copies > 1;
