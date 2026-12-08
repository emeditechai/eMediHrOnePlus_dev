-- Employee master, lifecycle, documents and verification, dashboard and reports (SRS 3, 3A, 13).

-- The mandatory-document checklist of one employee with the state of each document.
-- DocStatus: M = missing, P = pending verification, V = verified, R = rejected, W = waived, E = verified but expired.
CREATE OR ALTER FUNCTION dbo.fn_Hr_Checklist (@EmployeeId INT)
RETURNS TABLE
AS
RETURN
    WITH req AS
    (
        SELECT dd.DocumentTypeId,
               CAST(MAX(CAST(dd.IsMandatory AS INT)) AS BIT) AS IsMandatory,
               MIN(dd.GraceDays) AS GraceDays
        FROM dbo.Hr_Employee e
        JOIN dbo.Hr_DesignationDocument dd ON dd.CompanyId = e.CompanyId
             AND (dd.DesignationId IS NULL OR dd.DesignationId = e.DesignationId)
        WHERE e.EmployeeId = @EmployeeId
        GROUP BY dd.DocumentTypeId
    )
    SELECT r.DocumentTypeId, r.IsMandatory, r.GraceDays, d.EmployeeDocumentId, d.ExpiryDate, d.DocumentNo, d.UploadedDate,
           CASE WHEN d.EmployeeDocumentId IS NULL THEN 'M'
                WHEN d.Status = 'V' AND d.ExpiryDate < CAST(GETDATE() AS DATE) THEN 'E'
                ELSE d.Status END AS DocStatus
    FROM req r
    OUTER APPLY (SELECT TOP 1 x.EmployeeDocumentId, x.ExpiryDate, x.DocumentNo, x.UploadedDate, x.Status
                 FROM dbo.Hr_EmployeeDocument x
                 WHERE x.EmployeeId = @EmployeeId AND x.DocumentTypeId = r.DocumentTypeId AND x.IsCurrent = 1
                 ORDER BY x.UploadedDate DESC) d;
GO

-- ── List / get ─────────────────────────────────────────────────────────────────────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Employee_List
    @CompanyId INT, @UserId INT, @BranchId INT = NULL, @Search NVARCHAR(100) = NULL, @DepartmentId INT = NULL,
    @DesignationId INT = NULL, @Status VARCHAR(12) = NULL, @DocFilter VARCHAR(10) = NULL, @Page INT = 1, @PageSize INT = 25
AS
BEGIN
    SET NOCOUNT ON;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), '');
    IF @Page < 1 SET @Page = 1;
    IF @PageSize NOT BETWEEN 1 AND 500 SET @PageSize = 25;

    SELECT e.EmployeeId, e.EmployeeCode, e.FullName, e.Gender, e.Mobile, e.OfficialEmail, e.PhotoPath,
           b.BranchName, d.DeptName AS DepartmentName, ds.DesignationName, g.GradeName, t.TypeName AS EmploymentTypeName,
           e.DateOfJoining, e.Status, e.ProbationEndDate,
           ISNULL(c.DocRequired, 0) AS DocRequired, ISNULL(c.DocPending, 0) AS DocPending, ISNULL(c.DocExpired, 0) AS DocExpired,
           COUNT(1) OVER () AS TotalCount
    FROM dbo.Hr_Employee e
    JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
    JOIN dbo.Branchmaster b ON b.BranchID = e.BranchId
    LEFT JOIN dbo.DepartmentMaster d ON d.DeptId = e.DepartmentId
    LEFT JOIN dbo.Hr_Designation ds ON ds.DesignationId = e.DesignationId
    LEFT JOIN dbo.Hr_Grade g ON g.GradeId = e.GradeId
    LEFT JOIN dbo.Hr_EmploymentType t ON t.EmploymentTypeId = e.EmploymentTypeId
    OUTER APPLY (SELECT COUNT(1) AS DocRequired,
                        SUM(CASE WHEN k.IsMandatory = 1 AND k.DocStatus NOT IN ('V', 'W') THEN 1 ELSE 0 END) AS DocPending,
                        SUM(CASE WHEN k.DocStatus = 'E' THEN 1 ELSE 0 END) AS DocExpired
                 FROM dbo.fn_Hr_Checklist(e.EmployeeId) k) c
    WHERE e.CompanyId = @CompanyId
      AND (@BranchId IS NULL OR e.BranchId = @BranchId)
      AND (@DepartmentId IS NULL OR e.DepartmentId = @DepartmentId)
      AND (@DesignationId IS NULL OR e.DesignationId = @DesignationId)
      AND (@Status IS NULL AND e.Status <> 'EXITED' OR e.Status = @Status OR @Status = 'ALL')
      AND (@DocFilter IS NULL
           OR @DocFilter = 'PENDING' AND ISNULL(c.DocPending, 0) > 0
           OR @DocFilter = 'EXPIRED' AND ISNULL(c.DocExpired, 0) > 0
           OR @DocFilter = 'COMPLETE' AND ISNULL(c.DocPending, 0) = 0)
      AND (@Search IS NULL OR e.FullName LIKE '%' + @Search + '%' OR e.EmployeeCode LIKE @Search + '%'
           OR e.Mobile LIKE '%' + @Search + '%' OR e.OfficialEmail LIKE '%' + @Search + '%')
    ORDER BY e.FullName
    OFFSET (@Page - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Hr_Employee_Get
    @CompanyId INT, @UserId INT, @EmployeeId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Hr_Employee e JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
                   WHERE e.EmployeeId = @EmployeeId AND e.CompanyId = @CompanyId)
        RETURN;

    SELECT e.*, b.BranchName, d.DeptName AS DepartmentName, ds.DesignationName, ds.RoleFamily, ds.IsClinical,
           g.GradeName, t.TypeName AS EmploymentTypeName, m.FullName AS ReportingManagerName,
           hu.Email AS HrUserEmail
    FROM dbo.Hr_Employee e
    JOIN dbo.Branchmaster b ON b.BranchID = e.BranchId
    LEFT JOIN dbo.DepartmentMaster d ON d.DeptId = e.DepartmentId
    LEFT JOIN dbo.Hr_Designation ds ON ds.DesignationId = e.DesignationId
    LEFT JOIN dbo.Hr_Grade g ON g.GradeId = e.GradeId
    LEFT JOIN dbo.Hr_EmploymentType t ON t.EmploymentTypeId = e.EmploymentTypeId
    LEFT JOIN dbo.Hr_Employee m ON m.EmployeeId = e.ReportingManagerId
    LEFT JOIN dbo.Users hu ON hu.Id = e.HrUserId
    WHERE e.EmployeeId = @EmployeeId;

    SELECT FamilyMemberId, Name, Relation, DateOfBirth, Gender, Mobile, IsDependent, PFNomineeShare, GratuityNomineeShare
    FROM dbo.Hr_EmployeeFamily WHERE EmployeeId = @EmployeeId ORDER BY FamilyMemberId;

    SELECT ev.EventId, ev.EventType, ev.EffectiveDate, ev.FromStatus, ev.ToStatus, ev.Remarks, ev.CreatedDate,
           fb.BranchName AS FromBranch, tb.BranchName AS ToBranch,
           fd.DeptName AS FromDepartment, td.DeptName AS ToDepartment,
           fds.DesignationName AS FromDesignation, tds.DesignationName AS ToDesignation,
           fg.GradeName AS FromGrade, tg.GradeName AS ToGrade,
           fm.FullName AS FromManager, tm.FullName AS ToManager,
           ft.TypeName AS FromEmploymentType, tt.TypeName AS ToEmploymentType,
           u.FullName AS CreatedByName
    FROM dbo.Hr_EmployeeEvent ev
    LEFT JOIN dbo.Branchmaster fb ON fb.BranchID = ev.FromBranchId
    LEFT JOIN dbo.Branchmaster tb ON tb.BranchID = ev.ToBranchId
    LEFT JOIN dbo.DepartmentMaster fd ON fd.DeptId = ev.FromDepartmentId
    LEFT JOIN dbo.DepartmentMaster td ON td.DeptId = ev.ToDepartmentId
    LEFT JOIN dbo.Hr_Designation fds ON fds.DesignationId = ev.FromDesignationId
    LEFT JOIN dbo.Hr_Designation tds ON tds.DesignationId = ev.ToDesignationId
    LEFT JOIN dbo.Hr_Grade fg ON fg.GradeId = ev.FromGradeId
    LEFT JOIN dbo.Hr_Grade tg ON tg.GradeId = ev.ToGradeId
    LEFT JOIN dbo.Hr_Employee fm ON fm.EmployeeId = ev.FromManagerId
    LEFT JOIN dbo.Hr_Employee tm ON tm.EmployeeId = ev.ToManagerId
    LEFT JOIN dbo.Hr_EmploymentType ft ON ft.EmploymentTypeId = ev.FromEmploymentTypeId
    LEFT JOIN dbo.Hr_EmploymentType tt ON tt.EmploymentTypeId = ev.ToEmploymentTypeId
    LEFT JOIN dbo.Users u ON u.Id = ev.CreatedBy
    WHERE ev.EmployeeId = @EmployeeId
    ORDER BY ev.EffectiveDate DESC, ev.EventId DESC;
