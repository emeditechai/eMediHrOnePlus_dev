-- Sign-in and permission procedures. usp_Auth_GetEffectivePermissions is the same decision as ecare360plus:
-- control > page > sub-menu > menu > nav, user rows before role rows, deny wins among roles, Super Admin bypasses.

CREATE OR ALTER PROCEDURE dbo.usp_Auth_GetEffectivePermissions
    @UserId         INT,
    @BranchId       INT,
    @CompanyId      INT = NULL,
    @RoleId         INT = NULL,
    @IgnoreUserRows BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @IsBypass BIT = 0, @Company INT;

    SELECT @IsBypass = CASE WHEN u.IsSuperAdmin = 1 THEN 1 ELSE 0 END,
           @Company  = 1   -- one global navigation tree and role permissions (as ecare360plus SQLScripts/2334)
    FROM dbo.Users u WHERE u.Id = @UserId AND u.IsActive = 1;

    IF @Company IS NULL
    BEGIN
        SELECT CAST(NULL AS NVARCHAR(150)) AS Page_Code, CAST(NULL AS INT) AS Page_ID, CAST(NULL AS VARCHAR(30)) AS Control_Code,
               CAST(NULL AS INT) AS Control_ID, CAST(NULL AS CHAR(1)) AS Permission, CAST(NULL AS INT) AS Decided_At_Scope,
               CAST(NULL AS VARCHAR(10)) AS Decided_By
        WHERE 1 = 0;
        RETURN;
    END

    IF OBJECT_ID('tempdb..#MyRoles') IS NOT NULL DROP TABLE #MyRoles;
    SELECT DISTINCT ur.RoleId
    INTO #MyRoles
    FROM dbo.Userroles ur
    WHERE ur.UserId = @UserId AND ur.IsActive = 1
      AND (ur.Branch_ID IS NULL OR ur.Branch_ID = @BranchId)
      AND (@RoleId IS NULL OR ur.RoleId = @RoleId);

    -- Only Super Admin (Users.IsSuperAdmin) bypasses. The Administrator role is granted like any other role.
    IF @IsBypass = 1
    BEGIN
        SELECT pg.Page_Code, pg.Page_ID, pc.Control_Code, pc.Control_ID,
               CAST('A' AS CHAR(1)) AS Permission, 99 AS Decided_At_Scope, CAST('BYPASS' AS VARCHAR(10)) AS Decided_By
        FROM dbo.PageMaster pg
        INNER JOIN dbo.PageControlMaster pc ON pc.Page_ID = pg.Page_ID AND pc.IsActive = 1
        WHERE pg.IsActive = 1 AND pg.CompanyId = @Company;
        DROP TABLE #MyRoles;
        RETURN;
    END

    IF OBJECT_ID('tempdb..#Result') IS NOT NULL DROP TABLE #Result;
    SELECT
        pg.Page_ID, pg.Page_Code, pc.Control_ID, pc.Control_Code,
        CASE WHEN m1.Menu_Type = 'SUBMENU' THEN m1.Menu_ID END AS Submenu_ID,
        CASE WHEN m1.Menu_Type = 'MENU' THEN m1.Menu_ID
             WHEN m1.Menu_Type = 'SUBMENU' THEN m2.Menu_ID END AS Menu_ID,
        CASE WHEN m1.Menu_Type = 'NAV' THEN m1.Menu_ID
             WHEN m1.Menu_Type = 'MENU' THEN m2.Menu_ID
             WHEN m1.Menu_Type = 'SUBMENU' THEN m3.Menu_ID END AS Nav_ID,
        CAST(NULL AS CHAR(1)) AS Permission,
        CAST(NULL AS INT) AS Decided_At_Scope,
        CAST(NULL AS VARCHAR(10)) AS Decided_By
    INTO #Result
    FROM dbo.PageMaster pg
    INNER JOIN dbo.PageControlMaster pc ON pc.Page_ID = pg.Page_ID AND pc.IsActive = 1
    LEFT JOIN dbo.MenuMaster m1 ON m1.Menu_ID = pg.Menu_ID AND m1.IsActive = 1
    LEFT JOIN dbo.MenuMaster m2 ON m2.Menu_ID = m1.Parent_Menu_ID AND m2.IsActive = 1
    LEFT JOIN dbo.MenuMaster m3 ON m3.Menu_ID = m2.Parent_Menu_ID AND m3.IsActive = 1
    WHERE pg.IsActive = 1 AND pg.CompanyId = @Company;

    -- User rows considered (none when only the roles' answer is wanted).
    IF OBJECT_ID('tempdb..#UP') IS NOT NULL DROP TABLE #UP;
    SELECT up.Menu_ID, up.Page_ID, up.Control_ID, up.Branch_ID, up.Permission
    INTO #UP
    FROM dbo.UserPermission up
    WHERE @IgnoreUserRows = 0 AND up.User_ID = @UserId AND (up.Branch_ID IS NULL OR up.Branch_ID = @BranchId);

    -- 5. control: user, then role
    UPDATE r SET Permission = x.Permission, Decided_At_Scope = 5, Decided_By = 'USER'
    FROM #Result r CROSS APPLY (SELECT TOP 1 up.Permission FROM #UP up
        WHERE up.Page_ID = r.Page_ID AND up.Control_ID = r.Control_ID ORDER BY CASE WHEN up.Branch_ID IS NULL THEN 1 ELSE 0 END) x
    WHERE r.Permission IS NULL;
    UPDATE r SET Permission = x.Permission, Decided_At_Scope = 5, Decided_By = 'ROLE'
    FROM #Result r CROSS APPLY (
        SELECT CASE WHEN SUM(CASE WHEN rp.Permission = 'D' THEN 1 ELSE 0 END) > 0 THEN 'D' ELSE 'A' END AS Permission
        FROM dbo.RolePermission rp INNER JOIN #MyRoles mr ON mr.RoleId = rp.Role_ID
        WHERE rp.Page_ID = r.Page_ID AND rp.Control_ID = r.Control_ID AND (rp.Branch_ID IS NULL OR rp.Branch_ID = @BranchId)
        HAVING COUNT(1) > 0) x
    WHERE r.Permission IS NULL;

    -- A control with no row of its own follows its page (and the page its menu): allowed with the page unless denied.

    -- 4. page: user, then role
    UPDATE r SET Permission = x.Permission, Decided_At_Scope = 4, Decided_By = 'USER'
    FROM #Result r CROSS APPLY (SELECT TOP 1 up.Permission FROM #UP up
        WHERE up.Page_ID = r.Page_ID AND up.Control_ID IS NULL ORDER BY CASE WHEN up.Branch_ID IS NULL THEN 1 ELSE 0 END) x
    WHERE r.Permission IS NULL;
    UPDATE r SET Permission = x.Permission, Decided_At_Scope = 4, Decided_By = 'ROLE'
    FROM #Result r CROSS APPLY (
        SELECT CASE WHEN SUM(CASE WHEN rp.Permission = 'D' THEN 1 ELSE 0 END) > 0 THEN 'D' ELSE 'A' END AS Permission
        FROM dbo.RolePermission rp INNER JOIN #MyRoles mr ON mr.RoleId = rp.Role_ID
        WHERE rp.Page_ID = r.Page_ID AND rp.Control_ID IS NULL AND (rp.Branch_ID IS NULL OR rp.Branch_ID = @BranchId)
        HAVING COUNT(1) > 0) x
    WHERE r.Permission IS NULL;

    -- 3. sub-menu, 2. menu, 1. nav bar item: user, then role
    DECLARE @s INT = 3;
    WHILE @s >= 1
    BEGIN
        UPDATE r SET Permission = x.Permission, Decided_At_Scope = @s, Decided_By = 'USER'
        FROM #Result r CROSS APPLY (SELECT TOP 1 up.Permission FROM #UP up
            WHERE up.Menu_ID = CASE @s WHEN 3 THEN r.Submenu_ID WHEN 2 THEN r.Menu_ID ELSE r.Nav_ID END
            ORDER BY CASE WHEN up.Branch_ID IS NULL THEN 1 ELSE 0 END) x
        WHERE r.Permission IS NULL;

        UPDATE r SET Permission = x.Permission, Decided_At_Scope = @s, Decided_By = 'ROLE'
        FROM #Result r CROSS APPLY (
            SELECT CASE WHEN SUM(CASE WHEN rp.Permission = 'D' THEN 1 ELSE 0 END) > 0 THEN 'D' ELSE 'A' END AS Permission
            FROM dbo.RolePermission rp INNER JOIN #MyRoles mr ON mr.RoleId = rp.Role_ID
            WHERE rp.Menu_ID = CASE @s WHEN 3 THEN r.Submenu_ID WHEN 2 THEN r.Menu_ID ELSE r.Nav_ID END
              AND (rp.Branch_ID IS NULL OR rp.Branch_ID = @BranchId)
            HAVING COUNT(1) > 0) x
        WHERE r.Permission IS NULL;
        SET @s -= 1;
    END

    UPDATE #Result SET Permission = 'D', Decided_At_Scope = 0, Decided_By = 'NONE' WHERE Permission IS NULL;

    -- Controls still need their page.
    UPDATE r SET Permission = 'D', Decided_At_Scope = 4, Decided_By = 'PAGE'
    FROM #Result r
    INNER JOIN #Result v ON v.Page_ID = r.Page_ID AND v.Control_Code = 'VIEW'
    WHERE r.Control_Code <> 'VIEW' AND r.Permission = 'A' AND v.Permission = 'D';

    SELECT Page_Code, Page_ID, Control_Code, Control_ID, Permission, Decided_At_Scope, Decided_By
    FROM #Result ORDER BY Page_Code, Control_Code;

    DROP TABLE #MyRoles; DROP TABLE #UP; DROP TABLE #Result;
