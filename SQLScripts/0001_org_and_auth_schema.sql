-- Organisation and access structure: same tables, columns and keys as ecare360plus (Dev_EMR), so the two products
-- share one model of company -> branch -> department and user -> branch -> role -> menu/page/control permission.
-- Users carries Ecare_UserId (link to the ecare360plus login) and CentralUserID (single sign-on, SRS 15A).

-- Adds or updates an MS_Description (table, or column when @Column is given); scripts stay re-runnable.
CREATE OR ALTER PROCEDURE dbo.usp_Dd_Describe @Table SYSNAME, @Column SYSNAME = NULL, @Text NVARCHAR(3750)
AS
BEGIN
    SET NOCOUNT ON;
    IF @Column IS NULL
    BEGIN
        IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('dbo.' + @Table) AND minor_id = 0 AND name = 'MS_Description')
            EXEC sys.sp_updateextendedproperty 'MS_Description', @Text, 'SCHEMA', 'dbo', 'TABLE', @Table;
        ELSE
            EXEC sys.sp_addextendedproperty 'MS_Description', @Text, 'SCHEMA', 'dbo', 'TABLE', @Table;
    END
    ELSE
    BEGIN
        IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('dbo.' + @Table)
                     AND minor_id = COLUMNPROPERTY(OBJECT_ID('dbo.' + @Table), @Column, 'ColumnId') AND name = 'MS_Description')
            EXEC sys.sp_updateextendedproperty 'MS_Description', @Text, 'SCHEMA', 'dbo', 'TABLE', @Table, 'COLUMN', @Column;
        ELSE
            EXEC sys.sp_addextendedproperty 'MS_Description', @Text, 'SCHEMA', 'dbo', 'TABLE', @Table, 'COLUMN', @Column;
    END
END
GO

IF OBJECT_ID(N'dbo.CompanyMaster') IS NULL
CREATE TABLE dbo.CompanyMaster
(
    CompanyId           INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_CompanyMaster PRIMARY KEY,
    CompanyCode         NVARCHAR(50)   NOT NULL,
    CompanyName         NVARCHAR(200)  NOT NULL,
    LegalName           NVARCHAR(200)  NULL,
    RegistrationNumber  NVARCHAR(50)   NULL,
    GSTIN               NVARCHAR(50)   NULL,
    PAN                 NVARCHAR(50)   NULL,
    Email               NVARCHAR(200)  NULL,
    Phone               NVARCHAR(50)   NULL,
    Website             NVARCHAR(200)  NULL,
    LogoPath            NVARCHAR(500)  NULL,
    Address             NVARCHAR(500)  NULL,
    Country             NVARCHAR(100)  NULL,
    State               NVARCHAR(100)  NULL,
    City                NVARCHAR(100)  NULL,
    Pincode             NVARCHAR(20)   NULL,
    IsActive            BIT            NOT NULL CONSTRAINT DF_CompanyMaster_IsActive DEFAULT (1),
    CreatedBy           INT            NULL,
    CreatedDate         DATETIME2      NOT NULL CONSTRAINT DF_CompanyMaster_CreatedDate DEFAULT (SYSUTCDATETIME()),
    ModifiedBy          INT            NULL,
    ModifiedDate        DATETIME2      NULL,
    ValidFrom           DATE           NOT NULL CONSTRAINT DF_CompanyMaster_ValidFrom DEFAULT (CONVERT(DATE, GETDATE())),
    ValidTo             DATE           NOT NULL CONSTRAINT DF_CompanyMaster_ValidTo DEFAULT (DATEADD(YEAR, 1, CONVERT(DATE, GETDATE()))),
    HfrSameForAllBranches BIT          NOT NULL CONSTRAINT DF_CompanyMaster_Hfr DEFAULT (0)
);
GO

