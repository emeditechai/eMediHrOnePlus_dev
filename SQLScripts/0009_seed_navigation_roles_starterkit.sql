-- Seed: default company and branch (when the database is empty), the navigation / permission tree, the starter HR roles
-- (SRS 15B) and the HR starter kit per company (SRS 3A). Re-runnable: rows are matched by code or name.

IF NOT EXISTS (SELECT 1 FROM dbo.CompanyMaster)
BEGIN
    SET IDENTITY_INSERT dbo.CompanyMaster ON;
    INSERT dbo.CompanyMaster (CompanyId, CompanyCode, CompanyName, ValidFrom, ValidTo)
    VALUES (1, N'DEFAULT', N'Default Company', CAST(GETDATE() AS DATE), DATEADD(YEAR, 1, CAST(GETDATE() AS DATE)));
    SET IDENTITY_INSERT dbo.CompanyMaster OFF;
END
GO
IF NOT EXISTS (SELECT 1 FROM dbo.Branchmaster)
    INSERT dbo.Branchmaster (BranchName, BranchCode, IsHOBranch, CompanyId) VALUES (N'Head Office', N'HO', 1, 1);
GO

-- ── Navigation: NAV > MENU > pages > controls ──────────────────────────────────────────────────
DECLARE @menus TABLE (Code NVARCHAR(100), ParentCode NVARCHAR(100), MenuType VARCHAR(10), Title NVARCHAR(150), Icon NVARCHAR(100), Sort INT);
INSERT @menus VALUES
 (N'NAV_HOME',      NULL,           'NAV',  N'Dashboard',     N'bi-speedometer2', 10),
 (N'NAV_EMPLOYEE',  NULL,           'NAV',  N'Employees',     N'bi-people-fill', 20),
 (N'NAV_MASTERS',   NULL,           'NAV',  N'Masters',       N'bi-database-gear', 30),
 (N'NAV_REPORTS',   NULL,           'NAV',  N'Reports',       N'bi-bar-chart-line-fill', 40),
 (N'NAV_SETTINGS',  NULL,           'NAV',  N'Settings',      N'bi-gear-fill', 90),
 (N'MNU_ORG',       N'NAV_SETTINGS','MENU', N'Organisation',  N'bi-building', 10),
 (N'MNU_SECURITY',  N'NAV_SETTINGS','MENU', N'Security',      N'bi-shield-lock', 20),
 (N'MNU_INTEGRATION',N'NAV_SETTINGS','MENU',N'Integration',   N'bi-arrow-left-right', 30);

MERGE dbo.MenuMaster t USING (SELECT * FROM @menus WHERE ParentCode IS NULL) s ON t.Menu_Code = s.Code AND t.CompanyId = 1
WHEN MATCHED THEN UPDATE SET Title = s.Title, Icon = s.Icon, Sort_Order = s.Sort, Menu_Type = s.MenuType, IsActive = 1
WHEN NOT MATCHED THEN INSERT (CompanyId, Menu_Type, Menu_Code, Title, Icon, Sort_Order) VALUES (1, s.MenuType, s.Code, s.Title, s.Icon, s.Sort);

MERGE dbo.MenuMaster t
USING (SELECT m.*, p.Menu_ID AS ParentId FROM @menus m JOIN dbo.MenuMaster p ON p.Menu_Code = m.ParentCode AND p.CompanyId = 1) s
ON t.Menu_Code = s.Code AND t.CompanyId = 1
WHEN MATCHED THEN UPDATE SET Title = s.Title, Icon = s.Icon, Sort_Order = s.Sort, Menu_Type = s.MenuType, Parent_Menu_ID = s.ParentId, IsActive = 1
WHEN NOT MATCHED THEN INSERT (CompanyId, Parent_Menu_ID, Menu_Type, Menu_Code, Title, Icon, Sort_Order) VALUES (1, s.ParentId, s.MenuType, s.Code, s.Title, s.Icon, s.Sort);

