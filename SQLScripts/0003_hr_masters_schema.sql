-- HR masters (SRS 3, 3A): designations, grades, employment types, document types and the role-wise mandatory
-- document checklist. Every master is per company.

IF OBJECT_ID(N'dbo.Hr_Grade') IS NULL
CREATE TABLE dbo.Hr_Grade
(
    GradeId      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Hr_Grade PRIMARY KEY,
    CompanyId    INT            NOT NULL CONSTRAINT FK_Hr_Grade_Company REFERENCES dbo.CompanyMaster (CompanyId),
    GradeCode    NVARCHAR(20)   NOT NULL,
    GradeName    NVARCHAR(100)  NOT NULL,
    BandMin      DECIMAL(14,2)  NULL,
    BandMax      DECIMAL(14,2)  NULL,
    SortOrder    INT            NOT NULL CONSTRAINT DF_Hr_Grade_Sort DEFAULT (0),
    IsActive     BIT            NOT NULL CONSTRAINT DF_Hr_Grade_IsActive DEFAULT (1),
    CreatedBy    INT            NULL,
    CreatedDate  DATETIME2      NOT NULL CONSTRAINT DF_Hr_Grade_Created DEFAULT (SYSDATETIME()),
    ModifiedBy   INT            NULL,
    ModifiedDate DATETIME2      NULL,
    CONSTRAINT UX_Hr_Grade_Code UNIQUE (CompanyId, GradeCode)
);
GO

IF OBJECT_ID(N'dbo.Hr_Designation') IS NULL
CREATE TABLE dbo.Hr_Designation
(
    DesignationId   INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Hr_Designation PRIMARY KEY,
    CompanyId       INT            NOT NULL CONSTRAINT FK_Hr_Designation_Company REFERENCES dbo.CompanyMaster (CompanyId),
    DesignationCode NVARCHAR(20)   NOT NULL,
    DesignationName NVARCHAR(100)  NOT NULL,
    RoleFamily      VARCHAR(20)    NOT NULL CONSTRAINT DF_Hr_Designation_Family DEFAULT ('ADMIN'),
    IsClinical      BIT            NOT NULL CONSTRAINT DF_Hr_Designation_Clinical DEFAULT (0),
    DefaultGradeId  INT            NULL CONSTRAINT FK_Hr_Designation_Grade REFERENCES dbo.Hr_Grade (GradeId),
    IsActive        BIT            NOT NULL CONSTRAINT DF_Hr_Designation_IsActive DEFAULT (1),
    CreatedBy       INT            NULL,
    CreatedDate     DATETIME2      NOT NULL CONSTRAINT DF_Hr_Designation_Created DEFAULT (SYSDATETIME()),
    ModifiedBy      INT            NULL,
    ModifiedDate    DATETIME2      NULL,
    CONSTRAINT UX_Hr_Designation_Code UNIQUE (CompanyId, DesignationCode),
    CONSTRAINT CK_Hr_Designation_Family CHECK (RoleFamily IN ('DOCTOR', 'NURSING', 'LAB', 'RADIOLOGY', 'PHARMACY', 'PARAMEDIC', 'ADMIN', 'SUPPORT'))
);
GO

IF OBJECT_ID(N'dbo.Hr_EmploymentType') IS NULL
CREATE TABLE dbo.Hr_EmploymentType
(
    EmploymentTypeId   INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Hr_EmploymentType PRIMARY KEY,
    CompanyId          INT            NOT NULL CONSTRAINT FK_Hr_EmploymentType_Company REFERENCES dbo.CompanyMaster (CompanyId),
    TypeCode           NVARCHAR(20)   NOT NULL,
    TypeName           NVARCHAR(100)  NOT NULL,
    DefaultProbationMonths INT        NOT NULL CONSTRAINT DF_Hr_EmploymentType_Prob DEFAULT (0),
    IsFixedTerm        BIT            NOT NULL CONSTRAINT DF_Hr_EmploymentType_Fixed DEFAULT (0),
    IsActive           BIT            NOT NULL CONSTRAINT DF_Hr_EmploymentType_IsActive DEFAULT (1),
    CreatedBy          INT            NULL,
    CreatedDate        DATETIME2      NOT NULL CONSTRAINT DF_Hr_EmploymentType_Created DEFAULT (SYSDATETIME()),
    ModifiedBy         INT            NULL,
    ModifiedDate       DATETIME2      NULL,
    CONSTRAINT UX_Hr_EmploymentType_Code UNIQUE (CompanyId, TypeCode)
);
GO