END
GO

-- ── Save (create / edit) ───────────────────────────────────────────────────────────────────────
-- Once an employee has joined, branch, department, designation, grade, manager and employment type change only through
-- dated lifecycle events (usp_Hr_Employee_Move); this procedure keeps them as they are.
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Employee_Save
    @CompanyId INT, @UserId INT, @EmployeeId INT = 0, @EmployeeCode NVARCHAR(30) = NULL, @BranchId INT,
    @Title NVARCHAR(10) = NULL, @FirstName NVARCHAR(100), @MiddleName NVARCHAR(100) = NULL, @LastName NVARCHAR(100) = NULL,
    @Gender CHAR(1) = NULL, @DateOfBirth DATE = NULL, @BloodGroup VARCHAR(5) = NULL, @MaritalStatus CHAR(1) = NULL,
    @Nationality NVARCHAR(50) = NULL, @PersonalEmail NVARCHAR(200) = NULL, @OfficialEmail NVARCHAR(200) = NULL,
    @Mobile NVARCHAR(20) = NULL, @AlternateMobile NVARCHAR(20) = NULL,
    @EmergencyContactName NVARCHAR(150) = NULL, @EmergencyContactRelation NVARCHAR(50) = NULL, @EmergencyContactPhone NVARCHAR(20) = NULL,
    @CurrentAddress NVARCHAR(500) = NULL, @CurrentCity NVARCHAR(100) = NULL, @CurrentState NVARCHAR(100) = NULL, @CurrentPincode NVARCHAR(10) = NULL,
    @PermanentAddress NVARCHAR(500) = NULL, @PermanentCity NVARCHAR(100) = NULL, @PermanentState NVARCHAR(100) = NULL, @PermanentPincode NVARCHAR(10) = NULL,
    @AadhaarNo NVARCHAR(20) = NULL, @PAN NVARCHAR(15) = NULL, @PassportNo NVARCHAR(20) = NULL, @PassportExpiry DATE = NULL,
    @UAN NVARCHAR(20) = NULL, @PFNumber NVARCHAR(30) = NULL, @ESICNumber NVARCHAR(20) = NULL,
    @IsPFApplicable BIT = 1, @IsESIApplicable BIT = 0, @IsEPSEligible BIT = 1, @PTState NVARCHAR(100) = NULL, @LWFState NVARCHAR(100) = NULL,
    @TaxRegime CHAR(1) = 'N',
    @DepartmentId INT = NULL, @SubDepartment NVARCHAR(100) = NULL, @DesignationId INT = NULL, @GradeId INT = NULL,
    @EmploymentTypeId INT = NULL, @ReportingManagerId INT = NULL, @DateOfJoining DATE = NULL, @ProbationEndDate DATE = NULL,
    @ContractEndDate DATE = NULL, @NoticePeriodDays INT = 30,
    @Qualification NVARCHAR(200) = NULL, @Specialisation NVARCHAR(150) = NULL, @CouncilName NVARCHAR(150) = NULL,
    @RegistrationNo NVARCHAR(50) = NULL, @RegistrationExpiry DATE = NULL,
    @PayMode CHAR(1) = 'B', @BankName NVARCHAR(100) = NULL, @BankAccountNo NVARCHAR(30) = NULL, @IFSC NVARCHAR(15) = NULL,
    @AccountHolderName NVARCHAR(150) = NULL, @CostCentre NVARCHAR(50) = NULL,
    @Ecare_UserId INT = NULL, @HrUserId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @PAN = UPPER(NULLIF(LTRIM(RTRIM(@PAN)), ''));
    SET @AadhaarNo = NULLIF(REPLACE(@AadhaarNo, ' ', ''), '');
    SET @IFSC = UPPER(NULLIF(LTRIM(RTRIM(@IFSC)), ''));
    SET @EmployeeCode = NULLIF(LTRIM(RTRIM(@EmployeeCode)), '');

    IF NOT EXISTS (SELECT 1 FROM dbo.fn_Sec_UserBranches(@UserId, @CompanyId) WHERE BranchId = @BranchId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'You do not have access to the selected branch.' AS Message; RETURN; END
    IF @PAN IS NOT NULL AND @PAN NOT LIKE '[A-Z][A-Z][A-Z][A-Z][A-Z][0-9][0-9][0-9][0-9][A-Z]'
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'PAN must look like ABCDE1234F.' AS Message; RETURN; END
    IF @AadhaarNo IS NOT NULL AND (LEN(@AadhaarNo) <> 12 OR @AadhaarNo LIKE '%[^0-9]%')
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Aadhaar number must be 12 digits.' AS Message; RETURN; END
    IF @IFSC IS NOT NULL AND @IFSC NOT LIKE '[A-Z][A-Z][A-Z][A-Z]0[A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9]'
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'IFSC must look like SBIN0001234.' AS Message; RETURN; END
    IF @PAN IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.Hr_Employee WHERE CompanyId = @CompanyId AND PAN = @PAN AND EmployeeId <> @EmployeeId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another employee already has this PAN.' AS Message; RETURN; END
    IF @AadhaarNo IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.Hr_Employee WHERE CompanyId = @CompanyId AND AadhaarNo = @AadhaarNo AND EmployeeId <> @EmployeeId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another employee already has this Aadhaar number.' AS Message; RETURN; END
    IF @EmployeeCode IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.Hr_Employee WHERE CompanyId = @CompanyId AND EmployeeCode = @EmployeeCode AND EmployeeId <> @EmployeeId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Another employee already has this employee code.' AS Message; RETURN; END
    IF @ReportingManagerId IS NOT NULL AND @ReportingManagerId = @EmployeeId
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'An employee cannot report to themselves.' AS Message; RETURN; END

    BEGIN TRAN;
    IF @EmployeeId = 0
    BEGIN
        IF @EmployeeCode IS NULL
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.Hr_CodeSeries WITH (UPDLOCK, HOLDLOCK) WHERE CompanyId = @CompanyId AND SeriesCode = 'EMP')
                INSERT dbo.Hr_CodeSeries (CompanyId, SeriesCode, Prefix, NextNumber, Padding) VALUES (@CompanyId, 'EMP', N'EMP', 1, 5);
            DECLARE @n INT, @prefix NVARCHAR(20), @pad INT;
            UPDATE dbo.Hr_CodeSeries WITH (UPDLOCK)
            SET @n = NextNumber, NextNumber = NextNumber + 1, @prefix = Prefix, @pad = Padding
            WHERE CompanyId = @CompanyId AND SeriesCode = 'EMP';
            SET @EmployeeCode = CONCAT(@prefix, RIGHT(REPLICATE('0', @pad) + CAST(@n AS VARCHAR(10)), @pad));
        END

        IF @ProbationEndDate IS NULL AND @DateOfJoining IS NOT NULL
            SELECT @ProbationEndDate = DATEADD(MONTH, DefaultProbationMonths, @DateOfJoining)
            FROM dbo.Hr_EmploymentType WHERE EmploymentTypeId = @EmploymentTypeId AND DefaultProbationMonths > 0;

        INSERT dbo.Hr_Employee
        (CompanyId, BranchId, EmployeeCode, Title, FirstName, MiddleName, LastName, Gender, DateOfBirth, BloodGroup, MaritalStatus,
         Nationality, PersonalEmail, OfficialEmail, Mobile, AlternateMobile, EmergencyContactName, EmergencyContactRelation,
         EmergencyContactPhone, CurrentAddress, CurrentCity, CurrentState, CurrentPincode, PermanentAddress, PermanentCity,
         PermanentState, PermanentPincode, AadhaarNo, PAN, PassportNo, PassportExpiry, UAN, PFNumber, ESICNumber, IsPFApplicable,
         IsESIApplicable, IsEPSEligible, PTState, LWFState, TaxRegime, DepartmentId, SubDepartment, DesignationId, GradeId,
         EmploymentTypeId, ReportingManagerId, DateOfJoining, ProbationEndDate, ContractEndDate, NoticePeriodDays, Qualification,
         Specialisation, CouncilName, RegistrationNo, RegistrationExpiry, PayMode, BankName, BankAccountNo, IFSC,
         AccountHolderName, CostCentre, Ecare_UserId, HrUserId, Status, CreatedBy)
        VALUES
        (@CompanyId, @BranchId, @EmployeeCode, @Title, @FirstName, @MiddleName, @LastName, @Gender, @DateOfBirth, @BloodGroup, @MaritalStatus,
         @Nationality, @PersonalEmail, @OfficialEmail, @Mobile, @AlternateMobile, @EmergencyContactName, @EmergencyContactRelation,
         @EmergencyContactPhone, @CurrentAddress, @CurrentCity, @CurrentState, @CurrentPincode, @PermanentAddress, @PermanentCity,
         @PermanentState, @PermanentPincode, @AadhaarNo, @PAN, @PassportNo, @PassportExpiry, @UAN, @PFNumber, @ESICNumber, @IsPFApplicable,
         @IsESIApplicable, @IsEPSEligible, @PTState, @LWFState, @TaxRegime, @DepartmentId, @SubDepartment, @DesignationId, @GradeId,
         @EmploymentTypeId, @ReportingManagerId, @DateOfJoining, @ProbationEndDate, @ContractEndDate, @NoticePeriodDays, @Qualification,
         @Specialisation, @CouncilName, @RegistrationNo, @RegistrationExpiry, @PayMode, @BankName, @BankAccountNo, @IFSC,
         @AccountHolderName, @CostCentre, @Ecare_UserId, @HrUserId, 'ONBOARDING', @UserId);
        SET @EmployeeId = SCOPE_IDENTITY();

        INSERT dbo.Hr_EmployeeEvent (EmployeeId, EventType, EffectiveDate, ToBranchId, ToDepartmentId, ToDesignationId, ToGradeId,
                                     ToManagerId, ToEmploymentTypeId, ToStatus, CreatedBy)
        VALUES (@EmployeeId, 'CREATED', CAST(GETDATE() AS DATE), @BranchId, @DepartmentId, @DesignationId, @GradeId,
                @ReportingManagerId, @EmploymentTypeId, 'ONBOARDING', @UserId);
    END
    ELSE
    BEGIN
        DECLARE @status VARCHAR(12);
        SELECT @status = Status FROM dbo.Hr_Employee WHERE EmployeeId = @EmployeeId AND CompanyId = @CompanyId;
        IF @status IS NULL
        BEGIN ROLLBACK; SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Employee not found.' AS Message; RETURN; END
        IF @status = 'EXITED'
        BEGIN ROLLBACK; SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'An exited employee cannot be edited.' AS Message; RETURN; END

        UPDATE dbo.Hr_Employee SET
            EmployeeCode = ISNULL(@EmployeeCode, EmployeeCode), Title = @Title, FirstName = @FirstName, MiddleName = @MiddleName,
            LastName = @LastName, Gender = @Gender, DateOfBirth = @DateOfBirth, BloodGroup = @BloodGroup, MaritalStatus = @MaritalStatus,
            Nationality = @Nationality, PersonalEmail = @PersonalEmail, OfficialEmail = @OfficialEmail, Mobile = @Mobile,
            AlternateMobile = @AlternateMobile, EmergencyContactName = @EmergencyContactName,
            EmergencyContactRelation = @EmergencyContactRelation, EmergencyContactPhone = @EmergencyContactPhone,
            CurrentAddress = @CurrentAddress, CurrentCity = @CurrentCity, CurrentState = @CurrentState, CurrentPincode = @CurrentPincode,
            PermanentAddress = @PermanentAddress, PermanentCity = @PermanentCity, PermanentState = @PermanentState,
            PermanentPincode = @PermanentPincode, AadhaarNo = @AadhaarNo, PAN = @PAN, PassportNo = @PassportNo,
            PassportExpiry = @PassportExpiry, UAN = @UAN, PFNumber = @PFNumber, ESICNumber = @ESICNumber,
            IsPFApplicable = @IsPFApplicable, IsESIApplicable = @IsESIApplicable, IsEPSEligible = @IsEPSEligible,
            PTState = @PTState, LWFState = @LWFState, TaxRegime = @TaxRegime, SubDepartment = @SubDepartment,
            ContractEndDate = @ContractEndDate, NoticePeriodDays = @NoticePeriodDays, Qualification = @Qualification,
            Specialisation = @Specialisation, CouncilName = @CouncilName, RegistrationNo = @RegistrationNo,
            RegistrationExpiry = @RegistrationExpiry, PayMode = @PayMode, BankName = @BankName, BankAccountNo = @BankAccountNo,
            IFSC = @IFSC, AccountHolderName = @AccountHolderName, CostCentre = @CostCentre,
            -- employment placement is editable only before joining
            BranchId           = CASE WHEN Status = 'ONBOARDING' THEN @BranchId ELSE BranchId END,
            DepartmentId       = CASE WHEN Status = 'ONBOARDING' THEN @DepartmentId ELSE DepartmentId END,
            DesignationId      = CASE WHEN Status = 'ONBOARDING' THEN @DesignationId ELSE DesignationId END,
            GradeId            = CASE WHEN Status = 'ONBOARDING' THEN @GradeId ELSE GradeId END,
            EmploymentTypeId   = CASE WHEN Status = 'ONBOARDING' THEN @EmploymentTypeId ELSE EmploymentTypeId END,
            ReportingManagerId = CASE WHEN Status = 'ONBOARDING' THEN @ReportingManagerId ELSE ReportingManagerId END,
            DateOfJoining      = CASE WHEN Status = 'ONBOARDING' THEN @DateOfJoining ELSE DateOfJoining END,
            ProbationEndDate   = ISNULL(@ProbationEndDate, ProbationEndDate),
            ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
        WHERE EmployeeId = @EmployeeId AND CompanyId = @CompanyId;
    END
    COMMIT;
    SELECT @EmployeeId AS Id, CAST(1 AS BIT) AS Success, CONCAT(N'Employee ', @EmployeeCode, N' saved.') AS Message;
