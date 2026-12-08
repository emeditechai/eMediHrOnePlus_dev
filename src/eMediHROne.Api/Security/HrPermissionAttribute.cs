using eMediHROne.Services.Auth;
using eMediHROne.Shared;
using eMediHROne.Shared.Security;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;

namespace eMediHROne.Api.Security;

/// <summary>
/// The caller must hold this page control (PageMaster.Page_Code / PageControlMaster.Control_Code) in the branch of the
/// token, decided by usp_Auth_GetEffectivePermissions. Several codes = any one of them.
/// </summary>
[AttributeUsage(AttributeTargets.Method | AttributeTargets.Class, AllowMultiple = true)]
public sealed class HrPermissionAttribute(string pageCode, string control = "VIEW") : Attribute, IAsyncAuthorizationFilter
{
    public string PageCode { get; } = pageCode;
    public string Control { get; } = control;

    public async Task OnAuthorizationAsync(AuthorizationFilterContext context)
    {
        var user = context.HttpContext.User;
        if (user.Identity?.IsAuthenticated != true || user.FindFirst(TokenUse.ClaimType)?.Value != TokenUse.OnBehalf)
        {
            context.Result = new UnauthorizedResult();
            return;
        }
        var u = context.HttpContext.CurrentUser();
        var perms = await context.HttpContext.RequestServices.GetRequiredService<IPermissionService>().GetAsync(u.UserId, u.BranchId);
        // several attributes on one action: any of them is enough
        var all = context.ActionDescriptor.EndpointMetadata.OfType<HrPermissionAttribute>().ToList();
        if (all.Any(a => perms.Allows(a.PageCode, a.Control))) return;
        context.Result = new ObjectResult(ApiResponse<object>.Fail("You do not have permission for this action.")) { StatusCode = 403 };
    }
}

public static class CurrentUserExtensions
{
    public static UserContext CurrentUser(this HttpContext http)
    {
        var u = http.User;
        return new UserContext(u.Int(HrClaims.UserId) ?? 0, u.Int(HrClaims.CompanyId) ?? 0, u.Int(HrClaims.BranchId) ?? 0,
                               u.IsSuperAdmin(), http.Connection.RemoteIpAddress?.ToString());
    }

    public static async Task<bool> MayAsync(this HttpContext http, string pageCode, string control)
    {
        var u = http.CurrentUser();
        return (await http.RequestServices.GetRequiredService<IPermissionService>().GetAsync(u.UserId, u.BranchId)).Allows(pageCode, control);
    }
}
