using Dapper;
using eMediHROne.Services.Auth;
using eMediHROne.Services.Data;
using eMediHROne.Shared;

namespace eMediHROne.Services.Employees;

public sealed class EmployeeListQuery
{
    public int? BranchId { get; set; }
    public string? Search { get; set; }
    public int? DepartmentId { get; set; }
    public int? DesignationId { get; set; }
    public string? Status { get; set; }
    public string? DocFilter { get; set; }
    public int Page { get; set; } = 1;
    public int PageSize { get; set; } = 25;
}

/// <summary>Fields of usp_Hr_Employee_Save (names match its parameters).</summary>
public sealed class EmployeeSaveRequest
{
    public int EmployeeId { get; set; }
    public string? EmployeeCode { get; set; }
    public int BranchId { get; set; }
    public string? Title { get; set; }
    public string FirstName { get; set; } = "";
    public string? MiddleName { get; set; }
    public string? LastName { get; set; }
    public string? Gender { get; set; }
    public DateTime? DateOfBirth { get; set; }
    public string? BloodGroup { get; set; }
    public string? MaritalStatus { get; set; }
    public string? Nationality { get; set; }
    public string? PersonalEmail { get; set; }
    public string? OfficialEmail { get; set; }
    public string? Mobile { get; set; }
    public string? AlternateMobile { get; set; }
    public string? EmergencyContactName { get; set; }
    public string? EmergencyContactRelation { get; set; }
    public string? EmergencyContactPhone { get; set; }
    public string? CurrentAddress { get; set; }
    public string? CurrentCity { get; set; }
    public string? CurrentState { get; set; }
    public string? CurrentPincode { get; set; }
    public string? PermanentAddress { get; set; }
    public string? PermanentCity { get; set; }
    public string? PermanentState { get; set; }
    public string? PermanentPincode { get; set; }
    public string? AadhaarNo { get; set; }
    public string? PAN { get; set; }
    public string? PassportNo { get; set; }
    public DateTime? PassportExpiry { get; set; }
    public string? UAN { get; set; }
    public string? PFNumber { get; set; }
    public string? ESICNumber { get; set; }
    public bool IsPFApplicable { get; set; } = true;
    public bool IsESIApplicable { get; set; }
    public bool IsEPSEligible { get; set; } = true;
    public string? PTState { get; set; }
    public string? LWFState { get; set; }
    public string TaxRegime { get; set; } = "N";
    public int? DepartmentId { get; set; }
    public string? SubDepartment { get; set; }
    public int? DesignationId { get; set; }
    public int? GradeId { get; set; }
    public int? EmploymentTypeId { get; set; }
    public int? ReportingManagerId { get; set; }
    public DateTime? DateOfJoining { get; set; }
    public DateTime? ProbationEndDate { get; set; }
    public DateTime? ContractEndDate { get; set; }
    public int NoticePeriodDays { get; set; } = 30;
    public string? Qualification { get; set; }
    public string? Specialisation { get; set; }
    public string? CouncilName { get; set; }
    public string? RegistrationNo { get; set; }
    public DateTime? RegistrationExpiry { get; set; }
    public string PayMode { get; set; } = "B";
    public string? BankName { get; set; }
    public string? BankAccountNo { get; set; }
    public string? IFSC { get; set; }
    public string? AccountHolderName { get; set; }
    public string? CostCentre { get; set; }
}

public sealed class StatusChangeRequest
{
    public string Action { get; set; } = "";
    public DateTime? EffectiveDate { get; set; }
    public DateTime? GraceUntil { get; set; }
    public string? Remarks { get; set; }
}

public sealed class MoveRequest
{
    public string EventType { get; set; } = "";
    public DateTime? EffectiveDate { get; set; }
    public int? ToBranchId { get; set; }
    public int? ToDepartmentId { get; set; }
    public int? ToDesignationId { get; set; }
    public int? ToGradeId { get; set; }
    public int? ToManagerId { get; set; }
    public int? ToEmploymentTypeId { get; set; }
    public string? Remarks { get; set; }
}

public sealed class FamilyMember
{
    public string Name { get; set; } = "";
    public string Relation { get; set; } = "";
    public DateTime? DateOfBirth { get; set; }
    public string? Gender { get; set; }
    public string? Mobile { get; set; }
    public bool IsDependent { get; set; }
    public decimal? PfNomineeShare { get; set; }
    public decimal? GratuityNomineeShare { get; set; }
}

public interface IEmployeeService
{
    Task<PagedResult<IDictionary<string, object?>>> ListAsync(UserContext u, EmployeeListQuery q);
    Task<object?> GetAsync(UserContext u, int employeeId, bool showSensitive);
    Task<SaveResult> SaveAsync(UserContext u, EmployeeSaveRequest r, bool showSensitive);
    Task<SaveResult> ChangeStatusAsync(UserContext u, int employeeId, StatusChangeRequest r);
    Task<SaveResult> MoveAsync(UserContext u, int employeeId, MoveRequest r);
    Task<SaveResult> SaveFamilyAsync(UserContext u, int employeeId, IReadOnlyList<FamilyMember> items);
    Task<object> LookupsAsync(UserContext u);
}

