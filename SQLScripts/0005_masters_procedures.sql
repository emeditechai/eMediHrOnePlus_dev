-- Lookups, HR masters and organisation masters.

-- Branches a user may work in (Super Admin: every active branch of the company).
CREATE OR ALTER FUNCTION dbo.fn_Sec_UserBranches (@UserId INT, @CompanyId INT)
RETURNS TABLE
AS
RETURN
    SELECT b.BranchID AS BranchId
    FROM dbo.Branchmaster b
    WHERE b.CompanyId = @CompanyId AND b.IsActive = 1
      AND (EXISTS (SELECT 1 FROM dbo.Users u WHERE u.Id = @UserId AND u.IsSuperAdmin = 1)
           OR EXISTS (SELECT 1 FROM dbo.UserBranches ub WHERE ub.UserId = @UserId AND ub.BranchID = b.BranchID AND ub.IsActive = 1));
GO

-- Everything the employee screens need for their drop-downs, in one call.
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Lookups
    @CompanyId INT, @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT b.BranchID AS Id, b.BranchName AS Name, b.BranchCode AS Code
    FROM dbo.Branchmaster b JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = b.BranchID
    ORDER BY b.IsHOBranch DESC, b.BranchName;

    SELECT DeptId AS Id, DeptName AS Name, DeptCode AS Code, DeptType AS Extra
    FROM dbo.DepartmentMaster WHERE CompanyId = @CompanyId AND IsActive = 1 ORDER BY DeptName;

    SELECT DesignationId AS Id, DesignationName AS Name, DesignationCode AS Code, RoleFamily AS Extra
    FROM dbo.Hr_Designation WHERE CompanyId = @CompanyId AND IsActive = 1 ORDER BY DesignationName;

    SELECT GradeId AS Id, GradeName AS Name, GradeCode AS Code, NULL AS Extra
    FROM dbo.Hr_Grade WHERE CompanyId = @CompanyId AND IsActive = 1 ORDER BY SortOrder, GradeName;

    SELECT EmploymentTypeId AS Id, TypeName AS Name, TypeCode AS Code, CAST(DefaultProbationMonths AS NVARCHAR(10)) AS Extra
    FROM dbo.Hr_EmploymentType WHERE CompanyId = @CompanyId AND IsActive = 1 ORDER BY TypeName;

    SELECT DocumentTypeId AS Id, DocName AS Name, DocCode AS Code, Category AS Extra
    FROM dbo.Hr_DocumentType WHERE CompanyId = @CompanyId AND IsActive = 1 ORDER BY Category, DocName;

    SELECT e.EmployeeId AS Id, CONCAT(e.FullName, ' (', e.EmployeeCode, ')') AS Name, e.EmployeeCode AS Code, NULL AS Extra
    FROM dbo.Hr_Employee e
    WHERE e.CompanyId = @CompanyId AND e.Status IN ('PROBATION', 'CONFIRMED', 'NOTICE')
    ORDER BY e.FullName;
END
GO