END
GO

-- ── Status changes with the document gates (SRS 3A) ────────────────────────────────────────────
-- @Action: JOIN, GRACE (allow joining with documents pending until @GraceUntil), CONFIRM, NOTICE, EXIT.
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Employee_ChangeStatus
    @CompanyId INT, @UserId INT, @EmployeeId INT, @Action VARCHAR(10), @EffectiveDate DATE,
    @GraceUntil DATE = NULL, @Remarks NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @status VARCHAR(12), @grace DATE, @typeId INT, @doj DATE, @branchId INT;
    SELECT @status = Status, @grace = DocGraceUntil, @typeId = EmploymentTypeId, @doj = DateOfJoining, @branchId = BranchId
    FROM dbo.Hr_Employee WHERE EmployeeId = @EmployeeId AND CompanyId = @CompanyId;

    IF @status IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.fn_Sec_UserBranches(@UserId, @CompanyId) WHERE BranchId = @branchId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Employee not found.' AS Message; RETURN; END
    IF @EffectiveDate IS NULL SET @EffectiveDate = CAST(GETDATE() AS DATE);

    -- documents still blocking: mandatory and not verified or waived
    DECLARE @blocking TABLE (DocName NVARCHAR(150), GraceDays INT, DocStatus CHAR(1));
    INSERT @blocking
    SELECT t.DocName, k.GraceDays, k.DocStatus
    FROM dbo.fn_Hr_Checklist(@EmployeeId) k JOIN dbo.Hr_DocumentType t ON t.DocumentTypeId = k.DocumentTypeId
    WHERE k.IsMandatory = 1 AND k.DocStatus NOT IN ('V', 'W');

    DECLARE @newStatus VARCHAR(12), @msg NVARCHAR(MAX);

    IF @Action = 'GRACE'
    BEGIN
        IF @status <> 'ONBOARDING' OR @GraceUntil IS NULL OR @GraceUntil < CAST(GETDATE() AS DATE)
        BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'A grace date in the future is needed, before joining.' AS Message; RETURN; END
        UPDATE dbo.Hr_Employee SET DocGraceUntil = @GraceUntil, ModifiedBy = @UserId, ModifiedDate = SYSDATETIME() WHERE EmployeeId = @EmployeeId;
        INSERT dbo.Hr_EmployeeEvent (EmployeeId, EventType, EffectiveDate, FromStatus, ToStatus, Remarks, CreatedBy)
        VALUES (@EmployeeId, 'GRACE', CAST(GETDATE() AS DATE), @status, @status,
                CONCAT(N'Joining allowed with documents pending until ', FORMAT(@GraceUntil, 'dd MMM yyyy'), N'. ', @Remarks), @UserId);
        SELECT @EmployeeId AS Id, CAST(1 AS BIT) AS Success, N'Grace period recorded.' AS Message;
        RETURN;
    END

    IF @Action = 'JOIN'
    BEGIN
        IF @status <> 'ONBOARDING'
        BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'Only an employee in onboarding can be marked as joined.' AS Message; RETURN; END
        -- documents with no grace days block joining unless HR approved a grace period
        IF EXISTS (SELECT 1 FROM @blocking WHERE GraceDays = 0) AND (@grace IS NULL OR @grace < CAST(GETDATE() AS DATE))
        BEGIN
            SELECT @msg = STRING_AGG(CONCAT(DocName, CASE DocStatus WHEN 'M' THEN N' (missing)' WHEN 'P' THEN N' (awaiting verification)'
                                                         WHEN 'R' THEN N' (rejected)' WHEN 'E' THEN N' (expired)' END), N', ')
            FROM @blocking WHERE GraceDays = 0;
            SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, CONCAT(N'Joining is blocked until these mandatory documents are verified: ', @msg, N'.') AS Message;
            RETURN;
        END
        SET @newStatus = CASE WHEN EXISTS (SELECT 1 FROM dbo.Hr_EmploymentType WHERE EmploymentTypeId = @typeId AND DefaultProbationMonths > 0)
                              THEN 'PROBATION' ELSE 'CONFIRMED' END;
        UPDATE dbo.Hr_Employee
        SET Status = @newStatus, DateOfJoining = @EffectiveDate,
            -- a probation end typed for the planned joining date stays; otherwise it runs from the actual joining date
            ProbationEndDate = CASE WHEN @newStatus <> 'PROBATION' THEN NULL
                                    WHEN ProbationEndDate IS NOT NULL AND DateOfJoining = @EffectiveDate THEN ProbationEndDate
                                    ELSE (SELECT DATEADD(MONTH, DefaultProbationMonths, @EffectiveDate) FROM dbo.Hr_EmploymentType WHERE EmploymentTypeId = @typeId) END,
            ConfirmationDate = CASE WHEN @newStatus = 'CONFIRMED' THEN @EffectiveDate ELSE NULL END,
            ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
        WHERE EmployeeId = @EmployeeId;
        INSERT dbo.Hr_EmployeeEvent (EmployeeId, EventType, EffectiveDate, FromStatus, ToStatus, Remarks, CreatedBy)
        VALUES (@EmployeeId, 'JOINED', @EffectiveDate, @status, @newStatus, @Remarks, @UserId);
        SELECT @EmployeeId AS Id, CAST(1 AS BIT) AS Success,
               CASE WHEN EXISTS (SELECT 1 FROM @blocking) THEN N'Joined. Some mandatory documents are still pending within their grace period.'
                    ELSE N'Joined.' END AS Message;
        RETURN;
    END

    IF @Action = 'CONFIRM'
    BEGIN
        IF @status <> 'PROBATION'
        BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'Only an employee on probation can be confirmed.' AS Message; RETURN; END
        IF EXISTS (SELECT 1 FROM @blocking)
        BEGIN
            SELECT @msg = STRING_AGG(DocName, N', ') FROM @blocking;
            SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, CONCAT(N'Confirmation is blocked until these mandatory documents are verified: ', @msg, N'.') AS Message;
            RETURN;
        END
        UPDATE dbo.Hr_Employee SET Status = 'CONFIRMED', ConfirmationDate = @EffectiveDate, ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
        WHERE EmployeeId = @EmployeeId;
        INSERT dbo.Hr_EmployeeEvent (EmployeeId, EventType, EffectiveDate, FromStatus, ToStatus, Remarks, CreatedBy)
        VALUES (@EmployeeId, 'CONFIRMED', @EffectiveDate, @status, 'CONFIRMED', @Remarks, @UserId);
        SELECT @EmployeeId AS Id, CAST(1 AS BIT) AS Success, N'Employee confirmed.' AS Message;
        RETURN;
    END

    IF @Action = 'NOTICE'
    BEGIN
        IF @status NOT IN ('PROBATION', 'CONFIRMED')
        BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'Only a working employee can be put on notice.' AS Message; RETURN; END
        UPDATE dbo.Hr_Employee SET Status = 'NOTICE', DateOfExit = @EffectiveDate, ExitReason = @Remarks, ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
        WHERE EmployeeId = @EmployeeId;
        INSERT dbo.Hr_EmployeeEvent (EmployeeId, EventType, EffectiveDate, FromStatus, ToStatus, Remarks, CreatedBy)
        VALUES (@EmployeeId, 'NOTICE', CAST(GETDATE() AS DATE), @status, 'NOTICE', CONCAT(N'Last working day ', FORMAT(@EffectiveDate, 'dd MMM yyyy'), N'. ', @Remarks), @UserId);
        SELECT @EmployeeId AS Id, CAST(1 AS BIT) AS Success, N'Notice recorded.' AS Message;
        RETURN;
    END

    IF @Action = 'EXIT'
    BEGIN
        IF @status NOT IN ('ONBOARDING', 'PROBATION', 'CONFIRMED', 'NOTICE')
        BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'The employee has already exited.' AS Message; RETURN; END
        BEGIN TRAN;
        UPDATE dbo.Hr_Employee SET Status = 'EXITED', DateOfExit = @EffectiveDate, ExitReason = ISNULL(@Remarks, ExitReason),
               ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
        WHERE EmployeeId = @EmployeeId;
        -- the employee's own HR login stops with the exit
        UPDATE u SET IsActive = 0, LastModifiedDate = SYSUTCDATETIME(), Permission_Version = Permission_Version + 1
        FROM dbo.Users u JOIN dbo.Hr_Employee e ON e.HrUserId = u.Id
        WHERE e.EmployeeId = @EmployeeId AND u.IsSuperAdmin = 0;
        INSERT dbo.Hr_EmployeeEvent (EmployeeId, EventType, EffectiveDate, FromStatus, ToStatus, Remarks, CreatedBy)
        VALUES (@EmployeeId, 'EXITED', @EffectiveDate, @status, 'EXITED', @Remarks, @UserId);
        COMMIT;
        SELECT @EmployeeId AS Id, CAST(1 AS BIT) AS Success, N'Exit recorded.' AS Message;
        RETURN;
    END

    SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'Unknown action.' AS Message;