public sealed class EmployeeService(IDbConnectionFactory db) : IEmployeeService
{
    private static readonly string[] Sensitive = ["AadhaarNo", "PAN", "PassportNo", "BankAccountNo"];

    public async Task<PagedResult<IDictionary<string, object?>>> ListAsync(UserContext u, EmployeeListQuery q)
    {
        var rows = await db.RowsAsync("dbo.usp_Hr_Employee_List", new
        {
            u.CompanyId, u.UserId, q.BranchId, q.Search, q.DepartmentId, q.DesignationId,
            Status = string.IsNullOrWhiteSpace(q.Status) ? null : q.Status,
            DocFilter = string.IsNullOrWhiteSpace(q.DocFilter) ? null : q.DocFilter,
            q.Page, q.PageSize
        });
        var items = rows.Cast<IDictionary<string, object?>>().ToList();
        var total = items.Count > 0 ? Convert.ToInt32(items[0]["TotalCount"]) : 0;
        foreach (var r in items) r.Remove("TotalCount");
        return new PagedResult<IDictionary<string, object?>> { Items = items, Total = total, Page = q.Page, PageSize = q.PageSize };
    }

    public async Task<object?> GetAsync(UserContext u, int employeeId, bool showSensitive)
    {
        var sets = await db.SetsAsync("dbo.usp_Hr_Employee_Get", new { u.CompanyId, u.UserId, EmployeeId = employeeId });
        if (sets.Count == 0 || sets[0].Count == 0) return null;
        var emp = (IDictionary<string, object?>)sets[0][0];
        emp.Remove("RowVer");
        if (!showSensitive)
            foreach (var k in Sensitive)
                if (emp.TryGetValue(k, out var v) && v is string s && s.Length > 0) emp[k] = Mask(s);
        emp["SensitiveMasked"] = !showSensitive;
        return new { employee = emp, family = sets.ElementAtOrDefault(1) ?? [], events = sets.ElementAtOrDefault(2) ?? [] };
    }

    public async Task<SaveResult> SaveAsync(UserContext u, EmployeeSaveRequest r, bool showSensitive)
    {
        // a user who sees masked identity and bank numbers keeps the stored values: what came back is the mask
        if (!showSensitive && r.EmployeeId > 0)
        {
            await using var con = db.Create();
            var current = await con.QueryFirstOrDefaultAsync(
                "SELECT AadhaarNo, PAN, PassportNo, BankAccountNo FROM dbo.Hr_Employee WHERE EmployeeId = @id AND CompanyId = @c",
                new { id = r.EmployeeId, c = u.CompanyId });
            if (current is not null)
            {
                r.AadhaarNo = current.AadhaarNo; r.PAN = current.PAN; r.PassportNo = current.PassportNo; r.BankAccountNo = current.BankAccountNo;
            }
        }
        var p = new DynamicParameters(r);
        p.Add("CompanyId", u.CompanyId);
        p.Add("UserId", u.UserId);
        return await db.SaveAsync("dbo.usp_Hr_Employee_Save", p);
    }

    public Task<SaveResult> ChangeStatusAsync(UserContext u, int employeeId, StatusChangeRequest r) =>
        db.SaveAsync("dbo.usp_Hr_Employee_ChangeStatus", new
        {
            u.CompanyId, u.UserId, EmployeeId = employeeId, r.Action, EffectiveDate = r.EffectiveDate?.Date, GraceUntil = r.GraceUntil?.Date, r.Remarks
        });

    public Task<SaveResult> MoveAsync(UserContext u, int employeeId, MoveRequest r) =>
        db.SaveAsync("dbo.usp_Hr_Employee_Move", new
        {
            u.CompanyId, u.UserId, EmployeeId = employeeId, r.EventType, EffectiveDate = r.EffectiveDate?.Date,
            r.ToBranchId, r.ToDepartmentId, r.ToDesignationId, r.ToGradeId, r.ToManagerId, r.ToEmploymentTypeId, r.Remarks
        });

    public Task<SaveResult> SaveFamilyAsync(UserContext u, int employeeId, IReadOnlyList<FamilyMember> items) =>
        db.SaveAsync("dbo.usp_Hr_Family_Save", new
        {
            u.CompanyId, u.UserId, EmployeeId = employeeId,
            Items = System.Text.Json.JsonSerializer.Serialize(items, Json.Camel)
        });

    public async Task<object> LookupsAsync(UserContext u)
    {
        var s = await db.SetsAsync("dbo.usp_Hr_Lookups", new { u.CompanyId, u.UserId });
        return new
        {
            branches = s[0], departments = s[1], designations = s[2], grades = s[3],
            employmentTypes = s[4], documentTypes = s[5], managers = s[6]
        };
    }

    public static string Mask(string value) =>
        value.Length <= 4 ? new string('•', value.Length) : new string('•', value.Length - 4) + value[^4..];
}

public static class Json
{
    public static readonly System.Text.Json.JsonSerializerOptions Camel = new(System.Text.Json.JsonSerializerDefaults.Web);
}
