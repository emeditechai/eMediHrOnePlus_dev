-- Bundled with ecare360plus (SRS 15, 16): ecare360plus owns companies, branches and departments; its users are copied
-- with their password hash so the same e-mail and password sign in here until single sign-on (SRS 15A) replaces it.
-- Org rows keep ecare360plus ids; users get their own id here and keep the link in Users.Ecare_UserId.
-- The source database must be on the same SQL Server; nothing reads it except this procedure.

CREATE OR ALTER PROCEDURE dbo.usp_Hr_Sync_FromEcare
    @SourceDb SYSNAME, @ActorId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF DB_ID(@SourceDb) IS NULL
    BEGIN SELECT CAST(0 AS BIT) AS Success, CONCAT(N'Database ', @SourceDb, N' was not found on this server.') AS Message; RETURN; END

    DECLARE @src NVARCHAR(300) = QUOTENAME(@SourceDb) + N'.dbo.';
    DECLARE @sql NVARCHAR(MAX);
    DECLARE @counts TABLE (Entity NVARCHAR(30), Inserted INT, Updated INT);

    BEGIN TRAN;

    -- companies
    SET @sql = N'
    DECLARE @a TABLE (act NVARCHAR(10));
    SET IDENTITY_INSERT dbo.CompanyMaster ON;
    MERGE dbo.CompanyMaster t USING ' + @src + N'CompanyMaster s ON t.CompanyId = s.CompanyId
    WHEN MATCHED THEN UPDATE SET CompanyCode = s.CompanyCode, CompanyName = s.CompanyName, LegalName = s.LegalName,
        RegistrationNumber = s.RegistrationNumber, GSTIN = s.GSTIN, PAN = s.PAN, Email = s.Email, Phone = s.Phone, Website = s.Website,
        Address = s.Address, Country = s.Country, State = s.State, City = s.City, Pincode = s.Pincode, IsActive = s.IsActive,
        ValidFrom = s.ValidFrom, ValidTo = s.ValidTo, ModifiedDate = SYSUTCDATETIME()
    WHEN NOT MATCHED THEN INSERT (CompanyId, CompanyCode, CompanyName, LegalName, RegistrationNumber, GSTIN, PAN, Email, Phone, Website,
        Address, Country, State, City, Pincode, IsActive, ValidFrom, ValidTo)
        VALUES (s.CompanyId, s.CompanyCode, s.CompanyName, s.LegalName, s.RegistrationNumber, s.GSTIN, s.PAN, s.Email, s.Phone, s.Website,
        s.Address, s.Country, s.State, s.City, s.Pincode, s.IsActive, s.ValidFrom, s.ValidTo)
    OUTPUT $action INTO @a;
    SET IDENTITY_INSERT dbo.CompanyMaster OFF;
    SELECT N''Companies'', SUM(CASE WHEN act = ''INSERT'' THEN 1 ELSE 0 END), SUM(CASE WHEN act = ''UPDATE'' THEN 1 ELSE 0 END) FROM @a;';
    INSERT @counts EXEC sys.sp_executesql @sql;

    -- branches
    SET @sql = N'
    DECLARE @a TABLE (act NVARCHAR(10));
    SET IDENTITY_INSERT dbo.Branchmaster ON;
    MERGE dbo.Branchmaster t USING ' + @src + N'Branchmaster s ON t.BranchID = s.BranchID
    WHEN MATCHED THEN UPDATE SET BranchName = s.BranchName, BranchCode = s.BranchCode, Country = s.Country, State = s.State, City = s.City,
        Address = s.Address, Pincode = s.Pincode, IsHOBranch = s.IsHOBranch, IsActive = s.IsActive, CompanyId = s.CompanyId,
        IsLab = s.IsLab, Latitude = s.Latitude, Longitude = s.Longitude, GeofenceRadiusM = s.GeofenceRadiusM, ModifiedDate = SYSUTCDATETIME()
    WHEN NOT MATCHED THEN INSERT (BranchID, BranchName, BranchCode, Country, State, City, Address, Pincode, IsHOBranch, IsActive, CompanyId,
        IsLab, Latitude, Longitude, GeofenceRadiusM)
        VALUES (s.BranchID, s.BranchName, s.BranchCode, s.Country, s.State, s.City, s.Address, s.Pincode, s.IsHOBranch, s.IsActive, s.CompanyId,
        s.IsLab, s.Latitude, s.Longitude, s.GeofenceRadiusM)
    OUTPUT $action INTO @a;
    SET IDENTITY_INSERT dbo.Branchmaster OFF;
    SELECT N''Branches'', SUM(CASE WHEN act = ''INSERT'' THEN 1 ELSE 0 END), SUM(CASE WHEN act = ''UPDATE'' THEN 1 ELSE 0 END) FROM @a;';
    INSERT @counts EXEC sys.sp_executesql @sql;

    -- departments
    SET @sql = N'
    DECLARE @a TABLE (act NVARCHAR(10));
    SET IDENTITY_INSERT dbo.DepartmentMaster ON;
    MERGE dbo.DepartmentMaster t USING ' + @src + N'DepartmentMaster s ON t.DeptId = s.DeptId
    WHEN MATCHED THEN UPDATE SET DeptCode = s.DeptCode, DeptName = s.DeptName, DeptType = s.DeptType, IsActive = s.IsActive,
        CompanyId = s.CompanyId, ModifiedDate = GETDATE()
    WHEN NOT MATCHED THEN INSERT (DeptId, DeptCode, DeptName, DeptType, IsActive, CompanyId)
        VALUES (s.DeptId, s.DeptCode, s.DeptName, s.DeptType, s.IsActive, s.CompanyId)
    OUTPUT $action INTO @a;
    SET IDENTITY_INSERT dbo.DepartmentMaster OFF;
    SELECT N''Departments'', SUM(CASE WHEN act = ''INSERT'' THEN 1 ELSE 0 END), SUM(CASE WHEN act = ''UPDATE'' THEN 1 ELSE 0 END) FROM @a;';
    INSERT @counts EXEC sys.sp_executesql @sql;

    -- users (staff logins only: User_Type U)
    SET @sql = N'
    DECLARE @a TABLE (act NVARCHAR(10));
    MERGE dbo.Users t
    USING (SELECT s.* FROM ' + @src + N'Users s WHERE s.User_Type = ''U'' AND s.Email IS NOT NULL) s ON t.Ecare_UserId = s.Id
    WHEN MATCHED THEN UPDATE SET Email = s.Email, PasswordHash = s.PasswordHash, Salt = s.Salt, FirstName = s.FirstName,
        LastName = s.LastName, PhoneNumber = s.PhoneNumber, FullName = s.FullName, IsActive = s.IsActive, IsLockedOut = s.IsLockedOut,
        CompanyId = s.CompanyId, DateOfJoining = s.DateOfJoining, DateOfBirth = s.DateOfBirth, IsSuperAdmin = s.IsSuperAdmin,
        CentralUserID = s.CentralUserID, LastModifiedDate = SYSUTCDATETIME(), Permission_Version = t.Permission_Version + 1
    WHEN NOT MATCHED THEN INSERT (Username, Email, PasswordHash, Salt, FirstName, LastName, PhoneNumber, FullName, IsActive, IsLockedOut,
        CompanyId, DateOfJoining, DateOfBirth, IsSuperAdmin, CentralUserID, Ecare_UserId, Source)
        VALUES (CASE WHEN EXISTS (SELECT 1 FROM dbo.Users x WHERE x.Username = s.Username) THEN CONCAT(s.Username, ''.e'', s.Id) ELSE s.Username END,
        s.Email, s.PasswordHash, s.Salt, s.FirstName, s.LastName, s.PhoneNumber, s.FullName, s.IsActive, s.IsLockedOut,
        s.CompanyId, s.DateOfJoining, s.DateOfBirth, s.IsSuperAdmin, s.CentralUserID, s.Id, ''E'')
    OUTPUT $action INTO @a;
    SELECT N''Users'', SUM(CASE WHEN act = ''INSERT'' THEN 1 ELSE 0 END), SUM(CASE WHEN act = ''UPDATE'' THEN 1 ELSE 0 END) FROM @a;';
    INSERT @counts EXEC sys.sp_executesql @sql;

    -- branch access of synced users follows ecare360plus
    SET @sql = N'
    DECLARE @ins INT, @upd INT;
    UPDATE ub SET IsActive = 0, ModifiedDate = SYSUTCDATETIME()
    FROM dbo.UserBranches ub JOIN dbo.Users u ON u.Id = ub.UserId AND u.Source = ''E''
    WHERE ub.IsActive = 1 AND NOT EXISTS (SELECT 1 FROM ' + @src + N'UserBranches s
                                          WHERE s.UserId = u.Ecare_UserId AND s.BranchID = ub.BranchID AND s.IsActive = 1);
    SET @upd = @@ROWCOUNT;
    UPDATE ub SET IsActive = 1, ModifiedDate = SYSUTCDATETIME()
    FROM dbo.UserBranches ub JOIN dbo.Users u ON u.Id = ub.UserId AND u.Source = ''E''
    WHERE ub.IsActive = 0 AND EXISTS (SELECT 1 FROM ' + @src + N'UserBranches s
                                      WHERE s.UserId = u.Ecare_UserId AND s.BranchID = ub.BranchID AND s.IsActive = 1);
    SET @upd += @@ROWCOUNT;
    INSERT dbo.UserBranches (UserId, BranchID, CompanyId, EmployeeCode)
    SELECT DISTINCT u.Id, s.BranchID, s.CompanyId, s.EmployeeCode
    FROM ' + @src + N'UserBranches s JOIN dbo.Users u ON u.Ecare_UserId = s.UserId
    JOIN dbo.Branchmaster b ON b.BranchID = s.BranchID
    WHERE s.IsActive = 1 AND NOT EXISTS (SELECT 1 FROM dbo.UserBranches x WHERE x.UserId = u.Id AND x.BranchID = s.BranchID);
    SET @ins = @@ROWCOUNT;
    SELECT N''User branches'', @ins, @upd;';
    INSERT @counts EXEC sys.sp_executesql @sql;

    COMMIT;

    -- every company gets the HR starter kit once
    DECLARE @c INT = (SELECT MIN(CompanyId) FROM dbo.CompanyMaster);
    WHILE @c IS NOT NULL
    BEGIN
        IF OBJECT_ID(N'dbo.usp_Hr_Seed_StarterKit') IS NOT NULL EXEC dbo.usp_Hr_Seed_StarterKit @CompanyId = @c;
        SET @c = (SELECT MIN(CompanyId) FROM dbo.CompanyMaster WHERE CompanyId > @c);
    END

    EXEC dbo.usp_Audit_Log @UserId = @ActorId, @Category = 'SYNC', @Action = N'Sync from ecare360plus', @Entity = @SourceDb;
    SELECT CAST(1 AS BIT) AS Success, N'Sync complete.' AS Message;
    SELECT Entity, ISNULL(Inserted, 0) AS Inserted, ISNULL(Updated, 0) AS Updated FROM @counts;
