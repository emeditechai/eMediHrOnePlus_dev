using eMediHROne.Api.Security;
using eMediHROne.Services.Auth;
using eMediHROne.Shared;
using eMediHROne.Shared.Security;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace eMediHROne.Api.Controllers;

[ApiController]
[Route("api/auth")]
public sealed class AuthController(IAuthService auth, IPermissionService permissions) : ControllerBase
{
    /// <summary>Sign-in check for eMediHROne.Web; only a service token minted by the Web may call it.</summary>
    [HttpPost("login")]
    [Authorize]
    public async Task<ActionResult<ApiResponse<LoginResult>>> Login(LoginRequest request)
    {
        if (User.FindFirst(TokenUse.ClaimType)?.Value != TokenUse.Service) return Unauthorized();
        var result = await auth.LoginAsync(request);
        return result.Success ? ApiResponse<LoginResult>.Ok(result) : ApiResponse<LoginResult>.Fail(result.Message ?? "Sign-in refused.");
    }

    /// <summary>Allowed controls per page for the caller in the branch of the token.</summary>
    [HttpGet("permissions")]
    [Authorize]
    public async Task<ActionResult<ApiResponse<object>>> Permissions()
    {
        var u = HttpContext.CurrentUser();
        var set = await permissions.GetAsync(u.UserId, u.BranchId);
        return ApiResponse<object>.Ok(new { bypass = set.IsBypass, pages = set.Pages.ToDictionary(p => p.Key, p => p.Value.ToArray()) });
    }

    [HttpGet("nav")]
    [Authorize]
    public async Task<ActionResult<ApiResponse<object>>> Nav()
    {
        var u = HttpContext.CurrentUser();
        return ApiResponse<object>.Ok(await permissions.NavTreeAsync(u.UserId, u.BranchId));
    }

    [HttpGet("branches")]
    [Authorize]
    public async Task<ActionResult<ApiResponse<IReadOnlyList<BranchItem>>>> Branches() =>
        ApiResponse<IReadOnlyList<BranchItem>>.Ok(await auth.BranchesAsync(HttpContext.CurrentUser().UserId));
}