END
GO

-- ── Promotion, transfer, redesignation, manager or type change (dated event) ───────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Employee_Move
    @CompanyId INT, @UserId INT, @EmployeeId INT, @EventType VARCHAR(20), @EffectiveDate DATE,
    @ToBranchId INT = NULL, @ToDepartmentId INT = NULL, @ToDesignationId INT = NULL, @ToGradeId INT = NULL,
    @ToManagerId INT = NULL, @ToEmploymentTypeId INT = NULL, @Remarks NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @e TABLE (Status VARCHAR(12), BranchId INT, DepartmentId INT, DesignationId INT, GradeId INT, ManagerId INT, TypeId INT);
    INSERT @e SELECT Status, BranchId, DepartmentId, DesignationId, GradeId, ReportingManagerId, EmploymentTypeId
              FROM dbo.Hr_Employee WHERE EmployeeId = @EmployeeId AND CompanyId = @CompanyId;

    IF NOT EXISTS (SELECT 1 FROM @e e JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Employee not found.' AS Message; RETURN; END
    IF EXISTS (SELECT 1 FROM @e WHERE Status IN ('ONBOARDING', 'EXITED'))
    BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'Before joining, edit the employee directly; an exited employee cannot be moved.' AS Message; RETURN; END
    IF @EventType NOT IN ('PROMOTION', 'TRANSFER', 'REDESIGNATION', 'MANAGER_CHANGE', 'TYPE_CHANGE')
    BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'Unknown change.' AS Message; RETURN; END
    IF @ToBranchId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.fn_Sec_UserBranches(@UserId, @CompanyId) WHERE BranchId = @ToBranchId)
    BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'You do not have access to the new branch.' AS Message; RETURN; END
    IF @ToManagerId = @EmployeeId
    BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'An employee cannot report to themselves.' AS Message; RETURN; END

    BEGIN TRAN;
    INSERT dbo.Hr_EmployeeEvent (EmployeeId, EventType, EffectiveDate,
           FromBranchId, ToBranchId, FromDepartmentId, ToDepartmentId, FromDesignationId, ToDesignationId,
           FromGradeId, ToGradeId, FromManagerId, ToManagerId, FromEmploymentTypeId, ToEmploymentTypeId, Remarks, CreatedBy)
    SELECT @EmployeeId, @EventType, ISNULL(@EffectiveDate, CAST(GETDATE() AS DATE)),
           e.BranchId, CASE WHEN @ToBranchId <> e.BranchId THEN @ToBranchId END,
           e.DepartmentId, CASE WHEN @ToDepartmentId <> ISNULL(e.DepartmentId, 0) THEN @ToDepartmentId END,
           e.DesignationId, CASE WHEN @ToDesignationId <> ISNULL(e.DesignationId, 0) THEN @ToDesignationId END,
           e.GradeId, CASE WHEN @ToGradeId <> ISNULL(e.GradeId, 0) THEN @ToGradeId END,
           e.ManagerId, CASE WHEN @ToManagerId <> ISNULL(e.ManagerId, 0) THEN @ToManagerId END,
           e.TypeId, CASE WHEN @ToEmploymentTypeId <> ISNULL(e.TypeId, 0) THEN @ToEmploymentTypeId END,
           @Remarks, @UserId
    FROM @e e;

    UPDATE dbo.Hr_Employee SET
        BranchId = ISNULL(@ToBranchId, BranchId), DepartmentId = ISNULL(@ToDepartmentId, DepartmentId),
        DesignationId = ISNULL(@ToDesignationId, DesignationId), GradeId = ISNULL(@ToGradeId, GradeId),
        ReportingManagerId = ISNULL(@ToManagerId, ReportingManagerId), EmploymentTypeId = ISNULL(@ToEmploymentTypeId, EmploymentTypeId),
        ModifiedBy = @UserId, ModifiedDate = SYSDATETIME()
    WHERE EmployeeId = @EmployeeId;
    COMMIT;

    DECLARE @newDocs INT = (SELECT COUNT(1) FROM dbo.fn_Hr_Checklist(@EmployeeId) WHERE IsMandatory = 1 AND DocStatus NOT IN ('V', 'W'));
    SELECT @EmployeeId AS Id, CAST(1 AS BIT) AS Success,
           CASE WHEN @ToDesignationId IS NOT NULL AND @newDocs > 0
                THEN CONCAT(N'Change saved. The new designation needs ', @newDocs, N' mandatory document(s) still to be verified.')
                ELSE N'Change saved.' END AS Message;