DECLARE @pages TABLE (Code NVARCHAR(150), MenuCode NVARCHAR(100), Title NVARCHAR(150), Controller NVARCHAR(100), Action NVARCHAR(100), Icon NVARCHAR(100), Sort INT);
INSERT @pages VALUES
 (N'HR_DASHBOARD',        N'NAV_HOME',        N'HR Dashboard',            N'Dashboard',   N'Index',           N'bi-speedometer2', 10),
 (N'HR_EMPLOYEES',        N'NAV_EMPLOYEE',    N'Employee Master',         N'Employees',   N'Index',           N'bi-person-vcard', 10),
 (N'HR_DOC_VERIFY',       N'NAV_EMPLOYEE',    N'Document Verification',   N'Documents',   N'Index',           N'bi-patch-check', 20),
 (N'HR_EMP_ONBOARD_ECARE',N'NAV_EMPLOYEE',    N'Create from ecare360plus Users', N'Integration', N'Unlinked', N'bi-person-plus', 30),
 (N'HR_MST_DESIGNATION',  N'NAV_MASTERS',     N'Designations',            N'Masters',     N'Designations',    N'bi-award', 10),
 (N'HR_MST_GRADE',        N'NAV_MASTERS',     N'Grades',                  N'Masters',     N'Grades',          N'bi-bar-chart-steps', 20),
 (N'HR_MST_EMPTYPE',      N'NAV_MASTERS',     N'Employment Types',        N'Masters',     N'EmploymentTypes', N'bi-briefcase', 30),
 (N'HR_MST_DOCTYPE',      N'NAV_MASTERS',     N'Document Types & Checklists', N'Masters', N'DocumentTypes',   N'bi-file-earmark-check', 40),
 (N'HR_REPORTS',          N'NAV_REPORTS',     N'HR Reports',              N'Reports',     N'Index',           N'bi-file-earmark-bar-graph', 10),
 (N'ORG_COMPANY',         N'MNU_ORG',         N'Company',                 N'Org',         N'Company',         N'bi-building', 10),
 (N'ORG_BRANCH',          N'MNU_ORG',         N'Branches',                N'Org',         N'Branches',        N'bi-diagram-3', 20),
 (N'ORG_DEPARTMENT',      N'MNU_ORG',         N'Departments',             N'Org',         N'Departments',     N'bi-grid-3x3-gap', 30),
 (N'SEC_USERS',           N'MNU_SECURITY',    N'Users',                   N'Security',    N'Users',           N'bi-person-badge', 10),
 (N'SEC_ROLES',           N'MNU_SECURITY',    N'Roles & Permissions',     N'Security',    N'Roles',           N'bi-shield-check', 20),
 (N'INT_ECARE_SYNC',      N'MNU_INTEGRATION', N'Sync from ecare360plus',  N'Integration', N'Ecare',           N'bi-arrow-repeat', 10);

MERGE dbo.PageMaster t
USING (SELECT p.*, m.Menu_ID FROM @pages p JOIN dbo.MenuMaster m ON m.Menu_Code = p.MenuCode AND m.CompanyId = 1) s
ON t.Page_Code = s.Code AND t.CompanyId = 1
WHEN MATCHED THEN UPDATE SET Menu_ID = s.Menu_ID, Title = s.Title, Controller = s.Controller, Action = s.Action, Icon = s.Icon, Sort_Order = s.Sort, IsActive = 1
WHEN NOT MATCHED THEN INSERT (CompanyId, Menu_ID, Page_Code, Title, Controller, Action, Icon, Sort_Order)
     VALUES (1, s.Menu_ID, s.Code, s.Title, s.Controller, s.Action, s.Icon, s.Sort);

