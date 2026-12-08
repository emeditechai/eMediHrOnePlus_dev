using System.ComponentModel.DataAnnotations;
using System.Security.Claims;
using System.Text.Json;
using eMediHROne.Shared.Security;
using eMediHROne.Web.Services;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace eMediHROne.Web.Controllers;

public sealed class LoginViewModel
{
    [Required, EmailAddress, Display(Name = "E-mail")] public string Email { get; set; } = "";
    [Required, DataType(DataType.Password)] public string Password { get; set; } = "";
    public string? ReturnUrl { get; set; }
}

public sealed class BranchChoiceViewModel
{
    public string Ticket { get; set; } = "";
    public string? FullName { get; set; }
    public List<BranchDto> Branches { get; set; } = [];
    public string? ReturnUrl { get; set; }
}

public sealed class BranchDto
{
    public int BranchId { get; set; }
    public string BranchName { get; set; } = "";
    public string? BranchCode { get; set; }
    public int CompanyId { get; set; }
    public bool IsHOBranch { get; set; }
}

public sealed class LoginDto
{
    public int UserId { get; set; }
    public string? FullName { get; set; }
    public string? Email { get; set; }
    public int CompanyId { get; set; }
    public string? CompanyName { get; set; }
    public bool IsSuperAdmin { get; set; }
    public long? CentralUserId { get; set; }
    public List<BranchDto> Branches { get; set; } = [];
}

[AllowAnonymous]
public sealed class AccountController(HrApi api, IDataProtectionProvider protection) : Controller
{
    public const string SignInRateLimit = "signin";
    private IDataProtector Tickets => protection.CreateProtector("eMediHROne.BranchTicket");

    [HttpGet]
    public IActionResult Login(string? returnUrl = null)
    {
        if (User.Identity?.IsAuthenticated == true) return RedirectToAction("Index", "Dashboard");
        return View(new LoginViewModel { ReturnUrl = returnUrl });
    }

    [HttpPost, ValidateAntiForgeryToken, EnableRateLimiting(SignInRateLimit)]
    public async Task<IActionResult> Login(LoginViewModel model)
    {
        if (!ModelState.IsValid) return View(model);
        var res = await api.PostAsync<LoginDto>("api/auth/login",
            new { model.Email, model.Password, Ip = HttpContext.Connection.RemoteIpAddress?.ToString() }, null);
        if (!res.Success || res.Data is null)
        {
            ModelState.AddModelError(string.Empty, res.Message ?? "Sign-in failed.");
            return View(model);
        }

        var login = res.Data;
        if (login.Branches.Count == 1)
            return await SignInAsync(login, login.Branches[0], model.ReturnUrl);

        // several branches: the user picks one; the verified sign-in travels in a protected ticket for 5 minutes
        var ticket = Tickets.ToTimeLimitedDataProtector().Protect(JsonSerializer.Serialize(login), TimeSpan.FromMinutes(5));
        return View("SelectBranch", new BranchChoiceViewModel { Ticket = ticket, FullName = login.FullName, Branches = login.Branches, ReturnUrl = model.ReturnUrl });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> SelectBranch(string ticket, int branchId, string? returnUrl)
    {
        LoginDto? login;
        try { login = JsonSerializer.Deserialize<LoginDto>(Tickets.ToTimeLimitedDataProtector().Unprotect(ticket)); }
        catch (System.Security.Cryptography.CryptographicException) { login = null; }
        var branch = login?.Branches.FirstOrDefault(b => b.BranchId == branchId);
        if (login is null || branch is null)
        {
            TempData["LoginMessage"] = "Your sign-in expired. Please sign in again.";
            return RedirectToAction(nameof(Login));
        }
        return await SignInAsync(login, branch, returnUrl);
    }

    /// <summary>Change the working branch without signing in again (the branches come fresh from the API).</summary>
    [Authorize, HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> SwitchBranch(int branchId)
    {
        var res = await api.GetAsync<List<BranchDto>>("api/auth/branches", User);
        var branch = res.Data?.FirstOrDefault(b => b.BranchId == branchId);
        if (branch is null) return RedirectToAction("Index", "Dashboard");
        api.ForgetUser(User);
        var login = new LoginDto
        {
            UserId = User.Int(HrClaims.UserId) ?? 0, FullName = User.FindFirst(HrClaims.Name)?.Value, Email = User.FindFirst(HrClaims.Email)?.Value,
            CompanyId = User.Int(HrClaims.CompanyId) ?? 0, CompanyName = User.FindFirst("company_name")?.Value, IsSuperAdmin = User.IsSuperAdmin(),
            CentralUserId = long.TryParse(User.FindFirst(HrClaims.CentralUserId)?.Value, out var c) ? c : null, Branches = res.Data!
        };
        return await SignInAsync(login, branch, null);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Logout()
    {
        if (User.Identity?.IsAuthenticated == true) api.ForgetUser(User);
        await HttpContext.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
        return RedirectToAction(nameof(Login));
    }

    [HttpGet]
    public IActionResult Denied() => View("~/Views/Shared/Denied.cshtml");

    private async Task<IActionResult> SignInAsync(LoginDto login, BranchDto branch, string? returnUrl)
    {
        var claims = new List<Claim>
        {
            new(HrClaims.UserId, login.UserId.ToString()),
            new(HrClaims.Name, login.FullName ?? login.Email ?? "User"),
            new(HrClaims.Email, login.Email ?? ""),
            new(HrClaims.CompanyId, branch.CompanyId > 0 ? branch.CompanyId.ToString() : login.CompanyId.ToString()),
            new("company_name", login.CompanyName ?? ""),
            new(HrClaims.BranchId, branch.BranchId.ToString()),
            new(HrClaims.BranchName, branch.BranchName),
            new(HrClaims.SuperAdmin, login.IsSuperAdmin ? "1" : "0"),
            new("branch_count", login.Branches.Count.ToString())
        };
        if (login.CentralUserId is { } central) claims.Add(new Claim(HrClaims.CentralUserId, central.ToString()));

        await HttpContext.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme,
            new ClaimsPrincipal(new ClaimsIdentity(claims, CookieAuthenticationDefaults.AuthenticationScheme, HrClaims.Name, ClaimTypes.Role)));
        return Url.IsLocalUrl(returnUrl) ? Redirect(returnUrl!) : RedirectToAction("Index", "Dashboard");
    }
}
