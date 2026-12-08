using eMediHROne.Services.Data;
using eMediHROne.Shared.Security;
using Microsoft.Extensions.Options;

namespace eMediHROne.Services.Auth;

/// <summary>Who is calling: built by the API from the token claims.</summary>
public sealed record UserContext(int UserId, int CompanyId, int BranchId, bool IsSuperAdmin, string? Ip = null);

public sealed class LoginRequest
{
    public string Email { get; set; } = "";
    public string Password { get; set; } = "";
    public string? Ip { get; set; }
}

public sealed class BranchItem
{
    public int BranchId { get; set; }
    public string BranchName { get; set; } = "";
    public string? BranchCode { get; set; }
    public int CompanyId { get; set; }
    public bool IsHOBranch { get; set; }
}

public sealed class LoginResult
{
    public bool Success { get; set; }
    public string? Message { get; set; }
    public int UserId { get; set; }
    public string? FullName { get; set; }
    public string? Email { get; set; }
    public int CompanyId { get; set; }
    public string? CompanyName { get; set; }
    public bool IsSuperAdmin { get; set; }
    public long? CentralUserId { get; set; }
    public bool MustChangePassword { get; set; }
    public List<BranchItem> Branches { get; set; } = [];

    public static LoginResult Refuse(string message) => new() { Success = false, Message = message };
}

internal sealed class LoginCandidate
{
    public int Id { get; set; }
    public string Username { get; set; } = "";
    public string? Email { get; set; }
    public string PasswordHash { get; set; } = "";
    public string? FullName { get; set; }
    public string? FirstName { get; set; }
    public string? LastName { get; set; }
    public bool IsActive { get; set; }
    public bool IsLockedOut { get; set; }
    public bool IsSuperAdmin { get; set; }
    public int CompanyId { get; set; }
    public DateTime? Lockout_Until { get; set; }
    public long? CentralUserID { get; set; }
    public bool MustChangePassword { get; set; }
    public string? CompanyName { get; set; }
    public DateTime? ValidFrom { get; set; }
    public DateTime? ValidTo { get; set; }
    public bool HasRole { get; set; }
}

public interface IAuthService
{
    Task<LoginResult> LoginAsync(LoginRequest request);
    Task<IReadOnlyList<BranchItem>> BranchesAsync(int userId);
}

/// <summary>
/// Sign-in by e-mail and password, with the same rules as ecare360plus: BCrypt hash, temporary lockout after repeated
/// wrong passwords, administrator lock, company Valid From / Valid To (Super Admin exempt), at least one active role.
/// </summary>
public sealed class AuthService(IDbConnectionFactory db, IOptionsMonitor<ApiAuthOptions> options) : IAuthService
{
    public async Task<LoginResult> LoginAsync(LoginRequest request)
    {
        var email = request.Email.Trim();
        if (email.Length == 0 || request.Password.Length == 0) return LoginResult.Refuse("Enter your e-mail and password.");

        var candidates = await db.RowsAsync<LoginCandidate>("dbo.usp_Auth_Login_Candidates", new { Email = email });
        // older records may share an e-mail: the account whose password matches is the one signing in
        var user = candidates.Count == 1 ? candidates[0] : candidates.FirstOrDefault(c => Verify(request.Password, c.PasswordHash));

        if (user is not null && user.Lockout_Until > DateTime.Now)
        {
            await AuditAsync(user, "AuthFailure", "Sign-in refused, account temporarily locked", request.Ip);
            return LoginResult.Refuse($"Your account is locked after too many wrong passwords. Try again after {user.Lockout_Until:hh:mm tt}, or ask the administrator to unlock it.");
        }

        if (user is null || !Verify(request.Password, user.PasswordHash))
        {
            if (user is not null)
            {
                var o = options.CurrentValue;
                var row = await db.RowAsync<(int FailedLoginAttempts, DateTime? Lockout_Until, int RetryCount)>(
                    "dbo.usp_Auth_Login_RecordFailure", new { UserId = user.Id, MaxAttempts = o.MaxFailedAttempts, LockMinutes = o.LockoutMinutes });
                await AuditAsync(user, "AuthFailure", "Wrong password", request.Ip);
                if (row.Lockout_Until > DateTime.Now)
                    return LoginResult.Refuse($"Too many wrong passwords. Your account is locked until {row.Lockout_Until:hh:mm tt}.");
                var left = Math.Max(0, row.RetryCount - row.FailedLoginAttempts);
                return LoginResult.Refuse($"Invalid e-mail or password. {left} attempt{(left == 1 ? "" : "s")} left before the account is locked.");
            }
            return LoginResult.Refuse("Invalid e-mail or password.");
        }

        if (!user.IsActive || user.IsLockedOut)
        {
            await AuditAsync(user, "AuthFailure", "Inactive or locked user", request.Ip);
            return LoginResult.Refuse("User is inactive or locked out. Contact the administrator.");
        }

        if (!user.IsSuperAdmin)
        {
            var today = DateTime.Today;
            if (user.ValidFrom > today || user.ValidTo < today)
                return LoginResult.Refuse($"{user.CompanyName}'s subscription is valid from {user.ValidFrom:dd MMM yyyy} to {user.ValidTo:dd MMM yyyy}. Contact the administrator.");
            if (!user.HasRole)
            {
                await AuditAsync(user, "AuthFailure", "No HR role", request.Ip);
                return LoginResult.Refuse("You have no role in eMediHROne+. Ask the HR administrator to grant you access.");
            }
        }

        var branches = (await BranchesAsync(user.Id)).ToList();
        if (branches.Count == 0) return LoginResult.Refuse("No active branch is mapped to your account.");

        await db.RowsAsync("dbo.usp_Auth_Login_RecordSuccess", new { UserId = user.Id });
        await AuditAsync(user, "AuthSuccess", "Signed in", request.Ip);

        return new LoginResult
        {
            Success = true,
            UserId = user.Id,
            FullName = string.IsNullOrWhiteSpace(user.FullName) ? $"{user.FirstName} {user.LastName}".Trim() : user.FullName,
            Email = user.Email,
            CompanyId = user.CompanyId,
            CompanyName = user.CompanyName,
            IsSuperAdmin = user.IsSuperAdmin,
            CentralUserId = user.CentralUserID,
            MustChangePassword = user.MustChangePassword,
            Branches = branches
        };
    }

    public Task<IReadOnlyList<BranchItem>> BranchesAsync(int userId) =>
        db.RowsAsync<BranchItem>("dbo.usp_Auth_User_Branches", new { UserId = userId });

    private static bool Verify(string password, string hash)
    {
        try { return BCrypt.Net.BCrypt.Verify(password, hash); }
        catch (BCrypt.Net.SaltParseException) { return false; }
    }

    private Task AuditAsync(LoginCandidate user, string category, string action, string? ip) =>
        db.RowsAsync("dbo.usp_Audit_Log", new { user.CompanyId, UserId = user.Id, Category = category, Action = action, Entity = "Login", IpAddress = ip });

    public static (string Hash, string Salt) HashPassword(string password)
    {
        var salt = BCrypt.Net.BCrypt.GenerateSalt(12);
        return (BCrypt.Net.BCrypt.HashPassword(password, salt), salt);
    }
}
