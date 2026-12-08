using Dapper;
using eMediHROne.Services.Auth;
using eMediHROne.Services.Data;
using eMediHROne.Services.Employees;
using eMediHROne.Shared;

namespace eMediHROne.Services.Admin;

// ── Save requests: property names match the procedures' parameters ──────────────────────────────
public sealed class GradeSave { public int GradeId { get; set; } public string GradeCode { get; set; } = ""; public string GradeName { get; set; } = ""; public decimal? BandMin { get; set; } public decimal? BandMax { get; set; } public int SortOrder { get; set; } public bool IsActive { get; set; } = true; }
public sealed class DesignationSave { public int DesignationId { get; set; } public string DesignationCode { get; set; } = ""; public string DesignationName { get; set; } = ""; public string RoleFamily { get; set; } = "ADMIN"; public bool IsClinical { get; set; } public int? DefaultGradeId { get; set; } public bool IsActive { get; set; } = true; }
public sealed class EmploymentTypeSave { public int EmploymentTypeId { get; set; } public string TypeCode { get; set; } = ""; public string TypeName { get; set; } = ""; public int DefaultProbationMonths { get; set; } public bool IsFixedTerm { get; set; } public bool IsActive { get; set; } = true; }
public sealed class DocumentTypeSave { public int DocumentTypeId { get; set; } public string DocCode { get; set; } = ""; public string DocName { get; set; } = ""; public string Category { get; set; } = "OTHER"; public bool HasNumber { get; set; } public bool HasExpiry { get; set; } public string? IssuingBody { get; set; } public bool OriginalRequired { get; set; } public bool IsActive { get; set; } = true; }
public sealed class ChecklistItem { public int DocumentTypeId { get; set; } public bool IsMandatory { get; set; } = true; public int GraceDays { get; set; } }
public sealed class CompanySave { public string CompanyName { get; set; } = ""; public string? LegalName { get; set; } public string? RegistrationNumber { get; set; } public string? GSTIN { get; set; } public string? PAN { get; set; } public string? Email { get; set; } public string? Phone { get; set; } public string? Website { get; set; } public string? Address { get; set; } public string? Country { get; set; } public string? State { get; set; } public string? City { get; set; } public string? Pincode { get; set; } }
public sealed class BranchSave { public int BranchId { get; set; } public string BranchCode { get; set; } = ""; public string BranchName { get; set; } = ""; public string? Address { get; set; } public string? City { get; set; } public string? State { get; set; } public string? Pincode { get; set; } public string? Country { get; set; } public bool IsHOBranch { get; set; } public bool IsLab { get; set; } public bool IsActive { get; set; } = true; }
public sealed class DepartmentSave { public int DeptId { get; set; } public string DeptCode { get; set; } = ""; public string DeptName { get; set; } = ""; public string DeptType { get; set; } = "OPD"; public bool IsActive { get; set; } = true; }

public sealed class UserSave
{
    public int Id { get; set; }
    public string Username { get; set; } = "";
    public string Email { get; set; } = "";
    public string FullName { get; set; } = "";
    public string? PhoneNumber { get; set; }
    public bool IsActive { get; set; } = true;
    public bool IsLockedOut { get; set; }
    /// <summary>New password (create or reset); never returned.</summary>
    public string? Password { get; set; }
    public bool MustChangePassword { get; set; } = true;
    public List<int> Branches { get; set; } = [];
    public List<int> Roles { get; set; } = [];
    public int? EmployeeId { get; set; }
}

public sealed class RoleSave { public int Id { get; set; } public string Name { get; set; } = ""; public string? Description { get; set; } public string? IconClass { get; set; } }
public sealed class GrantItem { public int? MenuId { get; set; } public int? PageId { get; set; } public int? ControlId { get; set; } public string Permission { get; set; } = "A"; }
public sealed class CreateEmployeeItem { public int UserId { get; set; } public int? BranchId { get; set; } public int? DepartmentId { get; set; } public int? DesignationId { get; set; } public int? EmploymentTypeId { get; set; } }

public interface IAdminService
{
    Task<IReadOnlyList<dynamic>> ListAsync(string proc, UserContext u);
    Task<SaveResult> SaveAsync(string proc, UserContext u, object request);
    Task<IReadOnlyList<dynamic>> ChecklistAsync(UserContext u, int designationId);
    Task<SaveResult> SaveChecklistAsync(UserContext u, int designationId, IReadOnlyList<ChecklistItem> items);
    Task<dynamic?> CompanyAsync(UserContext u);
    Task<SaveResult> SaveCompanyAsync(UserContext u, CompanySave r);