IF OBJECT_ID(N'dbo.Branchmaster') IS NULL
CREATE TABLE dbo.Branchmaster
(
    BranchID        INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Branchmaster PRIMARY KEY,
    BranchName      NVARCHAR(150)  NOT NULL,
    BranchCode      NVARCHAR(50)   NOT NULL,
    Country         NVARCHAR(100)  NULL,
    State           NVARCHAR(100)  NULL,
    City            NVARCHAR(100)  NULL,
    Address         NVARCHAR(250)  NULL,
    Pincode         NVARCHAR(20)   NULL,
    IsHOBranch      BIT            NOT NULL CONSTRAINT DF_Branchmaster_IsHO DEFAULT (0),
    IsActive        BIT            NOT NULL CONSTRAINT DF_Branchmaster_IsActive DEFAULT (1),
    CreatedBy       INT            NULL,
    CreatedDate     DATETIME2      NOT NULL CONSTRAINT DF_Branchmaster_CreatedDate DEFAULT (SYSUTCDATETIME()),
    ModifiedBy      INT            NULL,
    ModifiedDate    DATETIME2      NULL,
    CompanyId       INT            NOT NULL CONSTRAINT DF_Branchmaster_CompanyId DEFAULT (1)
                    CONSTRAINT FK_Branchmaster_Company REFERENCES dbo.CompanyMaster (CompanyId),
    IsLab           BIT            NOT NULL CONSTRAINT DF_Branchmaster_IsLab DEFAULT (0),
    Latitude        DECIMAL(9,6)   NULL,
    Longitude       DECIMAL(9,6)   NULL,
    GeofenceRadiusM INT            NULL,
    HfrId           NVARCHAR(30)   NULL
);
GO

IF OBJECT_ID(N'dbo.DepartmentMaster') IS NULL
CREATE TABLE dbo.DepartmentMaster
(
    DeptId       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DepartmentMaster PRIMARY KEY,
    DeptCode     NVARCHAR(20)   NOT NULL,
    DeptName     NVARCHAR(150)  NOT NULL,
    DeptType     NVARCHAR(20)   NOT NULL,
    IsActive     BIT            NOT NULL CONSTRAINT DF_DepartmentMaster_IsActive DEFAULT (1),
    CreatedBy    INT            NULL,
    CreatedDate  DATETIME       NOT NULL CONSTRAINT DF_DepartmentMaster_CreatedDate DEFAULT (GETDATE()),
    ModifiedBy   INT            NULL,
    ModifiedDate DATETIME       NULL,
    CompanyId    INT            NOT NULL CONSTRAINT DF_DepartmentMaster_CompanyId DEFAULT (1)
);
GO