END;
GO

-- The navigation tree to render (RS1 menus, RS2 pages).
CREATE OR ALTER PROCEDURE dbo.usp_Auth_GetNavTree
    @CompanyId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET @CompanyId = 1;   -- one global navigation tree, roles and role permissions (kept under company 1)
    SELECT Menu_ID, Parent_Menu_ID, Menu_Type, Menu_Code, Title, Icon, Sort_Order
    FROM dbo.MenuMaster
    WHERE CompanyId = @CompanyId AND IsActive = 1
    ORDER BY Sort_Order, Menu_ID;

    SELECT Page_ID, Menu_ID, Page_Code, Title, Controller, Action, Area, Icon, Route_Values, Link_Target, Sort_Order
    FROM dbo.PageMaster
    WHERE CompanyId = @CompanyId AND IsActive = 1 AND Show_In_Menu = 1
    ORDER BY Sort_Order, Page_ID;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Auth_GetPermissionVersion
    @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Permission_Version, IsSuperAdmin, IsActive FROM dbo.Users WHERE Id = @UserId;
END;
GO

-- Wrong password: counted; the account locks for @LockMinutes after @MaxAttempts wrong passwords in a row.
CREATE OR ALTER PROCEDURE dbo.usp_Auth_Login_RecordFailure
    @UserId INT, @MaxAttempts INT = 5, @LockMinutes INT = 15
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Users
    SET FailedLoginAttempts = ISNULL(FailedLoginAttempts, 0) + 1,
        Lockout_Until = CASE WHEN @MaxAttempts > 0 AND ISNULL(FailedLoginAttempts, 0) + 1 >= @MaxAttempts
                             THEN DATEADD(MINUTE, @LockMinutes, SYSDATETIME()) ELSE Lockout_Until END
    WHERE Id = @UserId;

    SELECT FailedLoginAttempts, Lockout_Until, @MaxAttempts AS RetryCount FROM dbo.Users WHERE Id = @UserId;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Auth_Login_RecordSuccess
    @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Users SET FailedLoginAttempts = 0, Lockout_Until = NULL, LastLoginDate = SYSDATETIME() WHERE Id = @UserId;
