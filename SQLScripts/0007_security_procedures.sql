-- Users, roles and role permissions (same model as ecare360plus Settings > Security).

CREATE OR ALTER PROCEDURE dbo.usp_Sec_User_List @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.Id, u.Username, u.Email, u.FullName, u.PhoneNumber, u.IsActive, u.IsLockedOut, u.IsSuperAdmin, u.Source,
           u.Ecare_UserId, u.LastLoginDate, u.Lockout_Until,
           (SELECT STRING_AGG(r.Name, ', ') FROM dbo.Userroles ur JOIN dbo.roles r ON r.Id = ur.RoleId WHERE ur.UserId = u.Id AND ur.IsActive = 1) AS Roles,
           (SELECT STRING_AGG(b.BranchName, ', ') FROM dbo.UserBranches ub JOIN dbo.Branchmaster b ON b.BranchID = ub.BranchID WHERE ub.UserId = u.Id AND ub.IsActive = 1) AS Branches,
           e.EmployeeId, e.EmployeeCode
    FROM dbo.Users u LEFT JOIN dbo.Hr_Employee e ON e.HrUserId = u.Id
    WHERE u.CompanyId = @CompanyId OR u.IsSuperAdmin = 1
    ORDER BY u.IsActive DESC, u.FullName;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Sec_User_Get @CompanyId INT, @Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.Id, u.Username, u.Email, u.FullName, u.FirstName, u.LastName, u.PhoneNumber, u.IsActive, u.IsLockedOut, u.IsSuperAdmin,
           u.Source, u.Ecare_UserId, u.MustChangePassword, e.EmployeeId
    FROM dbo.Users u LEFT JOIN dbo.Hr_Employee e ON e.HrUserId = u.Id
    WHERE u.Id = @Id;

    SELECT b.BranchID AS Id, b.BranchName AS Name,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM dbo.UserBranches ub WHERE ub.UserId = @Id AND ub.BranchID = b.BranchID AND ub.IsActive = 1) THEN 1 ELSE 0 END AS BIT) AS Assigned
    FROM dbo.Branchmaster b WHERE b.CompanyId = @CompanyId AND b.IsActive = 1 ORDER BY b.IsHOBranch DESC, b.BranchName;

    SELECT r.Id, r.Name,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM dbo.Userroles ur WHERE ur.UserId = @Id AND ur.RoleId = r.Id AND ur.IsActive = 1) THEN 1 ELSE 0 END AS BIT) AS Assigned
    FROM dbo.roles r WHERE r.CompanyId = 1 ORDER BY r.Name;
END
GO

