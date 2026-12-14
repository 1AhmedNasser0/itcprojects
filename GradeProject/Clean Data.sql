/* =====================================================================
   Star-schema normalization of [Data_Science_Job_Salaries].[dbo].[ds_salaries_Fact]
   Source (flat) table is kept untouched; new tables are created beside it.

   Dimensions
     Dim_ExperienceLevel   (EN / MI / SE / EX)
     Dim_EmploymentType    (FT / PT / CT / FL)
     Dim_JobTitle          (50 titles)
     Dim_Currency          (17 currencies)
     Dim_Country           (59 countries, role-playing: residence + company)
     Dim_RemoteRatio       (0 / 50 / 100)
     Dim_CompanySize       (S / M / L)
   Fact
     Fact_Salaries         (FKs + salary, salary_in_usd, work_year)
   ===================================================================== */

USE [Data_Science_Job_Salaries];
GO

/* ---------- 0. Clean re-run ---------- */
DROP TABLE IF EXISTS dbo.Fact_Salaries;
DROP TABLE IF EXISTS dbo.Dim_ExperienceLevel;
DROP TABLE IF EXISTS dbo.Dim_EmploymentType;
DROP TABLE IF EXISTS dbo.Dim_JobTitle;
DROP TABLE IF EXISTS dbo.Dim_Currency;
DROP TABLE IF EXISTS dbo.Dim_Country;
DROP TABLE IF EXISTS dbo.Dim_RemoteRatio;
DROP TABLE IF EXISTS dbo.Dim_CompanySize;
GO

/* ---------- 1. Create dimensions ---------- */
CREATE TABLE dbo.Dim_ExperienceLevel (
    ExperienceLevelKey  INT IDENTITY(1,1) PRIMARY KEY,
    ExperienceLevelCode CHAR(2)      NOT NULL UNIQUE,
    ExperienceLevelName VARCHAR(30)  NOT NULL
);

CREATE TABLE dbo.Dim_EmploymentType (
    EmploymentTypeKey   INT IDENTITY(1,1) PRIMARY KEY,
    EmploymentTypeCode  CHAR(2)      NOT NULL UNIQUE,
    EmploymentTypeName  VARCHAR(30)  NOT NULL
);