END;
GO

-- Sign-in by e-mail (as ecare360plus): the candidate accounts with their company validity, and whether they hold an HR role.
CREATE OR ALTER PROCEDURE dbo.usp_Auth_Login_Candidates
    @Email NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.Id, u.Username, u.Email, u.PasswordHash, u.FullName, u.FirstName, u.LastName, u.IsActive, u.IsLockedOut,
           u.IsSuperAdmin, u.CompanyId, u.Lockout_Until, u.CentralUserID, u.MustChangePassword,
           c.CompanyName, c.ValidFrom, c.ValidTo,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM dbo.Userroles ur JOIN dbo.roles r ON r.Id = ur.RoleId
                                  WHERE ur.UserId = u.Id AND ur.IsActive = 1) THEN 1 ELSE 0 END AS BIT) AS HasRole
    FROM dbo.Users u
    LEFT JOIN dbo.CompanyMaster c ON c.CompanyId = u.CompanyId
    WHERE u.Email IS NOT NULL AND LOWER(LTRIM(RTRIM(u.Email))) = LOWER(LTRIM(RTRIM(@Email)));
END
GO

-- Active branches the user may sign in to (Super Admin: all active branches).
CREATE OR ALTER PROCEDURE dbo.usp_Auth_User_Branches
    @UserId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Users WHERE Id = @UserId AND IsSuperAdmin = 1)
        SELECT b.BranchID AS BranchId, b.BranchName, b.BranchCode, b.CompanyId, b.IsHOBranch
        FROM dbo.Branchmaster b WHERE b.IsActive = 1 ORDER BY b.IsHOBranch DESC, b.BranchName;
    ELSE
        SELECT DISTINCT b.BranchID AS BranchId, b.BranchName, b.BranchCode, b.CompanyId, b.IsHOBranch
        FROM dbo.UserBranches ub JOIN dbo.Branchmaster b ON b.BranchID = ub.BranchID
        WHERE ub.UserId = @UserId AND ub.IsActive = 1 AND b.IsActive = 1
        ORDER BY b.IsHOBranch DESC, b.BranchName;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Audit_Log
    @CompanyId INT = NULL, @UserId INT = NULL, @Category VARCHAR(30), @Action NVARCHAR(100),
    @Entity NVARCHAR(100) = NULL, @EntityId NVARCHAR(50) = NULL, @Details NVARCHAR(MAX) = NULL, @IpAddress NVARCHAR(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT dbo.AuditLog (CompanyId, UserId, Category, Action, Entity, EntityId, Details, IpAddress)
    VALUES (@CompanyId, @UserId, @Category, @Action, @Entity, @EntityId, @Details, @IpAddress);
END
GO