-- Create or update a user with branches and roles. @PasswordHash is set only when creating or resetting.
CREATE OR ALTER PROCEDURE dbo.usp_Sec_User_Save
    @CompanyId INT, @ActorId INT, @Id INT = 0, @Username NVARCHAR(100), @Email NVARCHAR(200), @FullName NVARCHAR(200),
    @PhoneNumber NVARCHAR(20) = NULL, @IsActive BIT = 1, @IsLockedOut BIT = 0, @PasswordHash NVARCHAR(255) = NULL,
    @MustChangePassword BIT = 0, @Branches NVARCHAR(MAX) = '[]', @Roles NVARCHAR(MAX) = '[]', @EmployeeId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Email = LOWER(LTRIM(RTRIM(@Email)));
    IF EXISTS (SELECT 1 FROM dbo.Users WHERE Username = @Username AND Id <> @Id)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another user already has this username.' AS Message; RETURN; END
    IF EXISTS (SELECT 1 FROM dbo.Users WHERE LOWER(Email) = @Email AND Id <> @Id)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another user already has this e-mail; sign-in is by e-mail.' AS Message; RETURN; END
    IF @Id = 0 AND @PasswordHash IS NULL
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'A password is needed for a new user.' AS Message; RETURN; END
    IF @Id = @ActorId AND @IsActive = 0
    BEGIN SELECT @Id AS Id, CAST(0 AS BIT) AS Success, N'You cannot deactivate your own account.' AS Message; RETURN; END
    IF @EmployeeId IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.Hr_Employee WHERE EmployeeId = @EmployeeId AND HrUserId IS NOT NULL AND HrUserId <> @Id)
    BEGIN SELECT @Id AS Id, CAST(0 AS BIT) AS Success, N'That employee is already linked to another user.' AS Message; RETURN; END

    BEGIN TRAN;
    IF @Id = 0
    BEGIN
        INSERT dbo.Users (Username, Email, PasswordHash, FullName, PhoneNumber, IsActive, IsLockedOut, CompanyId, MustChangePassword,
                          PasswordLastChanged, Source)
        VALUES (@Username, @Email, @PasswordHash, @FullName, @PhoneNumber, @IsActive, @IsLockedOut, @CompanyId, @MustChangePassword,
                SYSUTCDATETIME(), 'H');
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE dbo.Users SET Username = @Username, Email = @Email, FullName = @FullName, PhoneNumber = @PhoneNumber,
               IsActive = @IsActive, IsLockedOut = @IsLockedOut,
               Lockout_Until = CASE WHEN @IsLockedOut = 0 THEN NULL ELSE Lockout_Until END,
               FailedLoginAttempts = CASE WHEN @IsLockedOut = 0 THEN 0 ELSE FailedLoginAttempts END,
               PasswordHash = ISNULL(@PasswordHash, PasswordHash),
               PasswordLastChanged = CASE WHEN @PasswordHash IS NULL THEN PasswordLastChanged ELSE SYSUTCDATETIME() END,
               MustChangePassword = CASE WHEN @PasswordHash IS NULL THEN MustChangePassword ELSE @MustChangePassword END,
               LastModifiedDate = SYSUTCDATETIME(), Permission_Version = Permission_Version + 1
        WHERE Id = @Id;

    UPDATE dbo.UserBranches SET IsActive = 0, ModifiedBy = @ActorId, ModifiedDate = SYSUTCDATETIME()
    WHERE UserId = @Id AND IsActive = 1 AND BranchID NOT IN (SELECT CAST(value AS INT) FROM OPENJSON(@Branches));
    UPDATE dbo.UserBranches SET IsActive = 1, ModifiedBy = @ActorId, ModifiedDate = SYSUTCDATETIME()
    WHERE UserId = @Id AND IsActive = 0 AND BranchID IN (SELECT CAST(value AS INT) FROM OPENJSON(@Branches));
    INSERT dbo.UserBranches (UserId, BranchID, CompanyId, CreatedBy)
    SELECT @Id, b.BranchID, b.CompanyId, @ActorId
    FROM OPENJSON(@Branches) j JOIN dbo.Branchmaster b ON b.BranchID = CAST(j.value AS INT)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.UserBranches ub WHERE ub.UserId = @Id AND ub.BranchID = b.BranchID);

    UPDATE dbo.Userroles SET IsActive = 0, ModifiedBy = @ActorId, ModifiedDate = SYSUTCDATETIME()
    WHERE UserId = @Id AND IsActive = 1 AND RoleId NOT IN (SELECT CAST(value AS INT) FROM OPENJSON(@Roles));
    UPDATE dbo.Userroles SET IsActive = 1, ModifiedBy = @ActorId, ModifiedDate = SYSUTCDATETIME()
    WHERE UserId = @Id AND IsActive = 0 AND RoleId IN (SELECT CAST(value AS INT) FROM OPENJSON(@Roles));
    INSERT dbo.Userroles (UserId, RoleId, AssignedBy, CreatedBy)
    SELECT @Id, r.Id, @ActorId, @ActorId
    FROM OPENJSON(@Roles) j JOIN dbo.roles r ON r.Id = CAST(j.value AS INT)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Userroles ur WHERE ur.UserId = @Id AND ur.RoleId = r.Id);

    UPDATE dbo.Hr_Employee SET HrUserId = NULL WHERE HrUserId = @Id AND (@EmployeeId IS NULL OR EmployeeId <> @EmployeeId);
    IF @EmployeeId IS NOT NULL UPDATE dbo.Hr_Employee SET HrUserId = @Id WHERE EmployeeId = @EmployeeId AND CompanyId = @CompanyId;
    COMMIT;

    SELECT @Id AS Id, CAST(1 AS BIT) AS Success, N'User saved.' AS Message;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Sec_Role_List
AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.Id, r.Name, r.Description, r.IsSystemRole, r.IconClass,
           (SELECT COUNT(1) FROM dbo.Userroles ur JOIN dbo.Users u ON u.Id = ur.UserId WHERE ur.RoleId = r.Id AND ur.IsActive = 1 AND u.IsActive = 1) AS UserCount,
           (SELECT COUNT(1) FROM dbo.RolePermission rp WHERE rp.Role_ID = r.Id) AS GrantCount
    FROM dbo.roles r WHERE r.CompanyId = 1 ORDER BY r.Name;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Sec_Role_Save
    @ActorId INT, @Id INT = 0, @Name NVARCHAR(100), @Description NVARCHAR(255) = NULL, @IconClass NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.roles WHERE Name = @Name AND Id <> @Id AND CompanyId = 1)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another role already has this name.' AS Message; RETURN; END
    IF @Id = 0
    BEGIN
        INSERT dbo.roles (Name, Description, IconClass, CompanyId) VALUES (@Name, @Description, @IconClass, 1);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE dbo.roles SET Name = @Name, Description = @Description, IconClass = @IconClass, LastModifiedDate = SYSUTCDATETIME()
        WHERE Id = @Id AND IsSystemRole = 0;
    SELECT @Id AS Id, CAST(1 AS BIT) AS Success, N'Role saved.' AS Message;
END
GO

-- The whole tree with this role's grants (company-wide rows, Branch_ID NULL).
CREATE OR ALTER PROCEDURE dbo.usp_Sec_RolePermission_Get @RoleId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Menu_ID AS MenuId, Parent_Menu_ID AS ParentMenuId, Menu_Type AS MenuType, Title, Icon, Sort_Order AS SortOrder
    FROM dbo.MenuMaster WHERE CompanyId = 1 AND IsActive = 1 ORDER BY Sort_Order, Menu_ID;

    SELECT Page_ID AS PageId, Menu_ID AS MenuId, Page_Code AS PageCode, Title, Sort_Order AS SortOrder
    FROM dbo.PageMaster WHERE CompanyId = 1 AND IsActive = 1 ORDER BY Sort_Order, Page_ID;

    SELECT Control_ID AS ControlId, Page_ID AS PageId, Control_Code AS ControlCode, Title, Sort_Order AS SortOrder
    FROM dbo.PageControlMaster WHERE IsActive = 1 ORDER BY Page_ID, Sort_Order, Control_ID;

    SELECT Menu_ID AS MenuId, Page_ID AS PageId, Control_ID AS ControlId, Permission
    FROM dbo.RolePermission WHERE Role_ID = @RoleId AND Branch_ID IS NULL;
END
GO

-- Replaces the role's company-wide grants. @Items: [{"menuId":1,"pageId":null,"controlId":null,"permission":"A"}, ...]
CREATE OR ALTER PROCEDURE dbo.usp_Sec_RolePermission_Save
    @ActorId INT, @RoleId INT, @Items NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRAN;
    DELETE dbo.RolePermission WHERE Role_ID = @RoleId AND Branch_ID IS NULL;
    INSERT dbo.RolePermission (Role_ID, Menu_ID, Page_ID, Control_ID, Branch_ID, Permission, CompanyId, CreatedBy)
    SELECT DISTINCT @RoleId, j.menuId, j.pageId, j.controlId, NULL, j.permission, 1, @ActorId
    FROM OPENJSON(@Items) WITH (menuId INT, pageId INT, controlId INT, permission CHAR(1)) j
    WHERE j.permission IN ('A', 'D') AND (j.menuId IS NOT NULL OR j.pageId IS NOT NULL OR j.controlId IS NOT NULL);
    -- signed-in holders of the role pick up the change at their next request
    UPDATE u SET Permission_Version = Permission_Version + 1
    FROM dbo.Users u WHERE EXISTS (SELECT 1 FROM dbo.Userroles ur WHERE ur.UserId = u.Id AND ur.RoleId = @RoleId);
    COMMIT;
    SELECT @RoleId AS Id, CAST(1 AS BIT) AS Success, N'Permissions saved.' AS Message;
END
GO