    Task<IReadOnlyList<dynamic>> UsersAsync(UserContext u);
    Task<object?> UserAsync(UserContext u, int id);
    Task<SaveResult> SaveUserAsync(UserContext u, UserSave r, bool mayResetPassword);
    Task<IReadOnlyList<dynamic>> RolesAsync();
    Task<SaveResult> SaveRoleAsync(UserContext u, RoleSave r);
    Task<object> RolePermissionsAsync(int roleId);
    Task<SaveResult> SaveRolePermissionsAsync(UserContext u, int roleId, IReadOnlyList<GrantItem> items);

    Task<object> SyncFromEcareAsync(UserContext u, string sourceDb);
    Task<IReadOnlyList<dynamic>> UnlinkedUsersAsync(UserContext u);
    Task<object> CreateEmployeesAsync(UserContext u, IReadOnlyList<CreateEmployeeItem> items);

    Task<object> DashboardAsync(UserContext u, int? branchId);
    Task<IReadOnlyList<dynamic>> ReportAsync(UserContext u, string report, int? branchId, int? departmentId, string? status);
}

public sealed class AdminService(IDbConnectionFactory db) : IAdminService
{
    /// <summary>Procedures the generic list / save endpoints may call (no others).</summary>
    public static readonly IReadOnlySet<string> Allowed = new HashSet<string>(StringComparer.Ordinal)
    {
        "dbo.usp_Hr_Grade_List", "dbo.usp_Hr_Grade_Save", "dbo.usp_Hr_Designation_List", "dbo.usp_Hr_Designation_Save",
        "dbo.usp_Hr_EmploymentType_List", "dbo.usp_Hr_EmploymentType_Save", "dbo.usp_Hr_DocumentType_List", "dbo.usp_Hr_DocumentType_Save",
        "dbo.usp_Org_Branch_List", "dbo.usp_Org_Branch_Save", "dbo.usp_Org_Department_List", "dbo.usp_Org_Department_Save"
    };

    public Task<IReadOnlyList<dynamic>> ListAsync(string proc, UserContext u)
    {
        if (!Allowed.Contains(proc)) throw new ArgumentException("Procedure not allowed.", nameof(proc));
        return db.RowsAsync(proc, new { u.CompanyId });
    }

    public Task<SaveResult> SaveAsync(string proc, UserContext u, object request)
    {
        if (!Allowed.Contains(proc)) throw new ArgumentException("Procedure not allowed.", nameof(proc));
        var p = new DynamicParameters(request);
        p.Add("CompanyId", u.CompanyId);
        p.Add("UserId", u.UserId);
        return db.SaveAsync(proc, p);
    }

    public Task<IReadOnlyList<dynamic>> ChecklistAsync(UserContext u, int designationId) =>
        db.RowsAsync("dbo.usp_Hr_DesignationDocument_List", new { u.CompanyId, DesignationId = designationId });

    public Task<SaveResult> SaveChecklistAsync(UserContext u, int designationId, IReadOnlyList<ChecklistItem> items) =>
        db.SaveAsync("dbo.usp_Hr_DesignationDocument_Save", new
        {
            u.CompanyId, DesignationId = designationId, u.UserId, Items = System.Text.Json.JsonSerializer.Serialize(items, Json.Camel)
        });

    public async Task<dynamic?> CompanyAsync(UserContext u) =>
        (await db.RowsAsync("dbo.usp_Org_Company_Get", new { u.CompanyId })).FirstOrDefault();

    public Task<SaveResult> SaveCompanyAsync(UserContext u, CompanySave r)
    {
        var p = new DynamicParameters(r);
        p.Add("CompanyId", u.CompanyId);
        p.Add("UserId", u.UserId);
        return db.SaveAsync("dbo.usp_Org_Company_Save", p);
    }

    // ── Security ──────────────────────────────────────────────────────────────────────────────
    public Task<IReadOnlyList<dynamic>> UsersAsync(UserContext u) => db.RowsAsync("dbo.usp_Sec_User_List", new { u.CompanyId });

    public async Task<object?> UserAsync(UserContext u, int id)
    {
        var s = await db.SetsAsync("dbo.usp_Sec_User_Get", new { u.CompanyId, Id = id });
        return new { user = s[0].FirstOrDefault(), branches = s[1], roles = s[2] };
    }

