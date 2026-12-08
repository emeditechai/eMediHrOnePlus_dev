using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Json;
using eMediHROne.Shared;
using eMediHROne.Shared.Security;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Options;

namespace eMediHROne.Web.Services;

/// <summary>
/// Calls eMediHROne.Api. Each call carries a short-lived token signed with the shared key (as ecare360plus EMR.Web does):
/// "obo" for the signed-in user (user, company, branch claims), "service" for the sign-in call itself.
/// </summary>
public sealed class HrApi(IHttpClientFactory factory, IApiTokenService tokens, IOptionsMonitor<ApiAuthOptions> options, IMemoryCache cache)
{
    public const string ClientName = "HrApi";
    public static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web);

    public HttpClient Client => factory.CreateClient(ClientName);

    public string OnBehalfToken(ClaimsPrincipal user)
    {
        var claims = user.Claims.Where(c => c.Type is HrClaims.UserId or HrClaims.Name or HrClaims.Email or HrClaims.CompanyId
                                                  or HrClaims.BranchId or HrClaims.SuperAdmin or HrClaims.CentralUserId);
        return tokens.CreateToken(claims, TokenUse.OnBehalf, TimeSpan.FromSeconds(Math.Max(30, options.CurrentValue.OnBehalfTokenSeconds)));
    }

    public string ServiceToken() => tokens.CreateToken([], TokenUse.Service, TimeSpan.FromSeconds(60));

    public HttpRequestMessage Request(HttpMethod method, string path, ClaimsPrincipal? user)
    {
        var req = new HttpRequestMessage(method, path.TrimStart('/'));
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", user is null ? ServiceToken() : OnBehalfToken(user));
        return req;
    }

    public async Task<ApiResponse<T>> GetAsync<T>(string path, ClaimsPrincipal user)
    {
        using var res = await Client.SendAsync(Request(HttpMethod.Get, path, user));
        return await ReadAsync<T>(res);
    }

    public async Task<ApiResponse<T>> PostAsync<T>(string path, object body, ClaimsPrincipal? user)
    {
        var req = Request(HttpMethod.Post, path, user);
        req.Content = JsonContent.Create(body, options: Json);
        using var res = await Client.SendAsync(req);
        return await ReadAsync<T>(res);
    }

    private static async Task<ApiResponse<T>> ReadAsync<T>(HttpResponseMessage res)
    {
        try
        {
            return await res.Content.ReadFromJsonAsync<ApiResponse<T>>(Json)
                   ?? ApiResponse<T>.Fail($"Empty response ({(int)res.StatusCode}).");
        }
        catch (JsonException)
        {
            return ApiResponse<T>.Fail($"The HR service answered {(int)res.StatusCode}.");
        }
    }

    // ── permissions and menu of the signed-in user, cached for a minute ─────────────────────────
    public sealed class Permissions
    {
        public bool Bypass { get; set; }
        public Dictionary<string, string[]> Pages { get; set; } = new(StringComparer.OrdinalIgnoreCase);
        public bool Allows(string page, string control = "VIEW") =>
            Bypass || Pages.TryGetValue(page, out var c) && c.Contains(control, StringComparer.OrdinalIgnoreCase);
        public string[] Of(string page) => Bypass ? ["*"] : Pages.TryGetValue(page, out var c) ? c : [];
    }

    public async Task<Permissions> PermissionsAsync(ClaimsPrincipal user)
    {
        var key = $"web-perm:{user.Int(HrClaims.UserId)}:{user.Int(HrClaims.BranchId)}";
        if (cache.TryGetValue(key, out Permissions? p) && p is not null) return p;
        var res = await GetAsync<Permissions>("api/auth/permissions", user);
        p = res.Data ?? new Permissions();
        p.Pages = new Dictionary<string, string[]>(p.Pages, StringComparer.OrdinalIgnoreCase);
        if (res.Success) cache.Set(key, p, TimeSpan.FromSeconds(60));
        return p;
    }

    public async Task<JsonElement?> NavAsync(ClaimsPrincipal user)
    {
        var key = $"web-nav:{user.Int(HrClaims.UserId)}:{user.Int(HrClaims.BranchId)}";
        if (cache.TryGetValue(key, out JsonElement nav)) return nav;
        var res = await GetAsync<JsonElement>("api/auth/nav", user);
        if (!res.Success) return null;
        cache.Set(key, res.Data, TimeSpan.FromSeconds(60));
        return res.Data;
    }

    public void ForgetUser(ClaimsPrincipal user)
    {
        cache.Remove($"web-perm:{user.Int(HrClaims.UserId)}:{user.Int(HrClaims.BranchId)}");
        cache.Remove($"web-nav:{user.Int(HrClaims.UserId)}:{user.Int(HrClaims.BranchId)}");
    }
}
