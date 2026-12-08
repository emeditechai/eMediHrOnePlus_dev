using eMediHROne.Web.Extensions;
using eMediHROne.Web.Infrastructure;
using Microsoft.AspNetCore.Mvc;

namespace eMediHROne.Web.Controllers;

/// <summary>An MVC page whose body is one React page: the page name and its starting props go to the bundle.</summary>
public sealed record ReactPageModel(string Page, string Title, string? Icon, object? Props = null);

public abstract class ReactController : Controller
{
    protected IActionResult React(string page, string title, string? icon = null, object? props = null)
    {
        ViewData["Title"] = title;
        return View("~/Views/Shared/ReactPage.cshtml", new ReactPageModel(page, title, icon, props));
    }
}

public sealed class DashboardController : ReactController
{
    [PageAccess("HR_DASHBOARD")]
    public IActionResult Index() => React("dashboard", "HR Dashboard", "bi-speedometer2");
}

public sealed class EmployeesController : ReactController
{
    [PageAccess("HR_EMPLOYEES")]
    public IActionResult Index() => React("employees", "Employee Master", "bi-person-vcard");

    /// <summary>?q= carries id (and optional tab); no id = new employee.</summary>
    [PageAccess("HR_EMPLOYEES")]
    public IActionResult Edit(int? id, string? tab) =>
        React("employee-edit", id is > 0 ? "Employee" : "New Employee", "bi-person-vcard",
              new { employeeId = id ?? 0, tab, listUrl = Url.Action(nameof(Index)) });
}

public sealed class DocumentsController : ReactController
{
    [PageAccess("HR_DOC_VERIFY")]
    public IActionResult Index() => React("document-queue", "Document Verification", "bi-patch-check");
}

public sealed class MastersController : ReactController
{
    [PageAccess("HR_MST_DESIGNATION")] public IActionResult Designations() => React("master-designations", "Designations", "bi-award");
    [PageAccess("HR_MST_GRADE")] public IActionResult Grades() => React("master-grades", "Grades", "bi-bar-chart-steps");
    [PageAccess("HR_MST_EMPTYPE")] public IActionResult EmploymentTypes() => React("master-employment-types", "Employment Types", "bi-briefcase");
    [PageAccess("HR_MST_DOCTYPE")] public IActionResult DocumentTypes() => React("master-document-types", "Document Types & Checklists", "bi-file-earmark-check");
}

public sealed class ReportsController : ReactController
{
    [PageAccess("HR_REPORTS")] public IActionResult Index() => React("reports", "HR Reports", "bi-file-earmark-bar-graph");
}

public sealed class OrgController : ReactController
{
    [PageAccess("ORG_COMPANY")] public IActionResult Company() => React("org-company", "Company", "bi-building");
    [PageAccess("ORG_BRANCH")] public IActionResult Branches() => React("org-branches", "Branches", "bi-diagram-3");
    [PageAccess("ORG_DEPARTMENT")] public IActionResult Departments() => React("org-departments", "Departments", "bi-grid-3x3-gap");
}

public sealed class SecurityController : ReactController
{
    [PageAccess("SEC_USERS")] public IActionResult Users() => React("sec-users", "Users", "bi-person-badge");
    [PageAccess("SEC_ROLES")] public IActionResult Roles() => React("sec-roles", "Roles & Permissions", "bi-shield-check");
}

public sealed class IntegrationController : ReactController
{
    [PageAccess("INT_ECARE_SYNC")] public IActionResult Ecare() => React("ecare-sync", "Sync from ecare360plus", "bi-arrow-repeat");
    [PageAccess("HR_EMP_ONBOARD_ECARE")] public IActionResult Unlinked() => React("ecare-unlinked", "Create Employees from ecare360plus Users", "bi-person-plus");
}

/// <summary>
/// Page links for the React pages. Scripts cannot encrypt, so they ask the server for the ?q= URL of a known page
/// (QUERY_STRING_ENCRYPTION_ARCHITECTURE in ecare360plus: page URLs come from the server).
/// </summary>
[Route("app/link")]
public sealed class LinkController : Controller
{
    public sealed record LinkRequest(string Target, int? Id, string? Tab);

    [HttpPost, ValidateAntiForgeryToken]
    public IActionResult Create([FromBody] LinkRequest r) => r.Target switch
    {
        "employee" => Json(new { url = Url.ActionEncrypted("Edit", "Employees", new { id = r.Id, tab = r.Tab }) }),
        "employee-new" => Json(new { url = Url.Action("Edit", "Employees") }),
        _ => BadRequest()
    };
}