DECLARE @controls TABLE (PageCode NVARCHAR(150), Code VARCHAR(30), Title NVARCHAR(150), Sort INT);
INSERT @controls VALUES
 (N'HR_DASHBOARD', 'VIEW', N'View', 1),
 (N'HR_EMPLOYEES', 'VIEW', N'View', 1), (N'HR_EMPLOYEES', 'CREATE', N'Create employee', 2), (N'HR_EMPLOYEES', 'EDIT', N'Edit employee', 3),
 (N'HR_EMPLOYEES', 'STATUS', N'Join / confirm / notice / exit', 4), (N'HR_EMPLOYEES', 'MOVE', N'Promotion / transfer / redesignation', 5),
 (N'HR_EMPLOYEES', 'APPROVE_GRACE', N'Allow joining with documents pending', 6), (N'HR_EMPLOYEES', 'DOC_UPLOAD', N'Upload documents', 7),
 (N'HR_EMPLOYEES', 'VIEW_SENSITIVE', N'See Aadhaar, PAN and bank details', 8), (N'HR_EMPLOYEES', 'EXPORT', N'Export', 9),
 (N'HR_DOC_VERIFY', 'VIEW', N'View', 1), (N'HR_DOC_VERIFY', 'VERIFY', N'Verify / reject / waive', 2),
 (N'HR_EMP_ONBOARD_ECARE', 'VIEW', N'View', 1), (N'HR_EMP_ONBOARD_ECARE', 'CREATE', N'Create employees', 2),
 (N'HR_MST_DESIGNATION', 'VIEW', N'View', 1), (N'HR_MST_DESIGNATION', 'SAVE', N'Save', 2),
 (N'HR_MST_GRADE', 'VIEW', N'View', 1), (N'HR_MST_GRADE', 'SAVE', N'Save', 2),
 (N'HR_MST_EMPTYPE', 'VIEW', N'View', 1), (N'HR_MST_EMPTYPE', 'SAVE', N'Save', 2),
 (N'HR_MST_DOCTYPE', 'VIEW', N'View', 1), (N'HR_MST_DOCTYPE', 'SAVE', N'Save', 2),
 (N'HR_REPORTS', 'VIEW', N'View', 1), (N'HR_REPORTS', 'EXPORT', N'Export', 2),
 (N'ORG_COMPANY', 'VIEW', N'View', 1), (N'ORG_COMPANY', 'SAVE', N'Save', 2),
 (N'ORG_BRANCH', 'VIEW', N'View', 1), (N'ORG_BRANCH', 'SAVE', N'Save', 2),
 (N'ORG_DEPARTMENT', 'VIEW', N'View', 1), (N'ORG_DEPARTMENT', 'SAVE', N'Save', 2),
 (N'SEC_USERS', 'VIEW', N'View', 1), (N'SEC_USERS', 'SAVE', N'Save', 2), (N'SEC_USERS', 'RESET_PASSWORD', N'Reset password', 3),
 (N'SEC_ROLES', 'VIEW', N'View', 1), (N'SEC_ROLES', 'SAVE', N'Save', 2),
 (N'INT_ECARE_SYNC', 'VIEW', N'View', 1), (N'INT_ECARE_SYNC', 'RUN', N'Run sync', 2);

MERGE dbo.PageControlMaster t
USING (SELECT c.*, p.Page_ID FROM @controls c JOIN dbo.PageMaster p ON p.Page_Code = c.PageCode AND p.CompanyId = 1) s
ON t.Page_ID = s.Page_ID AND t.Control_Code = s.Code
WHEN MATCHED THEN UPDATE SET Title = s.Title, Sort_Order = s.Sort, IsActive = 1
WHEN NOT MATCHED THEN INSERT (Page_ID, Control_Code, Title, Sort_Order) VALUES (s.Page_ID, s.Code, s.Title, s.Sort);
GO

-- ── Starter roles (SRS 15B) and their grants (only when the role has none yet) ─────────────────
DECLARE @roles TABLE (Name NVARCHAR(100), Descr NVARCHAR(255), Icon NVARCHAR(100));
INSERT @roles VALUES
 (N'HR Administrator',  N'Masters, employee master, all HR reports, security',            N'bi-person-gear'),
 (N'HR Executive',      N'Employee master, documents and reports for their branches',     N'bi-person-workspace'),
 (N'Document Verifier', N'Verifies employee documents and credentials',                   N'bi-patch-check'),
 (N'Department Head',   N'Sees the employees of their branches; no salary or identity data', N'bi-person-video3');
INSERT dbo.roles (Name, Description, IconClass, IsSystemRole, CompanyId)
SELECT r.Name, r.Descr, r.Icon, 1, 1 FROM @roles r WHERE NOT EXISTS (SELECT 1 FROM dbo.roles x WHERE x.Name = r.Name AND x.CompanyId = 1);