END
GO

-- Synced (or local) users that are not yet an employee: the migration review list (SRS 16, step 4).
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Sync_UnlinkedUsers @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.Id AS UserId, u.FullName, u.FirstName, u.LastName, u.Email, u.PhoneNumber, u.Source, u.Ecare_UserId, u.DateOfJoining,
           (SELECT TOP 1 ub.BranchID FROM dbo.UserBranches ub WHERE ub.UserId = u.Id AND ub.IsActive = 1 ORDER BY ub.Id) AS BranchId,
           (SELECT TOP 1 b.BranchName FROM dbo.UserBranches ub JOIN dbo.Branchmaster b ON b.BranchID = ub.BranchID
             WHERE ub.UserId = u.Id AND ub.IsActive = 1 ORDER BY ub.Id) AS BranchName,
           (SELECT TOP 1 ub.EmployeeCode FROM dbo.UserBranches ub WHERE ub.UserId = u.Id AND ub.IsActive = 1 AND ub.EmployeeCode IS NOT NULL) AS EmployeeCode
    FROM dbo.Users u
    WHERE u.CompanyId = @CompanyId AND u.IsActive = 1 AND u.IsSuperAdmin = 0
      AND NOT EXISTS (SELECT 1 FROM dbo.Hr_Employee e WHERE e.HrUserId = u.Id OR (u.Ecare_UserId IS NOT NULL AND e.Ecare_UserId = u.Ecare_UserId))
    ORDER BY u.FullName;