    public Task<SaveResult> SaveUserAsync(UserContext u, UserSave r, bool mayResetPassword)
    {
        string? hash = null;
        if (!string.IsNullOrEmpty(r.Password))
        {
            if (r.Id > 0 && !mayResetPassword)
                return Task.FromResult(new SaveResult { Success = false, Message = "You may not reset passwords." });
            if (r.Password.Length < 8 || !r.Password.Any(char.IsDigit) || !r.Password.Any(char.IsLetter))
                return Task.FromResult(new SaveResult { Success = false, Message = "The password needs at least 8 characters with letters and digits." });
            hash = AuthService.HashPassword(r.Password).Hash;
        }
        return db.SaveAsync("dbo.usp_Sec_User_Save", new
        {
            u.CompanyId, ActorId = u.UserId, r.Id, Username = r.Username.Trim(), r.Email, r.FullName, r.PhoneNumber, r.IsActive, r.IsLockedOut,
            PasswordHash = hash, r.MustChangePassword,
            Branches = System.Text.Json.JsonSerializer.Serialize(r.Branches), Roles = System.Text.Json.JsonSerializer.Serialize(r.Roles),
            r.EmployeeId
        });
    }

    public Task<IReadOnlyList<dynamic>> RolesAsync() => db.RowsAsync("dbo.usp_Sec_Role_List");

    public Task<SaveResult> SaveRoleAsync(UserContext u, RoleSave r) =>
        db.SaveAsync("dbo.usp_Sec_Role_Save", new { ActorId = u.UserId, r.Id, r.Name, r.Description, r.IconClass });

    public async Task<object> RolePermissionsAsync(int roleId)
    {
        var s = await db.SetsAsync("dbo.usp_Sec_RolePermission_Get", new { RoleId = roleId });
        return new { menus = s[0], pages = s[1], controls = s[2], grants = s[3] };
    }

    public Task<SaveResult> SaveRolePermissionsAsync(UserContext u, int roleId, IReadOnlyList<GrantItem> items) =>
        db.SaveAsync("dbo.usp_Sec_RolePermission_Save", new
        {
            ActorId = u.UserId, RoleId = roleId, Items = System.Text.Json.JsonSerializer.Serialize(items, Json.Camel)
        });

    // ── ecare360plus integration ──────────────────────────────────────────────────────────────
    public async Task<object> SyncFromEcareAsync(UserContext u, string sourceDb)
    {
        var s = await db.SetsAsync("dbo.usp_Hr_Sync_FromEcare", new { SourceDb = sourceDb, ActorId = u.UserId });
        var head = s.ElementAtOrDefault(0)?.FirstOrDefault();
        return new { success = (bool?)head?.Success ?? false, message = (string?)head?.Message, counts = s.ElementAtOrDefault(1) ?? [] };
    }

    public Task<IReadOnlyList<dynamic>> UnlinkedUsersAsync(UserContext u) => db.RowsAsync("dbo.usp_Hr_Sync_UnlinkedUsers", new { u.CompanyId });

    public async Task<object> CreateEmployeesAsync(UserContext u, IReadOnlyList<CreateEmployeeItem> items)
    {
        var s = await db.SetsAsync("dbo.usp_Hr_Employee_CreateFromUsers", new
        {
            u.CompanyId, ActorId = u.UserId, Items = System.Text.Json.JsonSerializer.Serialize(items, Json.Camel)
        });
        var head = s.ElementAtOrDefault(0)?.FirstOrDefault();
        return new { message = (string?)head?.Message, results = s.ElementAtOrDefault(1) ?? [] };
    }

    // ── Dashboard and reports ─────────────────────────────────────────────────────────────────
    public async Task<object> DashboardAsync(UserContext u, int? branchId)
    {
        var s = await db.SetsAsync("dbo.usp_Hr_Dashboard", new { u.CompanyId, u.UserId, BranchId = branchId });
        return new { kpi = s[0].FirstOrDefault(), byDepartment = s[1], expiring = s[2], probationDue = s[3] };
    }

    public Task<IReadOnlyList<dynamic>> ReportAsync(UserContext u, string report, int? branchId, int? departmentId, string? status) => report switch
    {
        "employee-register" => db.RowsAsync("dbo.usp_Hr_Report_EmployeeRegister", new { u.CompanyId, u.UserId, BranchId = branchId, Status = status }),
        "document-compliance" => db.RowsAsync("dbo.usp_Hr_Report_DocCompliance", new { u.CompanyId, u.UserId, BranchId = branchId, DepartmentId = departmentId }),
        "credential-register" => db.RowsAsync("dbo.usp_Hr_Report_CredentialRegister", new { u.CompanyId, u.UserId, BranchId = branchId }),
        _ => throw new ArgumentException("Unknown report.", nameof(report))
    };
}