-- ── Grades ─────────────────────────────────────────────────────────────────────────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Grade_List @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT GradeId, GradeCode, GradeName, BandMin, BandMax, SortOrder, IsActive
    FROM dbo.Hr_Grade WHERE CompanyId = @CompanyId ORDER BY SortOrder, GradeName;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Hr_Grade_Save
    @CompanyId INT, @GradeId INT = 0, @GradeCode NVARCHAR(20), @GradeName NVARCHAR(100),
    @BandMin DECIMAL(14,2) = NULL, @BandMax DECIMAL(14,2) = NULL, @SortOrder INT = 0, @IsActive BIT = 1, @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF @BandMin IS NOT NULL AND @BandMax IS NOT NULL AND @BandMin > @BandMax
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Band minimum cannot be more than the maximum.' AS Message; RETURN; END
    IF EXISTS (SELECT 1 FROM dbo.Hr_Grade WHERE CompanyId = @CompanyId AND GradeCode = @GradeCode AND GradeId <> @GradeId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another grade already uses this code.' AS Message; RETURN; END

    IF @GradeId = 0
    BEGIN
        INSERT dbo.Hr_Grade (CompanyId, GradeCode, GradeName, BandMin, BandMax, SortOrder, IsActive, CreatedBy)
        VALUES (@CompanyId, @GradeCode, @GradeName, @BandMin, @BandMax, @SortOrder, @IsActive, @UserId);
        SET @GradeId = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE dbo.Hr_Grade SET GradeCode = @GradeCode, GradeName = @GradeName, BandMin = @BandMin, BandMax = @BandMax,
               SortOrder = @SortOrder, IsActive = @IsActive, ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
        WHERE GradeId = @GradeId AND CompanyId = @CompanyId;
    SELECT @GradeId AS Id, CAST(1 AS BIT) AS Success, N'Grade saved.' AS Message;
END
GO

-- ── Designations ───────────────────────────────────────────────────────────────────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Designation_List @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT d.DesignationId, d.DesignationCode, d.DesignationName, d.RoleFamily, d.IsClinical, d.DefaultGradeId,
           g.GradeName AS DefaultGradeName, d.IsActive,
           (SELECT COUNT(1) FROM dbo.Hr_DesignationDocument dd WHERE dd.DesignationId = d.DesignationId AND dd.IsMandatory = 1) AS MandatoryDocCount,
           (SELECT COUNT(1) FROM dbo.Hr_Employee e WHERE e.DesignationId = d.DesignationId AND e.Status <> 'EXITED') AS EmployeeCount
    FROM dbo.Hr_Designation d LEFT JOIN dbo.Hr_Grade g ON g.GradeId = d.DefaultGradeId
    WHERE d.CompanyId = @CompanyId ORDER BY d.DesignationName;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Hr_Designation_Save
    @CompanyId INT, @DesignationId INT = 0, @DesignationCode NVARCHAR(20), @DesignationName NVARCHAR(100),
    @RoleFamily VARCHAR(20), @IsClinical BIT = 0, @DefaultGradeId INT = NULL, @IsActive BIT = 1, @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Hr_Designation WHERE CompanyId = @CompanyId AND DesignationCode = @DesignationCode AND DesignationId <> @DesignationId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another designation already uses this code.' AS Message; RETURN; END

    IF @DesignationId = 0
    BEGIN
        INSERT dbo.Hr_Designation (CompanyId, DesignationCode, DesignationName, RoleFamily, IsClinical, DefaultGradeId, IsActive, CreatedBy)
        VALUES (@CompanyId, @DesignationCode, @DesignationName, @RoleFamily, @IsClinical, @DefaultGradeId, @IsActive, @UserId);
        SET @DesignationId = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE dbo.Hr_Designation SET DesignationCode = @DesignationCode, DesignationName = @DesignationName, RoleFamily = @RoleFamily,
               IsClinical = @IsClinical, DefaultGradeId = @DefaultGradeId, IsActive = @IsActive, ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
        WHERE DesignationId = @DesignationId AND CompanyId = @CompanyId;
    SELECT @DesignationId AS Id, CAST(1 AS BIT) AS Success, N'Designation saved.' AS Message;
END
GO

-- ── Employment types ───────────────────────────────────────────────────────────────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_EmploymentType_List @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT EmploymentTypeId, TypeCode, TypeName, DefaultProbationMonths, IsFixedTerm, IsActive
    FROM dbo.Hr_EmploymentType WHERE CompanyId = @CompanyId ORDER BY TypeName;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Hr_EmploymentType_Save
    @CompanyId INT, @EmploymentTypeId INT = 0, @TypeCode NVARCHAR(20), @TypeName NVARCHAR(100),
    @DefaultProbationMonths INT = 0, @IsFixedTerm BIT = 0, @IsActive BIT = 1, @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Hr_EmploymentType WHERE CompanyId = @CompanyId AND TypeCode = @TypeCode AND EmploymentTypeId <> @EmploymentTypeId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another employment type already uses this code.' AS Message; RETURN; END

    IF @EmploymentTypeId = 0
    BEGIN
        INSERT dbo.Hr_EmploymentType (CompanyId, TypeCode, TypeName, DefaultProbationMonths, IsFixedTerm, IsActive, CreatedBy)
        VALUES (@CompanyId, @TypeCode, @TypeName, @DefaultProbationMonths, @IsFixedTerm, @IsActive, @UserId);
        SET @EmploymentTypeId = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE dbo.Hr_EmploymentType SET TypeCode = @TypeCode, TypeName = @TypeName, DefaultProbationMonths = @DefaultProbationMonths,
               IsFixedTerm = @IsFixedTerm, IsActive = @IsActive, ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
        WHERE EmploymentTypeId = @EmploymentTypeId AND CompanyId = @CompanyId;
    SELECT @EmploymentTypeId AS Id, CAST(1 AS BIT) AS Success, N'Employment type saved.' AS Message;
END
GO

-- ── Document types and the role-wise checklist ─────────────────────────────────────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_DocumentType_List @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT DocumentTypeId, DocCode, DocName, Category, HasNumber, HasExpiry, IssuingBody, OriginalRequired, IsActive
    FROM dbo.Hr_DocumentType WHERE CompanyId = @CompanyId ORDER BY Category, DocName;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Hr_DocumentType_Save
    @CompanyId INT, @DocumentTypeId INT = 0, @DocCode NVARCHAR(30), @DocName NVARCHAR(150), @Category VARCHAR(20),
    @HasNumber BIT = 0, @HasExpiry BIT = 0, @IssuingBody NVARCHAR(150) = NULL, @OriginalRequired BIT = 0, @IsActive BIT = 1, @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Hr_DocumentType WHERE CompanyId = @CompanyId AND DocCode = @DocCode AND DocumentTypeId <> @DocumentTypeId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another document type already uses this code.' AS Message; RETURN; END

    IF @DocumentTypeId = 0
    BEGIN
        INSERT dbo.Hr_DocumentType (CompanyId, DocCode, DocName, Category, HasNumber, HasExpiry, IssuingBody, OriginalRequired, IsActive, CreatedBy)
        VALUES (@CompanyId, @DocCode, @DocName, @Category, @HasNumber, @HasExpiry, @IssuingBody, @OriginalRequired, @IsActive, @UserId);
        SET @DocumentTypeId = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE dbo.Hr_DocumentType SET DocCode = @DocCode, DocName = @DocName, Category = @Category, HasNumber = @HasNumber,
               HasExpiry = @HasExpiry, IssuingBody = @IssuingBody, OriginalRequired = @OriginalRequired, IsActive = @IsActive,
               ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
        WHERE DocumentTypeId = @DocumentTypeId AND CompanyId = @CompanyId;
    SELECT @DocumentTypeId AS Id, CAST(1 AS BIT) AS Success, N'Document type saved.' AS Message;
END
GO

-- The checklist of one designation (@DesignationId 0 = documents required from all employees).
CREATE OR ALTER PROCEDURE dbo.usp_Hr_DesignationDocument_List @CompanyId INT, @DesignationId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT t.DocumentTypeId, t.DocCode, t.DocName, t.Category,
           CAST(CASE WHEN dd.DesignationDocumentId IS NULL THEN 0 ELSE 1 END AS BIT) AS IsRequired,
           ISNULL(dd.IsMandatory, 1) AS IsMandatory, ISNULL(dd.GraceDays, 0) AS GraceDays
    FROM dbo.Hr_DocumentType t
    LEFT JOIN dbo.Hr_DesignationDocument dd ON dd.DocumentTypeId = t.DocumentTypeId AND dd.CompanyId = @CompanyId
         AND dd.Designation_Key = @DesignationId
    WHERE t.CompanyId = @CompanyId AND t.IsActive = 1
    ORDER BY CASE WHEN dd.DesignationDocumentId IS NULL THEN 1 ELSE 0 END, t.Category, t.DocName;
END
GO

-- Replaces the checklist of one designation. @Items: [{"documentTypeId":1,"isMandatory":true,"graceDays":0}, ...]
CREATE OR ALTER PROCEDURE dbo.usp_Hr_DesignationDocument_Save
    @CompanyId INT, @DesignationId INT, @Items NVARCHAR(MAX), @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRAN;
    DELETE dbo.Hr_DesignationDocument WHERE CompanyId = @CompanyId AND Designation_Key = @DesignationId;
    INSERT dbo.Hr_DesignationDocument (CompanyId, DesignationId, DocumentTypeId, IsMandatory, GraceDays, CreatedBy)
    SELECT @CompanyId, NULLIF(@DesignationId, 0), j.documentTypeId, ISNULL(j.isMandatory, 1), ISNULL(j.graceDays, 0), @UserId
    FROM OPENJSON(@Items) WITH (documentTypeId INT, isMandatory BIT, graceDays INT) j
    WHERE EXISTS (SELECT 1 FROM dbo.Hr_DocumentType t WHERE t.DocumentTypeId = j.documentTypeId AND t.CompanyId = @CompanyId);
    COMMIT;
    SELECT @DesignationId AS Id, CAST(1 AS BIT) AS Success, N'Checklist saved.' AS Message;
END
GO

-- ── Organisation: company, branches, departments ───────────────────────────────────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Org_Company_Get @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT CompanyId, CompanyCode, CompanyName, LegalName, RegistrationNumber, GSTIN, PAN, Email, Phone, Website,
           Address, Country, State, City, Pincode, ValidFrom, ValidTo, IsActive
    FROM dbo.CompanyMaster WHERE CompanyId = @CompanyId;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Org_Company_Save
    @CompanyId INT, @CompanyName NVARCHAR(200), @LegalName NVARCHAR(200) = NULL, @RegistrationNumber NVARCHAR(50) = NULL,
    @GSTIN NVARCHAR(50) = NULL, @PAN NVARCHAR(50) = NULL, @Email NVARCHAR(200) = NULL, @Phone NVARCHAR(50) = NULL,
    @Website NVARCHAR(200) = NULL, @Address NVARCHAR(500) = NULL, @Country NVARCHAR(100) = NULL, @State NVARCHAR(100) = NULL,
    @City NVARCHAR(100) = NULL, @Pincode NVARCHAR(20) = NULL, @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.CompanyMaster SET CompanyName = @CompanyName, LegalName = @LegalName, RegistrationNumber = @RegistrationNumber,
           GSTIN = @GSTIN, PAN = @PAN, Email = @Email, Phone = @Phone, Website = @Website, Address = @Address,
           Country = @Country, State = @State, City = @City, Pincode = @Pincode, ModifiedBy = @UserId, ModifiedDate = SYSUTCDATETIME()
    WHERE CompanyId = @CompanyId;
    SELECT @CompanyId AS Id, CAST(1 AS BIT) AS Success, N'Company saved.' AS Message;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Org_Branch_List @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT b.BranchID AS BranchId, b.BranchCode, b.BranchName, b.Address, b.City, b.State, b.Pincode, b.Country,
           b.IsHOBranch, b.IsLab, b.IsActive,
           (SELECT COUNT(1) FROM dbo.Hr_Employee e WHERE e.BranchId = b.BranchID AND e.Status <> 'EXITED') AS EmployeeCount
    FROM dbo.Branchmaster b WHERE b.CompanyId = @CompanyId ORDER BY b.IsHOBranch DESC, b.BranchName;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Org_Branch_Save
    @CompanyId INT, @BranchId INT = 0, @BranchCode NVARCHAR(50), @BranchName NVARCHAR(150), @Address NVARCHAR(250) = NULL,
    @City NVARCHAR(100) = NULL, @State NVARCHAR(100) = NULL, @Pincode NVARCHAR(20) = NULL, @Country NVARCHAR(100) = NULL,
    @IsHOBranch BIT = 0, @IsLab BIT = 0, @IsActive BIT = 1, @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Branchmaster WHERE CompanyId = @CompanyId AND BranchCode = @BranchCode AND BranchID <> @BranchId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another branch already uses this code.' AS Message; RETURN; END

    IF @BranchId = 0
    BEGIN
        INSERT dbo.Branchmaster (CompanyId, BranchCode, BranchName, Address, City, State, Pincode, Country, IsHOBranch, IsLab, IsActive, CreatedBy)
        VALUES (@CompanyId, @BranchCode, @BranchName, @Address, @City, @State, @Pincode, @Country, @IsHOBranch, @IsLab, @IsActive, @UserId);
        SET @BranchId = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE dbo.Branchmaster SET BranchCode = @BranchCode, BranchName = @BranchName, Address = @Address, City = @City, State = @State,
               Pincode = @Pincode, Country = @Country, IsHOBranch = @IsHOBranch, IsLab = @IsLab, IsActive = @IsActive,
               ModifiedBy = @UserId, ModifiedDate = SYSUTCDATETIME()
        WHERE BranchID = @BranchId AND CompanyId = @CompanyId;
    SELECT @BranchId AS Id, CAST(1 AS BIT) AS Success, N'Branch saved.' AS Message;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Org_Department_List @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT d.DeptId, d.DeptCode, d.DeptName, d.DeptType, d.IsActive,
           (SELECT COUNT(1) FROM dbo.Hr_Employee e WHERE e.DepartmentId = d.DeptId AND e.Status <> 'EXITED') AS EmployeeCount
    FROM dbo.DepartmentMaster d WHERE d.CompanyId = @CompanyId ORDER BY d.DeptName;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Org_Department_Save
    @CompanyId INT, @DeptId INT = 0, @DeptCode NVARCHAR(20), @DeptName NVARCHAR(150), @DeptType NVARCHAR(20), @IsActive BIT = 1, @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.DepartmentMaster WHERE CompanyId = @CompanyId AND DeptCode = @DeptCode AND DeptId <> @DeptId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another department already uses this code.' AS Message; RETURN; END

    IF @DeptId = 0
    BEGIN
        INSERT dbo.DepartmentMaster (CompanyId, DeptCode, DeptName, DeptType, IsActive, CreatedBy)
        VALUES (@CompanyId, @DeptCode, @DeptName, @DeptType, @IsActive, @UserId);
        SET @DeptId = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE dbo.DepartmentMaster SET DeptCode = @DeptCode, DeptName = @DeptName, DeptType = @DeptType, IsActive = @IsActive,
               ModifiedBy = @UserId, ModifiedDate = GETDATE()
        WHERE DeptId = @DeptId AND CompanyId = @CompanyId;
    SELECT @DeptId AS Id, CAST(1 AS BIT) AS Success, N'Department saved.' AS Message;
END
GO