END
GO

-- ── Family and nominees: replaces the list. @Items JSON array of family members ─────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Family_Save
    @CompanyId INT, @UserId INT, @EmployeeId INT, @Items NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Hr_Employee e JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
                   WHERE e.EmployeeId = @EmployeeId AND e.CompanyId = @CompanyId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Employee not found.' AS Message; RETURN; END

    DECLARE @rows TABLE (Name NVARCHAR(150), Relation NVARCHAR(30), DateOfBirth DATE, Gender CHAR(1), Mobile NVARCHAR(20),
                         IsDependent BIT, PFNomineeShare DECIMAL(5,2), GratuityNomineeShare DECIMAL(5,2));
    INSERT @rows
    SELECT name, relation, dateOfBirth, gender, mobile, ISNULL(isDependent, 0), pfNomineeShare, gratuityNomineeShare
    FROM OPENJSON(@Items) WITH (name NVARCHAR(150), relation NVARCHAR(30), dateOfBirth DATE, gender CHAR(1), mobile NVARCHAR(20),
                                isDependent BIT, pfNomineeShare DECIMAL(5,2), gratuityNomineeShare DECIMAL(5,2))
    WHERE NULLIF(LTRIM(RTRIM(name)), '') IS NOT NULL;

    IF (SELECT ISNULL(SUM(PFNomineeShare), 0) FROM @rows) NOT IN (0, 100)
       OR (SELECT ISNULL(SUM(GratuityNomineeShare), 0) FROM @rows) NOT IN (0, 100)
    BEGIN SELECT @EmployeeId AS Id, CAST(0 AS BIT) AS Success, N'Nominee shares must add up to 100% (or be left empty).' AS Message; RETURN; END

    BEGIN TRAN;
    DELETE dbo.Hr_EmployeeFamily WHERE EmployeeId = @EmployeeId;
    INSERT dbo.Hr_EmployeeFamily (EmployeeId, Name, Relation, DateOfBirth, Gender, Mobile, IsDependent, PFNomineeShare, GratuityNomineeShare, CreatedBy)
    SELECT @EmployeeId, Name, Relation, DateOfBirth, Gender, Mobile, IsDependent, PFNomineeShare, GratuityNomineeShare, @UserId FROM @rows;
    COMMIT;
    SELECT @EmployeeId AS Id, CAST(1 AS BIT) AS Success, N'Family details saved.' AS Message;