END
GO

-- Creates employees (status ONBOARDING) from chosen users, linked to their logins.
-- @Items: [{"userId":5,"branchId":1,"departmentId":2,"designationId":3,"employmentTypeId":1}, ...]
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Employee_CreateFromUsers
    @CompanyId INT, @ActorId INT, @Items NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @r TABLE (Id INT, Success BIT, Message NVARCHAR(MAX));
    DECLARE @userId INT, @branchId INT, @deptId INT, @desigId INT, @typeId INT,
            @first NVARCHAR(100), @last NVARCHAR(100), @full NVARCHAR(200), @email NVARCHAR(200), @mobile NVARCHAR(20),
            @doj DATE, @dob DATE, @ecare INT, @code NVARCHAR(30);

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT j.userId, ISNULL(j.branchId, (SELECT TOP 1 ub.BranchID FROM dbo.UserBranches ub WHERE ub.UserId = u.Id AND ub.IsActive = 1 ORDER BY ub.Id)),
               j.departmentId, j.designationId, j.employmentTypeId,
               u.FirstName, u.LastName, u.FullName, u.Email, u.PhoneNumber, CAST(u.DateOfJoining AS DATE), CAST(u.DateOfBirth AS DATE), u.Ecare_UserId,
               (SELECT TOP 1 ub.EmployeeCode FROM dbo.UserBranches ub WHERE ub.UserId = u.Id AND ub.IsActive = 1 AND ub.EmployeeCode IS NOT NULL)
        FROM OPENJSON(@Items) WITH (userId INT, branchId INT, departmentId INT, designationId INT, employmentTypeId INT) j
        JOIN dbo.Users u ON u.Id = j.userId AND u.CompanyId = @CompanyId
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Hr_Employee e WHERE e.HrUserId = u.Id);
    OPEN c;
    FETCH NEXT FROM c INTO @userId, @branchId, @deptId, @desigId, @typeId, @first, @last, @full, @email, @mobile, @doj, @dob, @ecare, @code;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- a single full name is split at its last space
        IF NULLIF(LTRIM(RTRIM(@first)), '') IS NULL
        BEGIN
            SET @full = LTRIM(RTRIM(ISNULL(@full, @email)));
            SET @first = CASE WHEN CHARINDEX(' ', @full) > 0 THEN LEFT(@full, LEN(@full) - CHARINDEX(' ', REVERSE(@full))) ELSE @full END;
            SET @last = CASE WHEN CHARINDEX(' ', @full) > 0 THEN RIGHT(@full, CHARINDEX(' ', REVERSE(@full)) - 1) END;
        END
        IF @code IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.Hr_Employee WHERE CompanyId = @CompanyId AND EmployeeCode = @code) SET @code = NULL;

        IF @branchId IS NULL
            INSERT @r VALUES (@userId, 0, CONCAT(@full, N': no branch.'));
        ELSE
            INSERT @r EXEC dbo.usp_Hr_Employee_Save @CompanyId = @CompanyId, @UserId = @ActorId, @EmployeeCode = @code, @BranchId = @branchId,
                @FirstName = @first, @LastName = @last, @OfficialEmail = @email, @Mobile = @mobile, @DateOfJoining = @doj,
                @DateOfBirth = @dob, @DepartmentId = @deptId, @DesignationId = @desigId, @EmploymentTypeId = @typeId,
                @HrUserId = @userId, @Ecare_UserId = @ecare;
        FETCH NEXT FROM c INTO @userId, @branchId, @deptId, @desigId, @typeId, @first, @last, @full, @email, @mobile, @doj, @dob, @ecare, @code;
    END
    CLOSE c; DEALLOCATE c;

    SELECT CAST(1 AS BIT) AS Success,
           CONCAT((SELECT COUNT(1) FROM @r WHERE Success = 1), N' employee(s) created, ', (SELECT COUNT(1) FROM @r WHERE Success = 0), N' refused.') AS Message;
    SELECT Id, Success, Message FROM @r;
END
GO