IF OBJECT_ID(N'dbo.Hr_DocumentType') IS NULL
CREATE TABLE dbo.Hr_DocumentType
(
    DocumentTypeId    INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Hr_DocumentType PRIMARY KEY,
    CompanyId         INT            NOT NULL CONSTRAINT FK_Hr_DocumentType_Company REFERENCES dbo.CompanyMaster (CompanyId),
    DocCode           NVARCHAR(30)   NOT NULL,
    DocName           NVARCHAR(150)  NOT NULL,
    Category          VARCHAR(20)    NOT NULL,
    HasNumber         BIT            NOT NULL CONSTRAINT DF_Hr_DocumentType_HasNo DEFAULT (0),
    HasExpiry         BIT            NOT NULL CONSTRAINT DF_Hr_DocumentType_HasExp DEFAULT (0),
    IssuingBody       NVARCHAR(150)  NULL,
    OriginalRequired  BIT            NOT NULL CONSTRAINT DF_Hr_DocumentType_Orig DEFAULT (0),
    IsActive          BIT            NOT NULL CONSTRAINT DF_Hr_DocumentType_IsActive DEFAULT (1),
    CreatedBy         INT            NULL,
    CreatedDate       DATETIME2      NOT NULL CONSTRAINT DF_Hr_DocumentType_Created DEFAULT (SYSDATETIME()),
    ModifiedBy        INT            NULL,
    ModifiedDate      DATETIME2      NULL,
    CONSTRAINT UX_Hr_DocumentType_Code UNIQUE (CompanyId, DocCode),
    CONSTRAINT CK_Hr_DocumentType_Category CHECK (Category IN ('IDENTITY', 'EDUCATION', 'REGISTRATION', 'EXPERIENCE', 'TRAINING', 'MEDICAL', 'VERIFICATION', 'OTHER'))
);
GO

-- Role-wise checklist: DesignationId NULL = required from every employee.
IF OBJECT_ID(N'dbo.Hr_DesignationDocument') IS NULL
CREATE TABLE dbo.Hr_DesignationDocument
(
    DesignationDocumentId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Hr_DesignationDocument PRIMARY KEY,
    CompanyId        INT       NOT NULL CONSTRAINT FK_Hr_DesignationDocument_Company REFERENCES dbo.CompanyMaster (CompanyId),
    DesignationId    INT       NULL CONSTRAINT FK_Hr_DesignationDocument_Designation REFERENCES dbo.Hr_Designation (DesignationId),
    DocumentTypeId   INT       NOT NULL CONSTRAINT FK_Hr_DesignationDocument_DocType REFERENCES dbo.Hr_DocumentType (DocumentTypeId),
    IsMandatory      BIT       NOT NULL CONSTRAINT DF_Hr_DesignationDocument_Mand DEFAULT (1),
    GraceDays        INT       NOT NULL CONSTRAINT DF_Hr_DesignationDocument_Grace DEFAULT (0),
    CreatedBy        INT       NULL,
    CreatedDate      DATETIME2 NOT NULL CONSTRAINT DF_Hr_DesignationDocument_Created DEFAULT (SYSDATETIME()),
    Designation_Key  AS (ISNULL(DesignationId, 0)) PERSISTED,
    CONSTRAINT UX_Hr_DesignationDocument UNIQUE (CompanyId, Designation_Key, DocumentTypeId)
);
GO

-- Employee number series per company.
IF OBJECT_ID(N'dbo.Hr_CodeSeries') IS NULL
CREATE TABLE dbo.Hr_CodeSeries
(
    CompanyId   INT           NOT NULL,
    SeriesCode  VARCHAR(20)   NOT NULL,
    Prefix      NVARCHAR(20)  NOT NULL,
    NextNumber  INT           NOT NULL,
    Padding     INT           NOT NULL CONSTRAINT DF_Hr_CodeSeries_Pad DEFAULT (5),
    CONSTRAINT PK_Hr_CodeSeries PRIMARY KEY (CompanyId, SeriesCode)
);
GO

EXEC dbo.usp_Dd_Describe 'Hr_Grade', NULL, N'Pay grades with the pay band of each';
EXEC dbo.usp_Dd_Describe 'Hr_Designation', NULL, N'Designations (job roles); RoleFamily drives the mandatory document checklist and appraisal templates';
EXEC dbo.usp_Dd_Describe 'Hr_Designation', 'RoleFamily', N'DOCTOR, NURSING, LAB, RADIOLOGY, PHARMACY, PARAMEDIC, ADMIN, SUPPORT';
EXEC dbo.usp_Dd_Describe 'Hr_EmploymentType', NULL, N'Permanent, probationer, fixed-term contract, trainee, resident ...';
EXEC dbo.usp_Dd_Describe 'Hr_DocumentType', NULL, N'Kinds of employee documents (SRS 3A): identity, education, council registration, experience, training, medical, verification';
EXEC dbo.usp_Dd_Describe 'Hr_DesignationDocument', NULL, N'Mandatory documents per designation; DesignationId NULL = required from all employees';
EXEC dbo.usp_Dd_Describe 'Hr_DesignationDocument', 'GraceDays', N'Days after joining the document may still be pending (0 = needed before joining is confirmed)';
EXEC dbo.usp_Dd_Describe 'Hr_CodeSeries', NULL, N'Number series (employee code) per company';
GO