END
GO

-- ── Documents ──────────────────────────────────────────────────────────────────────────────────
-- RS1: the checklist with each document's state; RS2: every current document (required or not); RS3: earlier versions.
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Employee_Documents
    @CompanyId INT, @UserId INT, @EmployeeId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Hr_Employee e JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
                   WHERE e.EmployeeId = @EmployeeId AND e.CompanyId = @CompanyId)
        RETURN;

    SELECT k.DocumentTypeId, t.DocName, t.Category, t.HasNumber, t.HasExpiry, k.IsMandatory, k.GraceDays,
           k.EmployeeDocumentId, k.DocumentNo, k.ExpiryDate, k.DocStatus, k.UploadedDate
    FROM dbo.fn_Hr_Checklist(@EmployeeId) k JOIN dbo.Hr_DocumentType t ON t.DocumentTypeId = k.DocumentTypeId
    ORDER BY k.IsMandatory DESC, t.Category, t.DocName;

    SELECT d.EmployeeDocumentId, d.DocumentTypeId, t.DocName, t.Category, d.DocumentNo, d.IssuedBy, d.IssueDate, d.ExpiryDate,
           d.FileName, d.ContentType, d.FileSize, d.VerificationMethod, d.VerificationRemarks, d.VerifiedDate, d.UploadedDate,
           CASE WHEN d.Status = 'V' AND d.ExpiryDate < CAST(GETDATE() AS DATE) THEN 'E' ELSE d.Status END AS DocStatus,
           vu.FullName AS VerifiedByName, uu.FullName AS UploadedByName
    FROM dbo.Hr_EmployeeDocument d
    JOIN dbo.Hr_DocumentType t ON t.DocumentTypeId = d.DocumentTypeId
    LEFT JOIN dbo.Users vu ON vu.Id = d.VerifiedBy
    LEFT JOIN dbo.Users uu ON uu.Id = d.UploadedBy
    WHERE d.EmployeeId = @EmployeeId AND d.IsCurrent = 1
    ORDER BY t.Category, t.DocName;

    SELECT d.EmployeeDocumentId, d.DocumentTypeId, t.DocName, d.DocumentNo, d.ExpiryDate, d.FileName, d.Status AS DocStatus, d.UploadedDate
    FROM dbo.Hr_EmployeeDocument d JOIN dbo.Hr_DocumentType t ON t.DocumentTypeId = d.DocumentTypeId
    WHERE d.EmployeeId = @EmployeeId AND d.IsCurrent = 0
    ORDER BY d.UploadedDate DESC;
END
GO

-- A new document (or a renewal): becomes the current one of its type, the previous one is kept as history.
CREATE OR ALTER PROCEDURE dbo.usp_Hr_EmployeeDocument_Add
    @CompanyId INT, @UserId INT, @EmployeeId INT, @DocumentTypeId INT, @DocumentNo NVARCHAR(60) = NULL,
    @IssuedBy NVARCHAR(150) = NULL, @IssueDate DATE = NULL, @ExpiryDate DATE = NULL, @FileName NVARCHAR(260) = NULL,
    @StoredFile NVARCHAR(100) = NULL, @ContentType NVARCHAR(100) = NULL, @FileSize INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Hr_Employee e JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
                   WHERE e.EmployeeId = @EmployeeId AND e.CompanyId = @CompanyId AND e.Status <> 'EXITED')
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Employee not found or already exited.' AS Message; RETURN; END
    DECLARE @hasNo BIT, @hasExp BIT, @name NVARCHAR(150);
    SELECT @hasNo = HasNumber, @hasExp = HasExpiry, @name = DocName FROM dbo.Hr_DocumentType WHERE DocumentTypeId = @DocumentTypeId AND CompanyId = @CompanyId;
    IF @name IS NULL
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Unknown document type.' AS Message; RETURN; END
    IF @hasNo = 1 AND NULLIF(LTRIM(RTRIM(@DocumentNo)), '') IS NULL
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, CONCAT(@name, N' needs its number.') AS Message; RETURN; END
    IF @hasExp = 1 AND @ExpiryDate IS NULL
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, CONCAT(@name, N' needs its expiry date.') AS Message; RETURN; END
    IF @IssueDate IS NOT NULL AND @ExpiryDate IS NOT NULL AND @ExpiryDate < @IssueDate
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Expiry date cannot be before the issue date.' AS Message; RETURN; END

    DECLARE @id INT;
    BEGIN TRAN;
    UPDATE dbo.Hr_EmployeeDocument SET IsCurrent = 0 WHERE EmployeeId = @EmployeeId AND DocumentTypeId = @DocumentTypeId AND IsCurrent = 1;
    INSERT dbo.Hr_EmployeeDocument (EmployeeId, DocumentTypeId, DocumentNo, IssuedBy, IssueDate, ExpiryDate, FileName, StoredFile,
                                    ContentType, FileSize, Status, UploadedBy)
    VALUES (@EmployeeId, @DocumentTypeId, NULLIF(LTRIM(RTRIM(@DocumentNo)), ''), @IssuedBy, @IssueDate, @ExpiryDate, @FileName, @StoredFile,
            @ContentType, @FileSize, 'P', @UserId);
    SET @id = SCOPE_IDENTITY();
    COMMIT;
    SELECT @id AS Id, CAST(1 AS BIT) AS Success, CONCAT(@name, N' uploaded and waiting for verification.') AS Message;
END
GO

