-- Employee master (SRS 3), family and nominees, lifecycle events, documents with verification (SRS 3A).

IF OBJECT_ID(N'dbo.Hr_Employee') IS NULL
CREATE TABLE dbo.Hr_Employee
(
    EmployeeId            INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Hr_Employee PRIMARY KEY,
    CompanyId             INT            NOT NULL CONSTRAINT FK_Hr_Employee_Company REFERENCES dbo.CompanyMaster (CompanyId),
    BranchId              INT            NOT NULL CONSTRAINT FK_Hr_Employee_Branch REFERENCES dbo.Branchmaster (BranchID),
    EmployeeCode          NVARCHAR(30)   NOT NULL,
    -- personal
    Title                 NVARCHAR(10)   NULL,
    FirstName             NVARCHAR(100)  NOT NULL,
    MiddleName            NVARCHAR(100)  NULL,
    LastName              NVARCHAR(100)  NULL,
    FullName              AS (LTRIM(RTRIM(CONCAT(FirstName, ' ', NULLIF(MiddleName, '') + ' ', LastName)))) PERSISTED,
    Gender                CHAR(1)        NULL CONSTRAINT CK_Hr_Employee_Gender CHECK (Gender IN ('M', 'F', 'O')),
    DateOfBirth           DATE           NULL,
    BloodGroup            VARCHAR(5)     NULL,
    MaritalStatus         CHAR(1)        NULL,
    Nationality           NVARCHAR(50)   NULL,
    PhotoPath             NVARCHAR(300)  NULL,
    PersonalEmail         NVARCHAR(200)  NULL,
    OfficialEmail         NVARCHAR(200)  NULL,
    Mobile                NVARCHAR(20)   NULL,
    AlternateMobile       NVARCHAR(20)   NULL,
    EmergencyContactName  NVARCHAR(150)  NULL,
    EmergencyContactRelation NVARCHAR(50) NULL,
    EmergencyContactPhone NVARCHAR(20)   NULL,
    CurrentAddress        NVARCHAR(500)  NULL,
    CurrentCity           NVARCHAR(100)  NULL,
    CurrentState          NVARCHAR(100)  NULL,
    CurrentPincode        NVARCHAR(10)   NULL,
    PermanentAddress      NVARCHAR(500)  NULL,
    PermanentCity         NVARCHAR(100)  NULL,
    PermanentState        NVARCHAR(100)  NULL,
    PermanentPincode      NVARCHAR(10)   NULL,
    -- identity (shown masked unless the user may see it)
    AadhaarNo             NVARCHAR(20)   NULL,
    PAN                   NVARCHAR(15)   NULL,
    PassportNo            NVARCHAR(20)   NULL,
    PassportExpiry        DATE           NULL,
    -- statutory
    UAN                   NVARCHAR(20)   NULL,
    PFNumber              NVARCHAR(30)   NULL,
    ESICNumber            NVARCHAR(20)   NULL,
    IsPFApplicable        BIT            NOT NULL CONSTRAINT DF_Hr_Employee_PF DEFAULT (1),
    IsESIApplicable       BIT            NOT NULL CONSTRAINT DF_Hr_Employee_ESI DEFAULT (0),
    IsEPSEligible         BIT            NOT NULL CONSTRAINT DF_Hr_Employee_EPS DEFAULT (1),
    PTState               NVARCHAR(100)  NULL,
    LWFState              NVARCHAR(100)  NULL,
    TaxRegime             CHAR(1)        NOT NULL CONSTRAINT DF_Hr_Employee_Regime DEFAULT ('N') CONSTRAINT CK_Hr_Employee_Regime CHECK (TaxRegime IN ('O', 'N')),
    -- employment
    DepartmentId          INT            NULL CONSTRAINT FK_Hr_Employee_Dept REFERENCES dbo.DepartmentMaster (DeptId),
    SubDepartment         NVARCHAR(100)  NULL,
    DesignationId         INT            NULL CONSTRAINT FK_Hr_Employee_Designation REFERENCES dbo.Hr_Designation (DesignationId),
    GradeId               INT            NULL CONSTRAINT FK_Hr_Employee_Grade REFERENCES dbo.Hr_Grade (GradeId),
    EmploymentTypeId      INT            NULL CONSTRAINT FK_Hr_Employee_Type REFERENCES dbo.Hr_EmploymentType (EmploymentTypeId),
    ReportingManagerId    INT            NULL CONSTRAINT FK_Hr_Employee_Manager REFERENCES dbo.Hr_Employee (EmployeeId),
    DateOfJoining         DATE           NULL,
    ProbationEndDate      DATE           NULL,
    ConfirmationDate      DATE           NULL,
    ContractEndDate       DATE           NULL,
    NoticePeriodDays      INT            NOT NULL CONSTRAINT DF_Hr_Employee_Notice DEFAULT (30),
    Status                VARCHAR(12)    NOT NULL CONSTRAINT DF_Hr_Employee_Status DEFAULT ('ONBOARDING'),
    DocGraceUntil         DATE           NULL,
    DateOfExit            DATE           NULL,
    ExitReason            NVARCHAR(200)  NULL,
    -- clinical credentials
    Qualification         NVARCHAR(200)  NULL,
    Specialisation        NVARCHAR(150)  NULL,
    CouncilName           NVARCHAR(150)  NULL,
    RegistrationNo        NVARCHAR(50)   NULL,
    RegistrationExpiry    DATE           NULL,
    -- payroll placeholders (used from Phase 3)
    PayMode               CHAR(1)        NOT NULL CONSTRAINT DF_Hr_Employee_PayMode DEFAULT ('B') CONSTRAINT CK_Hr_Employee_PayMode CHECK (PayMode IN ('B', 'C', 'Q')),
    BankName              NVARCHAR(100)  NULL,
    BankAccountNo         NVARCHAR(30)   NULL,
    IFSC                  NVARCHAR(15)   NULL,
    AccountHolderName     NVARCHAR(150)  NULL,
    CostCentre            NVARCHAR(50)   NULL,
    -- links to logins
    HrUserId              INT            NULL CONSTRAINT FK_Hr_Employee_User REFERENCES dbo.Users (Id),
    Ecare_UserId          INT            NULL,
    CentralUserID         BIGINT         NULL,
    IsActive              BIT            NOT NULL CONSTRAINT DF_Hr_Employee_IsActive DEFAULT (1),
    CreatedBy             INT            NULL,
    CreatedDate           DATETIME2      NOT NULL CONSTRAINT DF_Hr_Employee_Created DEFAULT (SYSDATETIME()),
    ModifiedBy            INT            NULL,
    ModifiedDate          DATETIME2      NULL,
    RowVer                ROWVERSION,
    CONSTRAINT UX_Hr_Employee_Code UNIQUE (CompanyId, EmployeeCode),
    CONSTRAINT CK_Hr_Employee_Status CHECK (Status IN ('ONBOARDING', 'PROBATION', 'CONFIRMED', 'NOTICE', 'EXITED'))
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Hr_Employee_Branch_Status')
    CREATE INDEX IX_Hr_Employee_Branch_Status ON dbo.Hr_Employee (CompanyId, BranchId, Status) INCLUDE (DepartmentId, DesignationId);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_Hr_Employee_HrUser')
    CREATE UNIQUE INDEX UX_Hr_Employee_HrUser ON dbo.Hr_Employee (HrUserId) WHERE HrUserId IS NOT NULL;
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_Hr_Employee_EcareUser')
    CREATE UNIQUE INDEX UX_Hr_Employee_EcareUser ON dbo.Hr_Employee (Ecare_UserId) WHERE Ecare_UserId IS NOT NULL;
GO

IF OBJECT_ID(N'dbo.Hr_EmployeeFamily') IS NULL
CREATE TABLE dbo.Hr_EmployeeFamily
(
    FamilyMemberId       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Hr_EmployeeFamily PRIMARY KEY,
    EmployeeId           INT            NOT NULL CONSTRAINT FK_Hr_EmployeeFamily_Employee REFERENCES dbo.Hr_Employee (EmployeeId),
    Name                 NVARCHAR(150)  NOT NULL,
    Relation             NVARCHAR(30)   NOT NULL,
    DateOfBirth          DATE           NULL,
    Gender               CHAR(1)        NULL,
    Mobile               NVARCHAR(20)   NULL,
    IsDependent          BIT            NOT NULL CONSTRAINT DF_Hr_EmployeeFamily_Dep DEFAULT (0),
    PFNomineeShare       DECIMAL(5,2)   NULL,
    GratuityNomineeShare DECIMAL(5,2)   NULL,
    CreatedBy            INT            NULL,
    CreatedDate          DATETIME2      NOT NULL CONSTRAINT DF_Hr_EmployeeFamily_Created DEFAULT (SYSDATETIME())
);
GO

IF OBJECT_ID(N'dbo.Hr_EmployeeEvent') IS NULL
CREATE TABLE dbo.Hr_EmployeeEvent
(
    EventId              INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Hr_EmployeeEvent PRIMARY KEY,
    EmployeeId           INT            NOT NULL CONSTRAINT FK_Hr_EmployeeEvent_Employee REFERENCES dbo.Hr_Employee (EmployeeId),
    EventType            VARCHAR(20)    NOT NULL,
    EffectiveDate        DATE           NOT NULL,
    FromBranchId         INT            NULL,
    ToBranchId           INT            NULL,
    FromDepartmentId     INT            NULL,
    ToDepartmentId       INT            NULL,
    FromDesignationId    INT            NULL,
    ToDesignationId      INT            NULL,
    FromGradeId          INT            NULL,
    ToGradeId            INT            NULL,
    FromManagerId        INT            NULL,
    ToManagerId          INT            NULL,
    FromEmploymentTypeId INT            NULL,
    ToEmploymentTypeId   INT            NULL,
    FromStatus           VARCHAR(12)    NULL,
    ToStatus             VARCHAR(12)    NULL,
    Remarks              NVARCHAR(500)  NULL,
    CreatedBy            INT            NULL,
    CreatedDate          DATETIME2      NOT NULL CONSTRAINT DF_Hr_EmployeeEvent_Created DEFAULT (SYSDATETIME()),
    CONSTRAINT CK_Hr_EmployeeEvent_Type CHECK (EventType IN ('CREATED', 'JOINED', 'CONFIRMED', 'PROMOTION', 'TRANSFER', 'REDESIGNATION',
                                                             'MANAGER_CHANGE', 'TYPE_CHANGE', 'NOTICE', 'EXITED', 'GRACE'))
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Hr_EmployeeEvent_Employee')
    CREATE INDEX IX_Hr_EmployeeEvent_Employee ON dbo.Hr_EmployeeEvent (EmployeeId, EffectiveDate);
GO

IF OBJECT_ID(N'dbo.Hr_EmployeeDocument') IS NULL
CREATE TABLE dbo.Hr_EmployeeDocument
(
    EmployeeDocumentId  INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Hr_EmployeeDocument PRIMARY KEY,
    EmployeeId          INT            NOT NULL CONSTRAINT FK_Hr_EmployeeDocument_Employee REFERENCES dbo.Hr_Employee (EmployeeId),
    DocumentTypeId      INT            NOT NULL CONSTRAINT FK_Hr_EmployeeDocument_DocType REFERENCES dbo.Hr_DocumentType (DocumentTypeId),
    DocumentNo          NVARCHAR(60)   NULL,
    IssuedBy            NVARCHAR(150)  NULL,
    IssueDate           DATE           NULL,
    ExpiryDate          DATE           NULL,
    FileName            NVARCHAR(260)  NULL,
    StoredFile          NVARCHAR(100)  NULL,
    ContentType         NVARCHAR(100)  NULL,
    FileSize            INT            NULL,
    Status              CHAR(1)        NOT NULL CONSTRAINT DF_Hr_EmployeeDocument_Status DEFAULT ('P'),
    VerificationMethod  VARCHAR(20)    NULL,
    VerificationRemarks NVARCHAR(500)  NULL,
    VerifiedBy          INT            NULL,
    VerifiedDate        DATETIME2      NULL,
    IsCurrent           BIT            NOT NULL CONSTRAINT DF_Hr_EmployeeDocument_Current DEFAULT (1),
    UploadedBy          INT            NULL,
    UploadedDate        DATETIME2      NOT NULL CONSTRAINT DF_Hr_EmployeeDocument_Uploaded DEFAULT (SYSDATETIME()),
    CONSTRAINT CK_Hr_EmployeeDocument_Status CHECK (Status IN ('P', 'V', 'R', 'W')),
    CONSTRAINT CK_Hr_EmployeeDocument_Method CHECK (VerificationMethod IS NULL OR VerificationMethod IN
        ('ORIGINAL_SEEN', 'COUNCIL_REGISTER', 'UNIVERSITY', 'PREV_EMPLOYER', 'BGV_AGENCY', 'DIGILOCKER', 'WAIVED'))
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Hr_EmployeeDocument_Employee')
    CREATE INDEX IX_Hr_EmployeeDocument_Employee ON dbo.Hr_EmployeeDocument (EmployeeId, DocumentTypeId, IsCurrent);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Hr_EmployeeDocument_Status')
    CREATE INDEX IX_Hr_EmployeeDocument_Status ON dbo.Hr_EmployeeDocument (Status, IsCurrent) INCLUDE (EmployeeId, ExpiryDate);
GO

EXEC dbo.usp_Dd_Describe 'Hr_Employee', NULL, N'Employee master: one row per person employed (SRS 3). System of record for people.';
EXEC dbo.usp_Dd_Describe 'Hr_Employee', 'Status', N'ONBOARDING (created, not joined) > PROBATION (joined) > CONFIRMED; NOTICE; EXITED';
EXEC dbo.usp_Dd_Describe 'Hr_Employee', 'DocGraceUntil', N'Joining allowed with mandatory documents pending until this date (HR head approval)';
EXEC dbo.usp_Dd_Describe 'Hr_Employee', 'TaxRegime', N'O = old regime, N = new regime';
EXEC dbo.usp_Dd_Describe 'Hr_Employee', 'PayMode', N'B = bank transfer, C = cash, Q = cheque';
EXEC dbo.usp_Dd_Describe 'Hr_Employee', 'HrUserId', N'Login of this employee in eMediHROne+ (Users.Id)';
EXEC dbo.usp_Dd_Describe 'Hr_Employee', 'Ecare_UserId', N'Login of this employee in ecare360plus (Dev_EMR Users.Id)';
EXEC dbo.usp_Dd_Describe 'Hr_EmployeeFamily', NULL, N'Family members, dependants and PF / gratuity nominees with their shares';
EXEC dbo.usp_Dd_Describe 'Hr_EmployeeEvent', NULL, N'Lifecycle history: joining, confirmation, promotion, transfer, redesignation, manager change, exit';
EXEC dbo.usp_Dd_Describe 'Hr_EmployeeDocument', NULL, N'Employee documents and their verification (SRS 3A). A renewal adds a new current row; old rows keep IsCurrent = 0.';
EXEC dbo.usp_Dd_Describe 'Hr_EmployeeDocument', 'Status', N'P = pending verification, V = verified, R = rejected, W = waived. Expired is derived from ExpiryDate.';
EXEC dbo.usp_Dd_Describe 'Hr_EmployeeDocument', 'StoredFile', N'Name of the encrypted file in the document store (not the original file name)';
GO
