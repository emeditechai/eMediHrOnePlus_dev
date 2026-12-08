using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace eMediHROne.Shared.Security;

/// <summary>
/// "ApiAuth" section, identical in eMediHROne.Web and eMediHROne.Api. Same token format and signing scheme as
/// ecare360plus (EMR.Shared.Security.ApiTokens): HMAC-SHA256 JWT, shared signing key, token_use claim.
/// </summary>
public sealed class ApiAuthOptions
{
    public const string SectionName = "ApiAuth";

    /// <summary>At least 32 bytes. Same value as ecare360plus to let its tokens be trusted later (environment variable ApiAuth__SigningKey).</summary>
    public string SigningKey { get; set; } = string.Empty;
    public string Issuer { get; set; } = "EMR";
    public string Audience { get; set; } = "eMediHROne.Api";

    /// <summary>Audiences the API accepts besides its own; add "EMR.Api" to trust ecare360plus tokens once user ids are linked.</summary>
    public string[] AdditionalAudiences { get; set; } = [];

    public int OnBehalfTokenSeconds { get; set; } = 120;
    public int AccessTokenMinutes { get; set; } = 15;
    public int MaxFailedAttempts { get; set; } = 5;
    public int LockoutMinutes { get; set; } = 15;
}

public static class TokenUse
{
    public const string ClaimType = "token_use";
    /// <summary>Minted by eMediHROne.Web for one signed-in user's call.</summary>
    public const string OnBehalf = "obo";
    /// <summary>Minted by eMediHROne.Web when no user is signed in (the sign-in call itself).</summary>
    public const string Service = "service";
}

/// <summary>Claims carried in the cookie and in on-behalf tokens.</summary>
public static class HrClaims
{
    public const string UserId = ClaimTypes.NameIdentifier;
    public const string Name = ClaimTypes.Name;
    public const string Email = ClaimTypes.Email;
    public const string CompanyId = "company_id";
    public const string BranchId = "branch_id";
    public const string BranchName = "branch_name";
    public const string SuperAdmin = "super_admin";
    public const string CentralUserId = "central_user_id";

    public static int? Int(this ClaimsPrincipal user, string type) =>
        int.TryParse(user.FindFirst(type)?.Value, out var v) ? v : null;

    public static bool IsSuperAdmin(this ClaimsPrincipal user) => user.FindFirst(SuperAdmin)?.Value == "1";
}

public interface IApiTokenService
{
    string CreateToken(IEnumerable<Claim> claims, string tokenUse, TimeSpan lifetime);
    TokenValidationParameters ValidationParameters();
}

public sealed class ApiTokenService(IOptionsMonitor<ApiAuthOptions> options) : IApiTokenService
{
    private readonly JsonWebTokenHandler _handler = new() { SetDefaultTimesOnTokenCreation = true };

    private SymmetricSecurityKey Key()
    {
        var key = options.CurrentValue.SigningKey;
        if (string.IsNullOrWhiteSpace(key) || Encoding.UTF8.GetByteCount(key) < 32)
            throw new InvalidOperationException("ApiAuth:SigningKey must be set to at least 32 characters in eMediHROne.Web and eMediHROne.Api.");
        return new SymmetricSecurityKey(Encoding.UTF8.GetBytes(key));
    }

    public string CreateToken(IEnumerable<Claim> claims, string tokenUse, TimeSpan lifetime)
    {
        var o = options.CurrentValue;
        var identity = new ClaimsIdentity(claims);
        identity.AddClaim(new Claim(TokenUse.ClaimType, tokenUse));
        return _handler.CreateToken(new SecurityTokenDescriptor
        {
            Issuer = o.Issuer,
            Audience = o.Audience,
            Subject = identity,
            Expires = DateTime.UtcNow.Add(lifetime),
            SigningCredentials = new SigningCredentials(Key(), SecurityAlgorithms.HmacSha256)
        });
    }

    public TokenValidationParameters ValidationParameters()
    {
        var o = options.CurrentValue;
        return new TokenValidationParameters
        {
            ValidateIssuer = true, ValidIssuer = o.Issuer,
            ValidateAudience = true, ValidAudiences = [o.Audience, .. o.AdditionalAudiences],
            ValidateIssuerSigningKey = true, IssuerSigningKey = Key(),
            ValidateLifetime = true, ClockSkew = TimeSpan.FromSeconds(30),
            ValidAlgorithms = [SecurityAlgorithms.HmacSha256]
        };
    }

    public static string NewRandomKey() => Base64UrlEncoder.Encode(RandomNumberGenerator.GetBytes(48));
}