-- Verify (V), reject (R) or waive (W). The person a document belongs to cannot verify it (maker-checker).
CREATE OR ALTER PROCEDURE dbo.usp_Hr_EmployeeDocument_Verify
    @CompanyId INT, @UserId INT, @EmployeeDocumentId INT, @Status CHAR(1), @Method VARCHAR(20) = NULL, @Remarks NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @employeeId INT, @hrUser INT, @branchId INT, @current BIT;
    SELECT @employeeId = e.EmployeeId, @hrUser = e.HrUserId, @branchId = e.BranchId, @current = d.IsCurrent
    FROM dbo.Hr_EmployeeDocument d JOIN dbo.Hr_Employee e ON e.EmployeeId = d.EmployeeId
    WHERE d.EmployeeDocumentId = @EmployeeDocumentId AND e.CompanyId = @CompanyId;

    IF @employeeId IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.fn_Sec_UserBranches(@UserId, @CompanyId) WHERE BranchId = @branchId)
    BEGIN SELECT 0 AS Id, CAST(0 AS BIT) AS Success, N'Document not found.' AS Message; RETURN; END
    IF @current = 0
    BEGIN SELECT @EmployeeDocumentId AS Id, CAST(0 AS BIT) AS Success, N'This is an older version; verify the current document.' AS Message; RETURN; END
    IF @hrUser = @UserId
    BEGIN SELECT @EmployeeDocumentId AS Id, CAST(0 AS BIT) AS Success, N'You cannot verify your own document.' AS Message; RETURN; END
    IF @Status NOT IN ('V', 'R', 'W')
    BEGIN SELECT @EmployeeDocumentId AS Id, CAST(0 AS BIT) AS Success, N'Choose verify, reject or waive.' AS Message; RETURN; END
    IF @Status = 'V' AND @Method IS NULL
    BEGIN SELECT @EmployeeDocumentId AS Id, CAST(0 AS BIT) AS Success, N'Record how the document was verified.' AS Message; RETURN; END
    IF @Status IN ('R', 'W') AND NULLIF(LTRIM(RTRIM(@Remarks)), '') IS NULL
    BEGIN SELECT @EmployeeDocumentId AS Id, CAST(0 AS BIT) AS Success, N'A reason is needed to reject or waive a document.' AS Message; RETURN; END

    UPDATE dbo.Hr_EmployeeDocument
    SET Status = @Status, VerificationMethod = CASE WHEN @Status = 'W' THEN 'WAIVED' WHEN @Status = 'R' THEN @Method ELSE @Method END,
        VerificationRemarks = @Remarks, VerifiedBy = @UserId, VerifiedDate = SYSDATETIME()
    WHERE EmployeeDocumentId = @EmployeeDocumentId;
    SELECT @EmployeeDocumentId AS Id, CAST(1 AS BIT) AS Success,
           CASE @Status WHEN 'V' THEN N'Document verified.' WHEN 'R' THEN N'Document rejected.' ELSE N'Document waived.' END AS Message;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_Hr_EmployeeDocument_Get
    @CompanyId INT, @UserId INT, @EmployeeDocumentId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT d.EmployeeDocumentId, d.EmployeeId, d.FileName, d.StoredFile, d.ContentType, d.FileSize
    FROM dbo.Hr_EmployeeDocument d
    JOIN dbo.Hr_Employee e ON e.EmployeeId = d.EmployeeId
    JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
    WHERE d.EmployeeDocumentId = @EmployeeDocumentId AND e.CompanyId = @CompanyId;
END
GO

-- Work queue for verifiers. @Mode: PENDING (awaiting verification), MISSING (mandatory not uploaded or rejected),
-- EXPIRING (verified, expiring within @Days), EXPIRED.
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Document_Queue
    @CompanyId INT, @UserId INT, @Mode VARCHAR(10) = 'PENDING', @BranchId INT = NULL, @Days INT = 90
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @today DATE = CAST(GETDATE() AS DATE);
    SELECT e.EmployeeId, e.EmployeeCode, e.FullName, e.Status AS EmployeeStatus, b.BranchName, ds.DesignationName,
           t.DocumentTypeId, t.DocName, t.Category, k.IsMandatory, k.GraceDays, k.EmployeeDocumentId, k.DocumentNo, k.ExpiryDate,
           k.DocStatus, k.UploadedDate,
           DATEDIFF(DAY, k.UploadedDate, SYSDATETIME()) AS AgeDays,
           DATEDIFF(DAY, @today, k.ExpiryDate) AS DaysToExpiry
    FROM dbo.Hr_Employee e
    JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
    JOIN dbo.Branchmaster b ON b.BranchID = e.BranchId
    LEFT JOIN dbo.Hr_Designation ds ON ds.DesignationId = e.DesignationId
    CROSS APPLY dbo.fn_Hr_Checklist(e.EmployeeId) k
    JOIN dbo.Hr_DocumentType t ON t.DocumentTypeId = k.DocumentTypeId
    WHERE e.CompanyId = @CompanyId AND e.Status <> 'EXITED'
      AND (@BranchId IS NULL OR e.BranchId = @BranchId)
      AND (   @Mode = 'PENDING'  AND k.DocStatus = 'P'
           OR @Mode = 'MISSING'  AND k.IsMandatory = 1 AND k.DocStatus IN ('M', 'R')
           OR @Mode = 'EXPIRING' AND k.DocStatus = 'V' AND k.ExpiryDate BETWEEN @today AND DATEADD(DAY, @Days, @today)
           OR @Mode = 'EXPIRED'  AND k.DocStatus = 'E')
    ORDER BY CASE WHEN @Mode IN ('EXPIRING', 'EXPIRED') THEN k.ExpiryDate END, k.UploadedDate, e.FullName;
END
GO

-- ── Dashboard ──────────────────────────────────────────────────────────────────────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Dashboard
    @CompanyId INT, @UserId INT, @BranchId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @today DATE = CAST(GETDATE() AS DATE);
    DECLARE @emp TABLE (EmployeeId INT PRIMARY KEY, Status VARCHAR(12), DepartmentId INT, DateOfJoining DATE, ProbationEndDate DATE, Gender CHAR(1));
    INSERT @emp
    SELECT e.EmployeeId, e.Status, e.DepartmentId, e.DateOfJoining, e.ProbationEndDate, e.Gender
    FROM dbo.Hr_Employee e JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
    WHERE e.CompanyId = @CompanyId AND (@BranchId IS NULL OR e.BranchId = @BranchId);

    DECLARE @docs TABLE (EmployeeId INT, IsMandatory BIT, DocStatus CHAR(1), ExpiryDate DATE);
    INSERT @docs SELECT e.EmployeeId, k.IsMandatory, k.DocStatus, k.ExpiryDate
    FROM @emp e CROSS APPLY dbo.fn_Hr_Checklist(e.EmployeeId) k WHERE e.Status <> 'EXITED';

    SELECT
        (SELECT COUNT(1) FROM @emp WHERE Status IN ('PROBATION', 'CONFIRMED', 'NOTICE')) AS ActiveEmployees,
        (SELECT COUNT(1) FROM @emp WHERE Status = 'ONBOARDING') AS Onboarding,
        (SELECT COUNT(1) FROM @emp WHERE Status = 'PROBATION') AS OnProbation,
        (SELECT COUNT(1) FROM @emp WHERE Status = 'CONFIRMED') AS Confirmed,
        (SELECT COUNT(1) FROM @emp WHERE Status = 'NOTICE') AS OnNotice,
        (SELECT COUNT(1) FROM @emp WHERE Status <> 'ONBOARDING' AND DateOfJoining >= DATEFROMPARTS(YEAR(@today), MONTH(@today), 1)) AS JoinedThisMonth,
        (SELECT COUNT(1) FROM @emp WHERE Status = 'PROBATION' AND ProbationEndDate <= DATEADD(DAY, 30, @today)) AS ProbationDue,
        (SELECT COUNT(1) FROM @docs WHERE DocStatus = 'P') AS DocsAwaitingVerification,
        (SELECT COUNT(1) FROM @docs WHERE IsMandatory = 1 AND DocStatus IN ('M', 'R')) AS DocsMissing,
        (SELECT COUNT(1) FROM @docs WHERE DocStatus = 'V' AND ExpiryDate BETWEEN @today AND DATEADD(DAY, 90, @today)) AS DocsExpiring90,
        (SELECT COUNT(1) FROM @docs WHERE DocStatus = 'E') AS DocsExpired,
        CAST(CASE WHEN (SELECT COUNT(1) FROM @docs WHERE IsMandatory = 1) = 0 THEN 100
                  ELSE 100.0 * (SELECT COUNT(1) FROM @docs WHERE IsMandatory = 1 AND DocStatus IN ('V', 'W'))
                       / (SELECT COUNT(1) FROM @docs WHERE IsMandatory = 1) END AS DECIMAL(5,1)) AS DocCompliancePct;

    SELECT ISNULL(d.DeptName, N'Not assigned') AS Label, COUNT(1) AS Value
    FROM @emp e LEFT JOIN dbo.DepartmentMaster d ON d.DeptId = e.DepartmentId
    WHERE e.Status IN ('PROBATION', 'CONFIRMED', 'NOTICE')
    GROUP BY d.DeptName ORDER BY COUNT(1) DESC;

    SELECT TOP 8 e.EmployeeId, e.EmployeeCode, e.FullName, t.DocName, k.ExpiryDate, DATEDIFF(DAY, @today, k.ExpiryDate) AS DaysToExpiry
    FROM @emp x JOIN dbo.Hr_Employee e ON e.EmployeeId = x.EmployeeId
    CROSS APPLY dbo.fn_Hr_Checklist(e.EmployeeId) k JOIN dbo.Hr_DocumentType t ON t.DocumentTypeId = k.DocumentTypeId
    WHERE x.Status <> 'EXITED' AND k.DocStatus IN ('V', 'E') AND k.ExpiryDate <= DATEADD(DAY, 90, @today)
    ORDER BY k.ExpiryDate;

    SELECT TOP 8 e.EmployeeId, e.EmployeeCode, e.FullName, e.ProbationEndDate, ds.DesignationName
    FROM @emp x JOIN dbo.Hr_Employee e ON e.EmployeeId = x.EmployeeId
    LEFT JOIN dbo.Hr_Designation ds ON ds.DesignationId = e.DesignationId
    WHERE x.Status = 'PROBATION' AND e.ProbationEndDate <= DATEADD(DAY, 30, @today)
    ORDER BY e.ProbationEndDate;