CREATE TABLE dbo.Dim_JobTitle (
    JobTitleKey         INT IDENTITY(1,1) PRIMARY KEY,
    JobTitle            VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE dbo.Dim_Currency (
    CurrencyKey         INT IDENTITY(1,1) PRIMARY KEY,
    CurrencyCode        CHAR(3)      NOT NULL UNIQUE,
    CurrencyName        VARCHAR(50)  NOT NULL
);

CREATE TABLE dbo.Dim_Country (
    CountryKey          INT IDENTITY(1,1) PRIMARY KEY,
    CountryCode         CHAR(2)      NOT NULL UNIQUE,   -- ISO 3166-1 alpha-2
    CountryName         VARCHAR(60)  NOT NULL
);

CREATE TABLE dbo.Dim_RemoteRatio (
    RemoteRatioKey      INT IDENTITY(1,1) PRIMARY KEY,
    RemoteRatio         INT          NOT NULL UNIQUE,   -- 0 / 50 / 100
    RemoteCategory      VARCHAR(30)  NOT NULL
);

CREATE TABLE dbo.Dim_CompanySize (
    CompanySizeKey      INT IDENTITY(1,1) PRIMARY KEY,
    CompanySizeCode     CHAR(1)      NOT NULL UNIQUE,
    CompanySizeName     VARCHAR(30)  NOT NULL
);
GO

/* ---------- 2. Populate dimensions ---------- */
INSERT INTO dbo.Dim_ExperienceLevel (ExperienceLevelCode, ExperienceLevelName) VALUES
 ('EN','Entry-level / Junior'),
 ('MI','Mid-level / Intermediate'),
 ('SE','Senior-level / Expert'),
 ('EX','Executive-level / Director');

INSERT INTO dbo.Dim_EmploymentType (EmploymentTypeCode, EmploymentTypeName) VALUES
 ('FT','Full-time'),
 ('PT','Part-time'),
 ('CT','Contract'),
 ('FL','Freelance');

INSERT INTO dbo.Dim_RemoteRatio (RemoteRatio, RemoteCategory) VALUES
 (0,   'On-site'),
 (50,  'Hybrid'),
 (100, 'Fully remote');

INSERT INTO dbo.Dim_CompanySize (CompanySizeCode, CompanySizeName) VALUES
 ('S','Small (< 50 employees)'),
 ('M','Medium (50 - 250 employees)'),
 ('L','Large (> 250 employees)');

INSERT INTO dbo.Dim_JobTitle (JobTitle)
SELECT DISTINCT job_title
FROM dbo.ds_salaries_Fact
ORDER BY job_title;

INSERT INTO dbo.Dim_Currency (CurrencyCode, CurrencyName) VALUES
 ('AUD','Australian Dollar'),   ('BRL','Brazilian Real'),
 ('CAD','Canadian Dollar'),     ('CHF','Swiss Franc'),
 ('CLP','Chilean Peso'),        ('CNY','Chinese Yuan'),
 ('DKK','Danish Krone'),        ('EUR','Euro'),
 ('GBP','British Pound'),       ('HUF','Hungarian Forint'),
 ('INR','Indian Rupee'),        ('JPY','Japanese Yen'),
 ('MXN','Mexican Peso'),        ('PLN','Polish Zloty'),
 ('SGD','Singapore Dollar'),    ('TRY','Turkish Lira'),
 ('USD','US Dollar');

INSERT INTO dbo.Dim_Country (CountryCode, CountryName) VALUES
 ('AE','United Arab Emirates'), ('AR','Argentina'),     ('AS','American Samoa'),
 ('AT','Austria'),              ('AU','Australia'),     ('BE','Belgium'),
 ('BG','Bulgaria'),             ('BO','Bolivia'),       ('BR','Brazil'),
 ('CA','Canada'),               ('CH','Switzerland'),   ('CL','Chile'),
 ('CN','China'),                ('CO','Colombia'),      ('CZ','Czechia'),
 ('DE','Germany'),              ('DK','Denmark'),       ('DZ','Algeria'),
 ('EE','Estonia'),              ('ES','Spain'),         ('FR','France'),
 ('GB','United Kingdom'),       ('GR','Greece'),        ('HK','Hong Kong'),
 ('HN','Honduras'),             ('HR','Croatia'),       ('HU','Hungary'),
 ('IE','Ireland'),              ('IL','Israel'),        ('IN','India'),
 ('IQ','Iraq'),                 ('IR','Iran'),          ('IT','Italy'),
 ('JE','Jersey'),               ('JP','Japan'),         ('KE','Kenya'),
 ('LU','Luxembourg'),           ('MD','Moldova'),       ('MT','Malta'),
 ('MX','Mexico'),               ('MY','Malaysia'),      ('NG','Nigeria'),
 ('NL','Netherlands'),          ('NZ','New Zealand'),   ('PH','Philippines'),
 ('PK','Pakistan'),             ('PL','Poland'),        ('PR','Puerto Rico'),
 ('PT','Portugal'),             ('RO','Romania'),       ('RS','Serbia'),
 ('RU','Russia'),               ('SG','Singapore'),     ('SI','Slovenia'),
 ('TN','Tunisia'),              ('TR','Turkey'),        ('UA','Ukraine'),
 ('US','United States'),        ('VN','Vietnam');
GO

/* ---------- 3. Create the normalized fact table ---------- */
CREATE TABLE dbo.Fact_Salaries (
    SalaryKey               INT IDENTITY(1,1) PRIMARY KEY,
    WorkYear                SMALLINT NOT NULL,          -- degenerate dimension
    ExperienceLevelKey      INT NOT NULL REFERENCES dbo.Dim_ExperienceLevel(ExperienceLevelKey),
    EmploymentTypeKey       INT NOT NULL REFERENCES dbo.Dim_EmploymentType(EmploymentTypeKey),
    JobTitleKey             INT NOT NULL REFERENCES dbo.Dim_JobTitle(JobTitleKey),
    CurrencyKey             INT NOT NULL REFERENCES dbo.Dim_Currency(CurrencyKey),
    EmployeeResidenceKey    INT NOT NULL REFERENCES dbo.Dim_Country(CountryKey),
    CompanyLocationKey      INT NOT NULL REFERENCES dbo.Dim_Country(CountryKey),
    RemoteRatioKey          INT NOT NULL REFERENCES dbo.Dim_RemoteRatio(RemoteRatioKey),
    CompanySizeKey          INT NOT NULL REFERENCES dbo.Dim_CompanySize(CompanySizeKey),
    Salary                  INT NOT NULL,               -- in original currency
    SalaryInUSD             INT NOT NULL
);
GO

/* ---------- 4. Load the fact table ---------- */
INSERT INTO dbo.Fact_Salaries
    (WorkYear, ExperienceLevelKey, EmploymentTypeKey, JobTitleKey, CurrencyKey,
     EmployeeResidenceKey, CompanyLocationKey, RemoteRatioKey, CompanySizeKey,
     Salary, SalaryInUSD)
SELECT
    f.work_year,
    el.ExperienceLevelKey,
    et.EmploymentTypeKey,
    jt.JobTitleKey,
    cu.CurrencyKey,
    cr.CountryKey,          -- employee residence
    cl.CountryKey,          -- company location
    rr.RemoteRatioKey,
    cs.CompanySizeKey,
    f.salary,
    f.salary_in_usd
FROM dbo.ds_salaries_Fact f
JOIN dbo.Dim_ExperienceLevel el ON el.ExperienceLevelCode = f.experience_level
JOIN dbo.Dim_EmploymentType  et ON et.EmploymentTypeCode  = f.employment_type
JOIN dbo.Dim_JobTitle        jt ON jt.JobTitle            = f.job_title
JOIN dbo.Dim_Currency        cu ON cu.CurrencyCode        = f.salary_currency
JOIN dbo.Dim_Country         cr ON cr.CountryCode         = f.employee_residence
JOIN dbo.Dim_Country         cl ON cl.CountryCode         = f.company_location
JOIN dbo.Dim_RemoteRatio     rr ON rr.RemoteRatio         = f.remote_ratio
JOIN dbo.Dim_CompanySize     cs ON cs.CompanySizeCode     = f.company_size;
GO

/* ---------- 5. Sanity checks ---------- */
SELECT (SELECT COUNT(*) FROM dbo.ds_salaries_Fact) AS SourceRows,
       (SELECT COUNT(*) FROM dbo.Fact_Salaries)    AS NewFactRows;   -- must match
GO

/* ---------- 6. Convenience view: flat, human-readable ---------- */
CREATE OR ALTER VIEW dbo.vw_Salaries_Flat AS
SELECT
    f.SalaryKey, f.WorkYear,
    el.ExperienceLevelName, et.EmploymentTypeName, jt.JobTitle,
    cu.CurrencyCode, f.Salary, f.SalaryInUSD,
    cr.CountryName AS EmployeeResidence,
    cl.CountryName AS CompanyLocation,
    rr.RemoteRatio, rr.RemoteCategory,
    cs.CompanySizeName
FROM dbo.Fact_Salaries f
JOIN dbo.Dim_ExperienceLevel el ON el.ExperienceLevelKey = f.ExperienceLevelKey
JOIN dbo.Dim_EmploymentType  et ON et.EmploymentTypeKey  = f.EmploymentTypeKey
JOIN dbo.Dim_JobTitle        jt ON jt.JobTitleKey        = f.JobTitleKey
JOIN dbo.Dim_Currency        cu ON cu.CurrencyKey        = f.CurrencyKey
JOIN dbo.Dim_Country         cr ON cr.CountryKey         = f.EmployeeResidenceKey
JOIN dbo.Dim_Country         cl ON cl.CountryKey         = f.CompanyLocationKey
JOIN dbo.Dim_RemoteRatio     rr ON rr.RemoteRatioKey     = f.RemoteRatioKey
JOIN dbo.Dim_CompanySize     cs ON cs.CompanySizeKey     = f.CompanySizeKey;
GO