DECLARE @grants TABLE (RoleName NVARCHAR(100), MenuCode NVARCHAR(100), PageCode NVARCHAR(150), ControlCode VARCHAR(30), Permission CHAR(1));
INSERT @grants VALUES
 (N'HR Administrator', N'NAV_HOME', NULL, NULL, 'A'), (N'HR Administrator', N'NAV_EMPLOYEE', NULL, NULL, 'A'),
 (N'HR Administrator', N'NAV_MASTERS', NULL, NULL, 'A'), (N'HR Administrator', N'NAV_REPORTS', NULL, NULL, 'A'),
 (N'HR Administrator', N'NAV_SETTINGS', NULL, NULL, 'A'),
 (N'HR Executive', N'NAV_HOME', NULL, NULL, 'A'), (N'HR Executive', N'NAV_EMPLOYEE', NULL, NULL, 'A'), (N'HR Executive', N'NAV_REPORTS', NULL, NULL, 'A'),
 (N'HR Executive', NULL, N'HR_EMPLOYEES', 'APPROVE_GRACE', 'D'), (N'HR Executive', NULL, N'HR_DOC_VERIFY', 'VERIFY', 'D'),
 (N'HR Executive', NULL, N'HR_EMP_ONBOARD_ECARE', NULL, 'D'),
 (N'Document Verifier', N'NAV_HOME', NULL, NULL, 'A'), (N'Document Verifier', NULL, N'HR_DOC_VERIFY', NULL, 'A'),
 (N'Document Verifier', NULL, N'HR_EMPLOYEES', 'VIEW', 'A'),
 (N'Department Head', N'NAV_HOME', NULL, NULL, 'A'), (N'Department Head', NULL, N'HR_EMPLOYEES', 'VIEW', 'A');

INSERT dbo.RolePermission (Role_ID, Menu_ID, Page_ID, Control_ID, Permission, CompanyId)
SELECT r.Id, m.Menu_ID, p.Page_ID, c.Control_ID, g.Permission, 1
FROM @grants g
JOIN dbo.roles r ON r.Name = g.RoleName AND r.CompanyId = 1
LEFT JOIN dbo.MenuMaster m ON m.Menu_Code = g.MenuCode AND m.CompanyId = 1
LEFT JOIN dbo.PageMaster p ON p.Page_Code = g.PageCode AND p.CompanyId = 1
LEFT JOIN dbo.PageControlMaster c ON c.Page_ID = p.Page_ID AND c.Control_Code = g.ControlCode
WHERE NOT EXISTS (SELECT 1 FROM dbo.RolePermission x WHERE x.Role_ID = r.Id)
  AND (g.MenuCode IS NULL OR m.Menu_ID IS NOT NULL) AND (g.PageCode IS NULL OR p.Page_ID IS NOT NULL)
  AND (g.ControlCode IS NULL OR c.Control_ID IS NOT NULL);
GO

