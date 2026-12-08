using eMediHROne.Services.Data;
using Microsoft.Extensions.Caching.Memory;

namespace eMediHROne.Services.Auth;

/// <summary>Allowed page controls of one user in one branch: page code -> control codes (VIEW, CREATE ...).</summary>
public sealed class PermissionSet(IReadOnlyDictionary<string, HashSet<string>> pages, bool bypass)
{
    public bool IsBypass { get; } = bypass;
    public IReadOnlyDictionary<string, HashSet<string>> Pages { get; } = pages;

    public bool Allows(string pageCode, string control = "VIEW") =>
        IsBypass || Pages.TryGetValue(pageCode, out var c) && c.Contains(control);

    public IReadOnlyCollection<string> ControlsOf(string pageCode) =>
        Pages.TryGetValue(pageCode, out var c) ? c : [];
}

internal sealed class PermissionRow
{
    public string? Page_Code { get; set; }
    public string? Control_Code { get; set; }
    public string? Permission { get; set; }
    public string? Decided_By { get; set; }
}

internal sealed class VersionRow
{
    public int Permission_Version { get; set; }
    public bool IsSuperAdmin { get; set; }
    public bool IsActive { get; set; }
}

public interface IPermissionService
{
    Task<PermissionSet> GetAsync(int userId, int branchId);
    Task<object> NavTreeAsync(int userId, int branchId);
}

/// <summary>
/// usp_Auth_GetEffectivePermissions (same decision as ecare360plus), cached per user, branch and Users.Permission_Version:
/// a change of roles or grants bumps the version, so the next request reads fresh permissions.
/// </summary>
public sealed class PermissionService(IDbConnectionFactory db, IMemoryCache cache) : IPermissionService
{
    private static readonly PermissionSet Empty = new(new Dictionary<string, HashSet<string>>(), false);

    public async Task<PermissionSet> GetAsync(int userId, int branchId)
    {
        var version = await db.RowAsync<VersionRow>("dbo.usp_Auth_GetPermissionVersion", new { UserId = userId });
        if (version is null || !version.IsActive) return Empty;

        var key = $"perm:{userId}:{branchId}:{version.Permission_Version}";
        if (cache.TryGetValue(key, out PermissionSet? cached) && cached is not null) return cached;

        var rows = await db.RowsAsync<PermissionRow>("dbo.usp_Auth_GetEffectivePermissions", new { UserId = userId, BranchId = branchId });
        var pages = rows.Where(r => r.Permission == "A" && r.Page_Code is not null && r.Control_Code is not null)
                        .GroupBy(r => r.Page_Code!, StringComparer.OrdinalIgnoreCase)
                        .ToDictionary(g => g.Key, g => g.Select(r => r.Control_Code!).ToHashSet(StringComparer.OrdinalIgnoreCase),
                                      StringComparer.OrdinalIgnoreCase);
        var set = new PermissionSet(pages, version.IsSuperAdmin);
        cache.Set(key, set, TimeSpan.FromMinutes(10));
        return set;
    }

    /// <summary>The top menu for this user: NAV items with their menus and the pages the user may view.</summary>
    public async Task<object> NavTreeAsync(int userId, int branchId)
    {
        var perms = await GetAsync(userId, branchId);
        var sets = await db.SetsAsync("dbo.usp_Auth_GetNavTree", new { CompanyId = 1 });
        var menus = sets[0];
        var pages = sets[1].Where(p => perms.Allows((string)p.Page_Code)).ToList();

        object? Node(dynamic m)
        {
            int id = m.Menu_ID;
            var childMenus = menus.Where(x => (int?)x.Parent_Menu_ID == id).Select(Node).Where(x => x is not null).ToList();
            var childPages = pages.Where(p => (int?)p.Menu_ID == id)
                                  .Select(p => new { code = (string)p.Page_Code, title = (string)p.Title, controller = (string)p.Controller,
                                                     action = (string)p.Action, icon = (string?)p.Icon })
                                  .ToList();
            if (childMenus.Count == 0 && childPages.Count == 0) return null;
            return new { code = (string)m.Menu_Code, title = (string)m.Title, icon = (string?)m.Icon, menus = childMenus, pages = childPages };
        }

        return menus.Where(m => (string)m.Menu_Type == "NAV").Select(Node).Where(n => n is not null).ToList();
    }
}
