using eMediHROne.Api.Security;
using eMediHROne.Services.Admin;
using eMediHROne.Shared;
using Microsoft.AspNetCore.Mvc;

namespace eMediHROne.Api.Controllers;

internal static class R
{
    public static ApiResponse<SaveResult> Of(SaveResult r) =>
        r.Success ? ApiResponse<SaveResult>.Ok(r, r.Message) : ApiResponse<SaveResult>.Fail(r.Message ?? "Not saved.");
}

[ApiController]
[Route("api/masters")]
public sealed class MastersController(IAdminService admin) : ControllerBase
{
    [HttpGet("grades")] [HrPermission("HR_MST_GRADE")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> Grades() => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.ListAsync("dbo.usp_Hr_Grade_List", HttpContext.CurrentUser()));
    [HttpPost("grades")] [HrPermission("HR_MST_GRADE", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveGrade(GradeSave r) => R.Of(await admin.SaveAsync("dbo.usp_Hr_Grade_Save", HttpContext.CurrentUser(), r));

    [HttpGet("designations")] [HrPermission("HR_MST_DESIGNATION"), HrPermission("HR_MST_DOCTYPE")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> Designations() => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.ListAsync("dbo.usp_Hr_Designation_List", HttpContext.CurrentUser()));
    [HttpPost("designations")] [HrPermission("HR_MST_DESIGNATION", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveDesignation(DesignationSave r) => R.Of(await admin.SaveAsync("dbo.usp_Hr_Designation_Save", HttpContext.CurrentUser(), r));

    [HttpGet("employment-types")] [HrPermission("HR_MST_EMPTYPE")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> EmploymentTypes() => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.ListAsync("dbo.usp_Hr_EmploymentType_List", HttpContext.CurrentUser()));
    [HttpPost("employment-types")] [HrPermission("HR_MST_EMPTYPE", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveEmploymentType(EmploymentTypeSave r) => R.Of(await admin.SaveAsync("dbo.usp_Hr_EmploymentType_Save", HttpContext.CurrentUser(), r));

    [HttpGet("document-types")] [HrPermission("HR_MST_DOCTYPE")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> DocumentTypes() => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.ListAsync("dbo.usp_Hr_DocumentType_List", HttpContext.CurrentUser()));
    [HttpPost("document-types")] [HrPermission("HR_MST_DOCTYPE", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveDocumentType(DocumentTypeSave r) => R.Of(await admin.SaveAsync("dbo.usp_Hr_DocumentType_Save", HttpContext.CurrentUser(), r));

    /// <summary>Checklist of a designation; 0 = documents required from all employees.</summary>
    [HttpGet("checklist/{designationId:int}")] [HrPermission("HR_MST_DOCTYPE")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> Checklist(int designationId) => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.ChecklistAsync(HttpContext.CurrentUser(), designationId));
    [HttpPost("checklist/{designationId:int}")] [HrPermission("HR_MST_DOCTYPE", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveChecklist(int designationId, List<ChecklistItem> items) => R.Of(await admin.SaveChecklistAsync(HttpContext.CurrentUser(), designationId, items));
}

[ApiController]
[Route("api/org")]
public sealed class OrgController(IAdminService admin) : ControllerBase
{
    [HttpGet("company")] [HrPermission("ORG_COMPANY")]
    public async Task<ApiResponse<object>> Company() => ApiResponse<object>.Ok(await admin.CompanyAsync(HttpContext.CurrentUser()));
    [HttpPost("company")] [HrPermission("ORG_COMPANY", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveCompany(CompanySave r) => R.Of(await admin.SaveCompanyAsync(HttpContext.CurrentUser(), r));

    [HttpGet("branches")] [HrPermission("ORG_BRANCH")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> Branches() => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.ListAsync("dbo.usp_Org_Branch_List", HttpContext.CurrentUser()));
    [HttpPost("branches")] [HrPermission("ORG_BRANCH", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveBranch(BranchSave r) => R.Of(await admin.SaveAsync("dbo.usp_Org_Branch_Save", HttpContext.CurrentUser(), r));

    [HttpGet("departments")] [HrPermission("ORG_DEPARTMENT")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> Departments() => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.ListAsync("dbo.usp_Org_Department_List", HttpContext.CurrentUser()));
    [HttpPost("departments")] [HrPermission("ORG_DEPARTMENT", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveDepartment(DepartmentSave r) => R.Of(await admin.SaveAsync("dbo.usp_Org_Department_Save", HttpContext.CurrentUser(), r));
}

[ApiController]
[Route("api/security")]
public sealed class SecurityController(IAdminService admin) : ControllerBase
{
    [HttpGet("users")] [HrPermission("SEC_USERS")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> Users() => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.UsersAsync(HttpContext.CurrentUser()));
    [HttpGet("users/{id:int}")] [HrPermission("SEC_USERS")]
    public async Task<ApiResponse<object>> GetUser(int id) => ApiResponse<object>.Ok(await admin.UserAsync(HttpContext.CurrentUser(), id));
    [HttpPost("users")] [HrPermission("SEC_USERS", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveUser(UserSave r) =>
        R.Of(await admin.SaveUserAsync(HttpContext.CurrentUser(), r, await HttpContext.MayAsync("SEC_USERS", "RESET_PASSWORD")));

    [HttpGet("roles")] [HrPermission("SEC_ROLES"), HrPermission("SEC_USERS")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> Roles() => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.RolesAsync());
    [HttpPost("roles")] [HrPermission("SEC_ROLES", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveRole(RoleSave r) => R.Of(await admin.SaveRoleAsync(HttpContext.CurrentUser(), r));
    [HttpGet("roles/{id:int}/permissions")] [HrPermission("SEC_ROLES")]
    public async Task<ApiResponse<object>> RolePermissions(int id) => ApiResponse<object>.Ok(await admin.RolePermissionsAsync(id));
    [HttpPost("roles/{id:int}/permissions")] [HrPermission("SEC_ROLES", "SAVE")]
    public async Task<ApiResponse<SaveResult>> SaveRolePermissions(int id, List<GrantItem> items) => R.Of(await admin.SaveRolePermissionsAsync(HttpContext.CurrentUser(), id, items));
}

[ApiController]
[Route("api/integration/ecare")]
public sealed class IntegrationController(IAdminService admin, IConfiguration configuration) : ControllerBase
{
    [HttpPost("sync")] [HrPermission("INT_ECARE_SYNC", "RUN")]
    public async Task<ApiResponse<object>> Sync() =>
        ApiResponse<object>.Ok(await admin.SyncFromEcareAsync(HttpContext.CurrentUser(), configuration["Ecare:SourceDatabase"] ?? "Dev_EMR"));

    [HttpGet("source")] [HrPermission("INT_ECARE_SYNC")]
    public ApiResponse<object> Source() => ApiResponse<object>.Ok(new { database = configuration["Ecare:SourceDatabase"] ?? "Dev_EMR" });

    [HttpGet("unlinked")] [HrPermission("HR_EMP_ONBOARD_ECARE")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> Unlinked() => ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.UnlinkedUsersAsync(HttpContext.CurrentUser()));

    [HttpPost("create-employees")] [HrPermission("HR_EMP_ONBOARD_ECARE", "CREATE")]
    public async Task<ApiResponse<object>> CreateEmployees(List<CreateEmployeeItem> items) =>
        ApiResponse<object>.Ok(await admin.CreateEmployeesAsync(HttpContext.CurrentUser(), items));
}

[ApiController]
[Route("api")]
public sealed class DashboardReportsController(IAdminService admin) : ControllerBase
{
    [HttpGet("dashboard")] [HrPermission("HR_DASHBOARD")]
    public async Task<ApiResponse<object>> Dashboard(int? branchId) => ApiResponse<object>.Ok(await admin.DashboardAsync(HttpContext.CurrentUser(), branchId));

    [HttpGet("reports/{report}")] [HrPermission("HR_REPORTS")]
    public async Task<ActionResult<ApiResponse<IReadOnlyList<dynamic>>>> Report(string report, int? branchId, int? departmentId, string? status)
    {
        if (report is not ("employee-register" or "document-compliance" or "credential-register"))
            return NotFound(ApiResponse<IReadOnlyList<dynamic>>.Fail("Unknown report."));
        return ApiResponse<IReadOnlyList<dynamic>>.Ok(await admin.ReportAsync(HttpContext.CurrentUser(), report, branchId, departmentId, status));
    }
}