-- ── HR starter kit per company (SRS 3A); adds only what is missing ─────────────────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Seed_StarterKit @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT dbo.Hr_EmploymentType (CompanyId, TypeCode, TypeName, DefaultProbationMonths, IsFixedTerm)
    SELECT @CompanyId, s.Code, s.Name, s.Prob, s.Fixed
    FROM (VALUES (N'PERM', N'Permanent', 6, 0), (N'CONTRACT', N'Fixed-term contract', 0, 1), (N'TRAINEE', N'Trainee / Intern', 0, 1),
                 (N'RESIDENT', N'Resident doctor', 0, 1), (N'CONSULT', N'Visiting consultant', 0, 1)) s (Code, Name, Prob, Fixed)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Hr_EmploymentType x WHERE x.CompanyId = @CompanyId AND x.TypeCode = s.Code);

    INSERT dbo.Hr_Grade (CompanyId, GradeCode, GradeName, SortOrder)
    SELECT @CompanyId, s.Code, s.Name, s.Sort
    FROM (VALUES (N'G1', N'G1 - Support staff', 1), (N'G2', N'G2 - Technicians and staff nurses', 2), (N'G3', N'G3 - Senior staff / supervisors', 3),
                 (N'G4', N'G4 - Officers and junior doctors', 4), (N'G5', N'G5 - Managers and consultants', 5), (N'G6', N'G6 - Senior management', 6)) s (Code, Name, Sort)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Hr_Grade x WHERE x.CompanyId = @CompanyId AND x.GradeCode = s.Code);

    INSERT dbo.Hr_Designation (CompanyId, DesignationCode, DesignationName, RoleFamily, IsClinical)
    SELECT @CompanyId, s.Code, s.Name, s.Family, s.Clinical
    FROM (VALUES (N'SN', N'Staff Nurse', 'NURSING', 1), (N'NS', N'Nursing Supervisor', 'NURSING', 1),
                 (N'LT', N'Lab Technician', 'LAB', 1), (N'PATH', N'Pathologist', 'LAB', 1), (N'PHLEB', N'Phlebotomist', 'LAB', 1),
                 (N'RT', N'Radiographer', 'RADIOLOGY', 1), (N'MO', N'Medical Officer', 'DOCTOR', 1), (N'CONS', N'Consultant', 'DOCTOR', 1),
                 (N'PHARM', N'Pharmacist', 'PHARMACY', 1), (N'GDA', N'Ward Attendant / GDA', 'SUPPORT', 0),
                 (N'HK', N'Housekeeping Staff', 'SUPPORT', 0), (N'SEC', N'Security Guard', 'SUPPORT', 0),
                 (N'FO', N'Front Office Executive', 'ADMIN', 0), (N'HRX', N'HR Executive', 'ADMIN', 0), (N'ACC', N'Accounts Executive', 'ADMIN', 0)
         ) s (Code, Name, Family, Clinical)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Hr_Designation x WHERE x.CompanyId = @CompanyId AND x.DesignationCode = s.Code);

    INSERT dbo.Hr_DocumentType (CompanyId, DocCode, DocName, Category, HasNumber, HasExpiry, IssuingBody, OriginalRequired)
    SELECT @CompanyId, s.Code, s.Name, s.Cat, s.HasNo, s.HasExp, s.Body, s.Orig
    FROM (VALUES
        (N'AADHAAR',   N'Aadhaar card',                         'IDENTITY',     1, 0, N'UIDAI', 0),
        (N'PAN',       N'PAN card',                             'IDENTITY',     1, 0, N'Income Tax Department', 0),
        (N'PHOTO',     N'Passport-size photograph',             'IDENTITY',     0, 0, NULL, 0),
        (N'ADDRESS',   N'Address proof',                        'IDENTITY',     0, 0, NULL, 0),
        (N'EDU_HIGH',  N'Highest education certificate',        'EDUCATION',    0, 0, NULL, 1),
        (N'GNM',       N'GNM diploma / B.Sc / M.Sc Nursing certificate', 'EDUCATION', 0, 0, N'Nursing council / university', 1),
        (N'MLT',       N'DMLT / BMLT / MLT certificate',        'EDUCATION',    0, 0, N'University / board', 1),
        (N'MBBS',      N'MBBS degree',                          'EDUCATION',    0, 0, N'University', 1),
        (N'PG_MED',    N'MD / MS / DNB certificate',            'EDUCATION',    0, 0, N'University / NBEMS', 1),
        (N'PHARM_DEG', N'D.Pharm / B.Pharm certificate',        'EDUCATION',    0, 0, N'University / board', 1),
        (N'RAD_DEG',   N'Radiography diploma / degree',         'EDUCATION',    0, 0, N'University / board', 1),
        (N'PHLEB_CERT',N'Phlebotomy certificate',               'EDUCATION',    0, 0, NULL, 1),
        (N'REG_NURS',  N'State Nursing Council registration',   'REGISTRATION', 1, 1, N'State Nursing Council', 1),
        (N'REG_MED',   N'NMC / State Medical Council registration', 'REGISTRATION', 1, 1, N'NMC / State Medical Council', 1),
        (N'REG_PARA',  N'State Paramedical Council registration', 'REGISTRATION', 1, 1, N'State Paramedical Council', 1),
        (N'REG_PHARM', N'State Pharmacy Council registration',  'REGISTRATION', 1, 1, N'State Pharmacy Council', 1),
        (N'EXP_CERT',  N'Experience certificate(s)',            'EXPERIENCE',   0, 0, N'Previous employer', 0),
        (N'RELIEVING', N'Relieving letter from last employer',  'EXPERIENCE',   0, 0, N'Previous employer', 0),
        (N'BLS',       N'BLS certificate',                      'TRAINING',     1, 1, NULL, 0),
        (N'ACLS',      N'ACLS certificate',                     'TRAINING',     1, 1, NULL, 0),
        (N'RAD_SAFETY',N'Radiation safety training (AERB)',     'TRAINING',     1, 1, N'AERB', 0),
        (N'HEPB',      N'Hepatitis B vaccination record',       'MEDICAL',      0, 0, NULL, 0),
        (N'FITNESS',   N'Medical fitness certificate',          'MEDICAL',      0, 1, NULL, 0),
        (N'POLICE',    N'Police verification',                  'VERIFICATION', 1, 0, N'Police', 0)
    ) s (Code, Name, Cat, HasNo, HasExp, Body, Orig)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Hr_DocumentType x WHERE x.CompanyId = @CompanyId AND x.DocCode = s.Code);

    -- the checklist: designation code (NULL = all employees), document code, grace days
    DECLARE @chk TABLE (Desig NVARCHAR(20), Doc NVARCHAR(30), Grace INT);
    INSERT @chk VALUES
      (NULL, N'AADHAAR', 0), (NULL, N'PAN', 30), (NULL, N'PHOTO', 0), (NULL, N'ADDRESS', 30), (NULL, N'EDU_HIGH', 30), (NULL, N'FITNESS', 30),
      (N'SN', N'GNM', 0), (N'SN', N'REG_NURS', 0), (N'SN', N'BLS', 30), (N'SN', N'HEPB', 30),
      (N'NS', N'GNM', 0), (N'NS', N'REG_NURS', 0), (N'NS', N'BLS', 30), (N'NS', N'HEPB', 30), (N'NS', N'EXP_CERT', 30),
      (N'LT', N'MLT', 0), (N'LT', N'REG_PARA', 30), (N'LT', N'EXP_CERT', 30), (N'LT', N'HEPB', 30),
      (N'PATH', N'MBBS', 0), (N'PATH', N'PG_MED', 0), (N'PATH', N'REG_MED', 0), (N'PATH', N'EXP_CERT', 30),
      (N'PHLEB', N'PHLEB_CERT', 0), (N'PHLEB', N'HEPB', 30), (N'PHLEB', N'POLICE', 30),
      (N'RT', N'RAD_DEG', 0), (N'RT', N'RAD_SAFETY', 30),
      (N'MO', N'MBBS', 0), (N'MO', N'REG_MED', 0), (N'MO', N'BLS', 30),
      (N'CONS', N'MBBS', 0), (N'CONS', N'PG_MED', 0), (N'CONS', N'REG_MED', 0), (N'CONS', N'ACLS', 30),
      (N'PHARM', N'PHARM_DEG', 0), (N'PHARM', N'REG_PHARM', 0),
      (N'GDA', N'POLICE', 30), (N'GDA', N'HEPB', 30), (N'HK', N'POLICE', 30), (N'HK', N'HEPB', 30), (N'SEC', N'POLICE', 0);

    INSERT dbo.Hr_DesignationDocument (CompanyId, DesignationId, DocumentTypeId, IsMandatory, GraceDays)
    SELECT @CompanyId, d.DesignationId, t.DocumentTypeId, 1, c.Grace
    FROM @chk c
    JOIN dbo.Hr_DocumentType t ON t.CompanyId = @CompanyId AND t.DocCode = c.Doc
    LEFT JOIN dbo.Hr_Designation d ON d.CompanyId = @CompanyId AND d.DesignationCode = c.Desig
    WHERE (c.Desig IS NULL OR d.DesignationId IS NOT NULL)
      AND NOT EXISTS (SELECT 1 FROM dbo.Hr_DesignationDocument x WHERE x.CompanyId = @CompanyId
                      AND x.Designation_Key = ISNULL(d.DesignationId, 0) AND x.DocumentTypeId = t.DocumentTypeId);

    IF NOT EXISTS (SELECT 1 FROM dbo.Hr_CodeSeries WHERE CompanyId = @CompanyId AND SeriesCode = 'EMP')
        INSERT dbo.Hr_CodeSeries (CompanyId, SeriesCode, Prefix, NextNumber, Padding) VALUES (@CompanyId, 'EMP', N'EMP', 1, 5);
END
GO

DECLARE @c INT = (SELECT MIN(CompanyId) FROM dbo.CompanyMaster);
WHILE @c IS NOT NULL
BEGIN
    EXEC dbo.usp_Hr_Seed_StarterKit @CompanyId = @c;
    SET @c = (SELECT MIN(CompanyId) FROM dbo.CompanyMaster WHERE CompanyId > @c);
END
GO