END
GO

-- ── Reports ────────────────────────────────────────────────────────────────────────────────────
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Report_EmployeeRegister
    @CompanyId INT, @UserId INT, @BranchId INT = NULL, @Status VARCHAR(12) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.EmployeeCode, e.FullName, CASE e.Gender WHEN 'M' THEN 'Male' WHEN 'F' THEN 'Female' WHEN 'O' THEN 'Other' END AS Gender,
           e.DateOfBirth, e.Mobile, e.OfficialEmail, b.BranchName AS Branch, d.DeptName AS Department, ds.DesignationName AS Designation,
           g.GradeName AS Grade, t.TypeName AS EmploymentType, m.FullName AS ReportingManager, e.DateOfJoining, e.ProbationEndDate,
           e.ConfirmationDate, e.Status, e.DateOfExit, e.UAN, e.ESICNumber, e.CouncilName, e.RegistrationNo, e.RegistrationExpiry
    FROM dbo.Hr_Employee e
    JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
    JOIN dbo.Branchmaster b ON b.BranchID = e.BranchId
    LEFT JOIN dbo.DepartmentMaster d ON d.DeptId = e.DepartmentId
    LEFT JOIN dbo.Hr_Designation ds ON ds.DesignationId = e.DesignationId
    LEFT JOIN dbo.Hr_Grade g ON g.GradeId = e.GradeId
    LEFT JOIN dbo.Hr_EmploymentType t ON t.EmploymentTypeId = e.EmploymentTypeId
    LEFT JOIN dbo.Hr_Employee m ON m.EmployeeId = e.ReportingManagerId
    WHERE e.CompanyId = @CompanyId AND (@BranchId IS NULL OR e.BranchId = @BranchId)
      AND (@Status IS NULL AND e.Status <> 'EXITED' OR e.Status = @Status OR @Status = 'ALL')
    ORDER BY b.BranchName, d.DeptName, e.FullName;
END
GO

-- Staff file completeness per employee (NABH/NABL audits, SRS 3A).
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Report_DocCompliance
    @CompanyId INT, @UserId INT, @BranchId INT = NULL, @DepartmentId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.EmployeeCode, e.FullName, b.BranchName AS Branch, d.DeptName AS Department, ds.DesignationName AS Designation, e.Status,
           SUM(CASE WHEN k.IsMandatory = 1 THEN 1 ELSE 0 END) AS Mandatory,
           SUM(CASE WHEN k.IsMandatory = 1 AND k.DocStatus IN ('V', 'W') THEN 1 ELSE 0 END) AS Verified,
           SUM(CASE WHEN k.DocStatus = 'P' THEN 1 ELSE 0 END) AS AwaitingVerification,
           SUM(CASE WHEN k.IsMandatory = 1 AND k.DocStatus IN ('M', 'R') THEN 1 ELSE 0 END) AS MissingOrRejected,
           SUM(CASE WHEN k.DocStatus = 'E' THEN 1 ELSE 0 END) AS Expired,
           CAST(CASE WHEN SUM(CASE WHEN k.IsMandatory = 1 THEN 1 ELSE 0 END) = 0 THEN 100
                     ELSE 100.0 * SUM(CASE WHEN k.IsMandatory = 1 AND k.DocStatus IN ('V', 'W') THEN 1 ELSE 0 END)
                          / SUM(CASE WHEN k.IsMandatory = 1 THEN 1 ELSE 0 END) END AS DECIMAL(5,1)) AS CompletePct
    FROM dbo.Hr_Employee e
    JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
    JOIN dbo.Branchmaster b ON b.BranchID = e.BranchId
    LEFT JOIN dbo.DepartmentMaster d ON d.DeptId = e.DepartmentId
    LEFT JOIN dbo.Hr_Designation ds ON ds.DesignationId = e.DesignationId
    OUTER APPLY dbo.fn_Hr_Checklist(e.EmployeeId) k
    WHERE e.CompanyId = @CompanyId AND e.Status <> 'EXITED'
      AND (@BranchId IS NULL OR e.BranchId = @BranchId) AND (@DepartmentId IS NULL OR e.DepartmentId = @DepartmentId)
    GROUP BY e.EmployeeCode, e.FullName, b.BranchName, d.DeptName, ds.DesignationName, e.Status
    ORDER BY CompletePct, e.FullName;
END
GO

-- Registration numbers, councils and expiry per clinical employee.
CREATE OR ALTER PROCEDURE dbo.usp_Hr_Report_CredentialRegister
    @CompanyId INT, @UserId INT, @BranchId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @today DATE = CAST(GETDATE() AS DATE);
    SELECT e.EmployeeCode, e.FullName, b.BranchName AS Branch, ds.DesignationName AS Designation, t.DocName AS Credential,
           k.DocumentNo AS RegistrationNo, k.ExpiryDate,
           CASE k.DocStatus WHEN 'M' THEN 'Missing' WHEN 'P' THEN 'Awaiting verification' WHEN 'V' THEN 'Verified'
                            WHEN 'R' THEN 'Rejected' WHEN 'W' THEN 'Waived' WHEN 'E' THEN 'Expired' END AS State,
           DATEDIFF(DAY, @today, k.ExpiryDate) AS DaysToExpiry
    FROM dbo.Hr_Employee e
    JOIN dbo.fn_Sec_UserBranches(@UserId, @CompanyId) ub ON ub.BranchId = e.BranchId
    JOIN dbo.Branchmaster b ON b.BranchID = e.BranchId
    JOIN dbo.Hr_Designation ds ON ds.DesignationId = e.DesignationId AND ds.IsClinical = 1
    CROSS APPLY dbo.fn_Hr_Checklist(e.EmployeeId) k
    JOIN dbo.Hr_DocumentType t ON t.DocumentTypeId = k.DocumentTypeId AND t.Category IN ('REGISTRATION', 'TRAINING')
    WHERE e.CompanyId = @CompanyId AND e.Status <> 'EXITED' AND (@BranchId IS NULL OR e.BranchId = @BranchId)
    ORDER BY CASE WHEN k.ExpiryDate IS NULL THEN 1 ELSE 0 END, k.ExpiryDate, e.FullName;
END
GO