IF OBJECT_ID(N'dbo.Users') IS NULL
CREATE TABLE dbo.Users
(
    Id                   INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Users PRIMARY KEY,
    Username             NVARCHAR(100)  NOT NULL,
    Email                NVARCHAR(200)  NULL,
    PasswordHash         NVARCHAR(255)  NOT NULL,
    Salt                 NVARCHAR(255)  NULL,
    FirstName            NVARCHAR(100)  NULL,
    LastName             NVARCHAR(100)  NULL,
    PhoneNumber          NVARCHAR(20)   NULL,
    FullName             NVARCHAR(200)  NULL,
    IsActive             BIT            NOT NULL CONSTRAINT DF_Users_IsActive DEFAULT (1),
    IsLockedOut          BIT            NOT NULL CONSTRAINT DF_Users_IsLockedOut DEFAULT (0),
    FailedLoginAttempts  INT            NOT NULL CONSTRAINT DF_Users_Failed DEFAULT (0),
    LastLoginDate        DATETIME2      NULL,
    CreatedDate          DATETIME2      NOT NULL CONSTRAINT DF_Users_CreatedDate DEFAULT (SYSUTCDATETIME()),
    LastModifiedDate     DATETIME2      NULL,
    MustChangePassword   BIT            NOT NULL CONSTRAINT DF_Users_MustChange DEFAULT (0),
    PasswordLastChanged  DATETIME2      NULL,
    RequiresMFA          BIT            NOT NULL CONSTRAINT DF_Users_MFA DEFAULT (0),
    ProfilePicturePath   NVARCHAR(300)  NULL,
    CompanyId            INT            NOT NULL CONSTRAINT DF_Users_CompanyId DEFAULT (1)
                         CONSTRAINT FK_Users_Company REFERENCES dbo.CompanyMaster (CompanyId),
    DateOfJoining        DATETIME       NULL,
    DateOfBirth          DATETIME       NULL,
    Permission_Version   INT            NOT NULL CONSTRAINT DF_Users_PermVer DEFAULT (1),
    IsSuperAdmin         BIT            NOT NULL CONSTRAINT DF_Users_SuperAdmin DEFAULT (0),
    Lockout_Until        DATETIME2(0)   NULL,
    User_Type            CHAR(1)        NOT NULL CONSTRAINT DF_Users_UserType DEFAULT ('U'),
    ReportsToUserId      INT            NULL CONSTRAINT FK_Users_ReportsTo REFERENCES dbo.Users (Id),
    CentralUserID        BIGINT         NULL,
    Ecare_UserId         INT            NULL,
    Source               CHAR(1)        NOT NULL CONSTRAINT DF_Users_Source DEFAULT ('H')
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_Users_Username')
    CREATE UNIQUE INDEX UX_Users_Username ON dbo.Users (Username);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Users_Email')
    CREATE INDEX IX_Users_Email ON dbo.Users (Email);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_Users_EcareUser')
    CREATE UNIQUE INDEX UX_Users_EcareUser ON dbo.Users (Ecare_UserId) WHERE Ecare_UserId IS NOT NULL;
GO

IF OBJECT_ID(N'dbo.roles') IS NULL
CREATE TABLE dbo.roles
(
    Id               INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_roles PRIMARY KEY,
    Name             NVARCHAR(100) NOT NULL,
    Description      NVARCHAR(255) NULL,
    IsSystemRole     BIT           NOT NULL CONSTRAINT DF_roles_IsSystem DEFAULT (0),
    CreatedDate      DATETIME2     NOT NULL CONSTRAINT DF_roles_CreatedDate DEFAULT (SYSUTCDATETIME()),
    LastModifiedDate DATETIME2     NULL,
    IconClass        NVARCHAR(100) NULL,
    CompanyId        INT           NOT NULL CONSTRAINT DF_roles_CompanyId DEFAULT (1)
                     CONSTRAINT FK_roles_Company REFERENCES dbo.CompanyMaster (CompanyId)
);
GO

IF OBJECT_ID(N'dbo.Userroles') IS NULL
CREATE TABLE dbo.Userroles
(
    Id           INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Userroles PRIMARY KEY,
    UserId       INT       NOT NULL CONSTRAINT FK_Userroles_Users REFERENCES dbo.Users (Id),
    RoleId       INT       NOT NULL CONSTRAINT FK_Userroles_roles REFERENCES dbo.roles (Id),
    IsActive     BIT       NOT NULL CONSTRAINT DF_Userroles_IsActive DEFAULT (1),
    AssignedDate DATETIME2 NOT NULL CONSTRAINT DF_Userroles_Assigned DEFAULT (SYSUTCDATETIME()),
    AssignedBy   INT       NULL,
    CreatedBy    INT       NULL,
    CreatedDate  DATETIME2 NOT NULL CONSTRAINT DF_Userroles_CreatedDate DEFAULT (SYSUTCDATETIME()),
    ModifiedBy   INT       NULL,
    ModifiedDate DATETIME2 NULL,
    Branch_ID    INT       NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Userroles_User_Role')
    CREATE INDEX IX_Userroles_User_Role ON dbo.Userroles (UserId, RoleId);
GO

IF OBJECT_ID(N'dbo.UserBranches') IS NULL
CREATE TABLE dbo.UserBranches
(
    Id           INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_UserBranches PRIMARY KEY,
    UserId       INT          NOT NULL CONSTRAINT FK_UserBranches_Users REFERENCES dbo.Users (Id),
    BranchID     INT          NOT NULL CONSTRAINT FK_UserBranches_Branch REFERENCES dbo.Branchmaster (BranchID),
    IsActive     BIT          NOT NULL CONSTRAINT DF_UserBranches_IsActive DEFAULT (1),
    CreatedBy    INT          NULL,
    CreatedDate  DATETIME2    NOT NULL CONSTRAINT DF_UserBranches_CreatedDate DEFAULT (SYSUTCDATETIME()),
    ModifiedBy   INT          NULL,
    ModifiedDate DATETIME2    NULL,
    EmployeeCode NVARCHAR(50) NULL,
    CompanyId    INT          NOT NULL CONSTRAINT DF_UserBranches_CompanyId DEFAULT (1)
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_UserBranches_User_Branch')
    CREATE INDEX IX_UserBranches_User_Branch ON dbo.UserBranches (UserId, BranchID);
GO

IF OBJECT_ID(N'dbo.MenuMaster') IS NULL
CREATE TABLE dbo.MenuMaster
(
    Menu_ID        INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MenuMaster PRIMARY KEY,
    CompanyId      INT           NOT NULL CONSTRAINT DF_MenuMaster_CompanyId DEFAULT (1),
    Parent_Menu_ID INT           NULL CONSTRAINT FK_MenuMaster_Parent REFERENCES dbo.MenuMaster (Menu_ID),
    Menu_Type      VARCHAR(10)   NOT NULL,
    Menu_Code      NVARCHAR(100) NOT NULL,
    Title          NVARCHAR(150) NOT NULL,
    Icon           NVARCHAR(100) NULL,
    Sort_Order     INT           NOT NULL CONSTRAINT DF_MenuMaster_Sort DEFAULT (0),
    IsActive       BIT           NOT NULL CONSTRAINT DF_MenuMaster_IsActive DEFAULT (1),
    CreatedBy      INT           NULL,
    CreatedDate    DATETIME2     NOT NULL CONSTRAINT DF_MenuMaster_CreatedDate DEFAULT (GETDATE()),
    ModifiedBy     INT           NULL,
    ModifiedDate   DATETIME2     NULL,
    CONSTRAINT CK_MenuMaster_Type CHECK (Menu_Type IN ('NAV', 'MENU', 'SUBMENU'))
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_MenuMaster_Code')
    CREATE UNIQUE INDEX UX_MenuMaster_Code ON dbo.MenuMaster (Menu_Code, CompanyId);
GO

IF OBJECT_ID(N'dbo.PageMaster') IS NULL
CREATE TABLE dbo.PageMaster
(
    Page_ID      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PageMaster PRIMARY KEY,
    CompanyId    INT           NOT NULL CONSTRAINT DF_PageMaster_CompanyId DEFAULT (1),
    Menu_ID      INT           NULL CONSTRAINT FK_PageMaster_Menu REFERENCES dbo.MenuMaster (Menu_ID),
    Page_Code    NVARCHAR(150) NOT NULL,
    Title        NVARCHAR(150) NOT NULL,
    Controller   NVARCHAR(100) NOT NULL,
    Action       NVARCHAR(100) NOT NULL,
    Area         NVARCHAR(100) NULL,
    Show_In_Menu BIT           NOT NULL CONSTRAINT DF_PageMaster_Show DEFAULT (1),
    Sort_Order   INT           NOT NULL CONSTRAINT DF_PageMaster_Sort DEFAULT (0),
    IsActive     BIT           NOT NULL CONSTRAINT DF_PageMaster_IsActive DEFAULT (1),
    CreatedBy    INT           NULL,
    CreatedDate  DATETIME2     NOT NULL CONSTRAINT DF_PageMaster_CreatedDate DEFAULT (GETDATE()),
    ModifiedBy   INT           NULL,
    ModifiedDate DATETIME2     NULL,
    Icon         NVARCHAR(100) NULL,
    Route_Values NVARCHAR(200) NULL,
    Link_Target  NVARCHAR(20)  NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_PageMaster_Code')
    CREATE UNIQUE INDEX UX_PageMaster_Code ON dbo.PageMaster (Page_Code, CompanyId);
GO

IF OBJECT_ID(N'dbo.PageControlMaster') IS NULL
CREATE TABLE dbo.PageControlMaster
(
    Control_ID   INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_PageControlMaster PRIMARY KEY,
    Page_ID      INT           NOT NULL CONSTRAINT FK_PageControlMaster_Page REFERENCES dbo.PageMaster (Page_ID),
    Control_Code VARCHAR(30)   NOT NULL,
    Title        NVARCHAR(150) NOT NULL,
    Sort_Order   INT           NOT NULL CONSTRAINT DF_PageControlMaster_Sort DEFAULT (0),
    IsActive     BIT           NOT NULL CONSTRAINT DF_PageControlMaster_IsActive DEFAULT (1),
    CreatedBy    INT           NULL,
    CreatedDate  DATETIME2     NOT NULL CONSTRAINT DF_PageControlMaster_CreatedDate DEFAULT (GETDATE()),
    ModifiedBy   INT           NULL,
    ModifiedDate DATETIME2     NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_PageControlMaster_PageCode')
    CREATE UNIQUE INDEX UX_PageControlMaster_PageCode ON dbo.PageControlMaster (Page_ID, Control_Code);
GO

IF OBJECT_ID(N'dbo.RolePermission') IS NULL
CREATE TABLE dbo.RolePermission
(
    RolePermission_ID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_RolePermission PRIMARY KEY,
    Role_ID      INT            NOT NULL CONSTRAINT FK_RolePermission_Role REFERENCES dbo.roles (Id),
    Menu_ID      INT            NULL CONSTRAINT FK_RolePermission_Menu REFERENCES dbo.MenuMaster (Menu_ID),
    Page_ID      INT            NULL CONSTRAINT FK_RolePermission_Page REFERENCES dbo.PageMaster (Page_ID),
    Control_ID   INT            NULL CONSTRAINT FK_RolePermission_Control REFERENCES dbo.PageControlMaster (Control_ID),
    Branch_ID    INT            NULL,
    Permission   CHAR(1)        NOT NULL CONSTRAINT CK_RolePermission_Permission CHECK (Permission IN ('A', 'D')),
    CompanyId    INT            NOT NULL CONSTRAINT DF_RolePermission_CompanyId DEFAULT (1),
    Reason       NVARCHAR(500)  NULL,
    CreatedBy    INT            NULL,
    CreatedDate  DATETIME2      NOT NULL CONSTRAINT DF_RolePermission_CreatedDate DEFAULT (GETDATE()),
    ModifiedBy   INT            NULL,
    ModifiedDate DATETIME2      NULL,
    Menu_Key     AS (ISNULL(Menu_ID, 0)) PERSISTED,
    Page_Key     AS (ISNULL(Page_ID, 0)) PERSISTED,
    Control_Key  AS (ISNULL(Control_ID, 0)) PERSISTED,
    Branch_Key   AS (ISNULL(Branch_ID, 0)) PERSISTED
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_RolePermission_Grant')
    CREATE UNIQUE INDEX UX_RolePermission_Grant ON dbo.RolePermission (Role_ID, Menu_Key, Page_Key, Control_Key, Branch_Key);
GO

IF OBJECT_ID(N'dbo.UserPermission') IS NULL
CREATE TABLE dbo.UserPermission
(
    UserPermission_ID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_UserPermission PRIMARY KEY,
    User_ID      INT            NOT NULL CONSTRAINT FK_UserPermission_User REFERENCES dbo.Users (Id),
    Menu_ID      INT            NULL CONSTRAINT FK_UserPermission_Menu REFERENCES dbo.MenuMaster (Menu_ID),
    Page_ID      INT            NULL CONSTRAINT FK_UserPermission_Page REFERENCES dbo.PageMaster (Page_ID),
    Control_ID   INT            NULL CONSTRAINT FK_UserPermission_Control REFERENCES dbo.PageControlMaster (Control_ID),
    Branch_ID    INT            NULL,
    Permission   CHAR(1)        NOT NULL CONSTRAINT CK_UserPermission_Permission CHECK (Permission IN ('A', 'D')),
    Reason       NVARCHAR(500)  NULL,
    CreatedBy    INT            NULL,
    CreatedDate  DATETIME2      NOT NULL CONSTRAINT DF_UserPermission_CreatedDate DEFAULT (GETDATE()),
    ModifiedBy   INT            NULL,
    ModifiedDate DATETIME2      NULL,
    Menu_Key     AS (ISNULL(Menu_ID, 0)) PERSISTED,
    Page_Key     AS (ISNULL(Page_ID, 0)) PERSISTED,
    Control_Key  AS (ISNULL(Control_ID, 0)) PERSISTED,
    Branch_Key   AS (ISNULL(Branch_ID, 0)) PERSISTED
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_UserPermission_Grant')
    CREATE UNIQUE INDEX UX_UserPermission_Grant ON dbo.UserPermission (User_ID, Menu_Key, Page_Key, Control_Key, Branch_Key);
GO

IF OBJECT_ID(N'dbo.AuditLog') IS NULL
CREATE TABLE dbo.AuditLog
(
    AuditLogId  BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_AuditLog PRIMARY KEY,
    CompanyId   INT            NULL,
    UserId      INT            NULL,
    Category    VARCHAR(30)    NOT NULL,
    Action      NVARCHAR(100)  NOT NULL,
    Entity      NVARCHAR(100)  NULL,
    EntityId    NVARCHAR(50)   NULL,
    Details     NVARCHAR(MAX)  NULL,
    IpAddress   NVARCHAR(50)   NULL,
    CreatedDate DATETIME2      NOT NULL CONSTRAINT DF_AuditLog_CreatedDate DEFAULT (SYSDATETIME())
);
GO

-- Descriptions for the data dictionary
EXEC dbo.usp_Dd_Describe 'CompanyMaster', NULL, N'Companies (tenants). Mirrors ecare360plus CompanyMaster; synced from it when bundled.';
EXEC dbo.usp_Dd_Describe 'Branchmaster', NULL, N'Branches of a company. Mirrors ecare360plus Branchmaster (same BranchID when synced).';
EXEC dbo.usp_Dd_Describe 'DepartmentMaster', NULL, N'Departments (OPD, LAB, IPD, support). Mirrors ecare360plus DepartmentMaster.';
EXEC dbo.usp_Dd_Describe 'Users', NULL, N'Application users (logins). Same structure as ecare360plus Users; Ecare_UserId links to the ecare360plus login.';
EXEC dbo.usp_Dd_Describe 'Users', 'Source', N'H = created in eMediHROne+, E = synced from ecare360plus';
EXEC dbo.usp_Dd_Describe 'Users', 'Ecare_UserId', N'Users.Id of the same person in ecare360plus (Dev_EMR)';
EXEC dbo.usp_Dd_Describe 'Users', 'CentralUserID', N'Global identity in the Central licence DB, for single sign-on (SRS 15A)';
EXEC dbo.usp_Dd_Describe 'roles', NULL, N'HR roles (HR Administrator, Payroll Processor, Department Head ...). Kept inside eMediHROne+ (SRS 15B).';
EXEC dbo.usp_Dd_Describe 'Userroles', NULL, N'Roles held by a user, optionally for one branch';
EXEC dbo.usp_Dd_Describe 'UserBranches', NULL, N'Branches a user may sign in to';
EXEC dbo.usp_Dd_Describe 'MenuMaster', NULL, N'Navigation tree: NAV (top bar) > MENU > SUBMENU';
EXEC dbo.usp_Dd_Describe 'PageMaster', NULL, N'Pages (screens), each under a menu; Page_Code is what code checks';
EXEC dbo.usp_Dd_Describe 'PageControlMaster', NULL, N'Actions on a page (VIEW, CREATE, EDIT, VERIFY ...)';
EXEC dbo.usp_Dd_Describe 'RolePermission', 'Permission', N'A = allow, D = deny';
EXEC dbo.usp_Dd_Describe 'RolePermission', NULL, N'Role grants at menu, page or control level, optionally for one branch';
EXEC dbo.usp_Dd_Describe 'UserPermission', NULL, N'Per-user overrides of the role grants';
EXEC dbo.usp_Dd_Describe 'AuditLog', NULL, N'Sign-in, change and access events';
GO
