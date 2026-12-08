using eMediHROne.Api.Security;
using eMediHROne.Services.Employees;
using eMediHROne.Shared;
using Microsoft.AspNetCore.Mvc;

namespace eMediHROne.Api.Controllers;

[ApiController]
[Route("api/employees")]
public sealed class EmployeesController(IEmployeeService employees, IDocumentService documents) : ControllerBase
{
    private const string Page = "HR_EMPLOYEES";

    [HttpGet("lookups")]
    [HrPermission(Page), HrPermission("HR_DOC_VERIFY"), HrPermission("HR_EMP_ONBOARD_ECARE"), HrPermission("HR_REPORTS"),
     HrPermission("HR_MST_DESIGNATION"), HrPermission("HR_MST_DOCTYPE"), HrPermission("SEC_USERS"), HrPermission("HR_DASHBOARD")]
    public async Task<ApiResponse<object>> Lookups() => ApiResponse<object>.Ok(await employees.LookupsAsync(HttpContext.CurrentUser()));

    [HttpGet]
    [HrPermission(Page)]
    public async Task<ApiResponse<PagedResult<IDictionary<string, object?>>>> List([FromQuery] EmployeeListQuery q) =>
        ApiResponse<PagedResult<IDictionary<string, object?>>>.Ok(await employees.ListAsync(HttpContext.CurrentUser(), q));

    [HttpGet("{id:int}")]
    [HrPermission(Page)]
    public async Task<ActionResult<ApiResponse<object>>> Get(int id)
    {
        var e = await employees.GetAsync(HttpContext.CurrentUser(), id, await HttpContext.MayAsync(Page, "VIEW_SENSITIVE"));
        return e is null ? NotFound(ApiResponse<object>.Fail("Employee not found.")) : ApiResponse<object>.Ok(e);
    }

    [HttpPost]
    [HrPermission(Page, "CREATE"), HrPermission(Page, "EDIT")]
    public async Task<ActionResult<ApiResponse<SaveResult>>> Save(EmployeeSaveRequest r)
    {
        // creating needs CREATE, editing needs EDIT
        if (!await HttpContext.MayAsync(Page, r.EmployeeId == 0 ? "CREATE" : "EDIT"))
            return StatusCode(403, ApiResponse<SaveResult>.Fail("You do not have permission for this action."));
        if (string.IsNullOrWhiteSpace(r.FirstName)) return ApiResponse<SaveResult>.Fail("First name is required.");
        if (r.BranchId <= 0) return ApiResponse<SaveResult>.Fail("Branch is required.");
        var result = await employees.SaveAsync(HttpContext.CurrentUser(), r, await HttpContext.MayAsync(Page, "VIEW_SENSITIVE"));
        return result.Success ? ApiResponse<SaveResult>.Ok(result, result.Message) : ApiResponse<SaveResult>.Fail(result.Message ?? "Not saved.");
    }

    [HttpPost("{id:int}/status")]
    [HrPermission(Page, "STATUS"), HrPermission(Page, "APPROVE_GRACE")]
    public async Task<ActionResult<ApiResponse<SaveResult>>> Status(int id, StatusChangeRequest r)
    {
        var control = r.Action == "GRACE" ? "APPROVE_GRACE" : "STATUS";
        if (!await HttpContext.MayAsync(Page, control))
            return StatusCode(403, ApiResponse<SaveResult>.Fail("You do not have permission for this action."));
        return Result(await employees.ChangeStatusAsync(HttpContext.CurrentUser(), id, r));
    }

    [HttpPost("{id:int}/move")]
    [HrPermission(Page, "MOVE")]
    public async Task<ApiResponse<SaveResult>> Move(int id, MoveRequest r) => Result(await employees.MoveAsync(HttpContext.CurrentUser(), id, r));

    [HttpPost("{id:int}/family")]
    [HrPermission(Page, "EDIT")]
    public async Task<ApiResponse<SaveResult>> Family(int id, List<FamilyMember> items) =>
        Result(await employees.SaveFamilyAsync(HttpContext.CurrentUser(), id, items));

    // ── documents of one employee ──────────────────────────────────────────────────────────────
    [HttpGet("{id:int}/documents")]
    [HrPermission(Page), HrPermission("HR_DOC_VERIFY")]
    public async Task<ActionResult<ApiResponse<object>>> Documents(int id)
    {
        var d = await documents.EmployeeDocumentsAsync(HttpContext.CurrentUser(), id);
        return d is null ? NotFound(ApiResponse<object>.Fail("Employee not found.")) : ApiResponse<object>.Ok(d);
    }

    [HttpPost("{id:int}/documents")]
    [HrPermission(Page, "DOC_UPLOAD")]
    [RequestSizeLimit(30 * 1024 * 1024)]
    public async Task<ApiResponse<SaveResult>> Upload(int id, [FromForm] DocumentUpload meta, IFormFile? file)
    {
        await using var stream = file?.OpenReadStream();
        return Result(await documents.UploadAsync(HttpContext.CurrentUser(), id, meta, stream, file?.FileName, file?.ContentType, file?.Length ?? 0));
    }

    private static ApiResponse<SaveResult> Result(SaveResult r) =>
        r.Success ? ApiResponse<SaveResult>.Ok(r, r.Message) : ApiResponse<SaveResult>.Fail(r.Message ?? "Not saved.");
}

[ApiController]
[Route("api/documents")]
public sealed class DocumentsController(IDocumentService documents) : ControllerBase
{
    [HttpGet("queue")]
    [HrPermission("HR_DOC_VERIFY")]
    public async Task<ApiResponse<IReadOnlyList<dynamic>>> Queue(string mode = "PENDING", int? branchId = null, int days = 90) =>
        ApiResponse<IReadOnlyList<dynamic>>.Ok(await documents.QueueAsync(HttpContext.CurrentUser(), mode.ToUpperInvariant(), branchId, Math.Clamp(days, 1, 365)));

    [HttpPost("{id:int}/verify")]
    [HrPermission("HR_DOC_VERIFY", "VERIFY")]
    public async Task<ApiResponse<SaveResult>> Verify(int id, VerifyRequest r)
    {
        var result = await documents.VerifyAsync(HttpContext.CurrentUser(), id, r);
        return result.Success ? ApiResponse<SaveResult>.Ok(result, result.Message) : ApiResponse<SaveResult>.Fail(result.Message ?? "Not saved.");
    }

    [HttpGet("{id:int}/file")]
    [HrPermission("HR_EMPLOYEES"), HrPermission("HR_DOC_VERIFY")]
    public async Task<IActionResult> Download(int id)
    {
        var doc = await documents.OpenAsync(HttpContext.CurrentUser(), id);
        if (doc is null) return NotFound();
        Response.Headers.CacheControl = "no-store";
        Response.Headers.ContentDisposition = new System.Net.Mime.ContentDisposition
            { Inline = true, FileName = doc.Value.Doc.FileName ?? "document" }.ToString();
        return File(doc.Value.Content, doc.Value.Doc.ContentType ?? "application/octet-stream");
    }
}
