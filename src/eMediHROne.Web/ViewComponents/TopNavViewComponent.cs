using System.Text.Json;
using eMediHROne.Shared.Security;
using eMediHROne.Web.Controllers;
using eMediHROne.Web.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Caching.Memory;

namespace eMediHROne.Web.ViewComponents;

public sealed record NavPage(string Code, string Title, string Controller, string Action, string? Icon);
public sealed record NavMenu(string Code, string Title, string? Icon, List<NavMenu> Menus, List<NavPage> Pages);
public sealed record TopNavModel(List<NavMenu> Items, List<BranchDto> Branches);

/// <summary>The top menu from MenuMaster / PageMaster, as the signed-in user may see it (same tree model as ecare360plus).</summary>
public sealed class TopNavViewComponent(HrApi api, IMemoryCache cache) : ViewComponent
{
    public async Task<IViewComponentResult> InvokeAsync()
    {
        var user = UserClaimsPrincipal;
        var items = new List<NavMenu>();
        if (await api.NavAsync(user) is JsonElement nav && nav.ValueKind == JsonValueKind.Array)
            items = nav.Deserialize<List<NavMenu>>(HrApi.Json) ?? [];

        var branches = new List<BranchDto>();
        if (int.TryParse(user.FindFirst("branch_count")?.Value, out var count) && count > 1)
        {
            var key = $"web-branches:{user.Int(HrClaims.UserId)}";
            if (!cache.TryGetValue(key, out List<BranchDto>? cached))
            {
                cached = (await api.GetAsync<List<BranchDto>>("api/auth/branches", user)).Data ?? [];
                cache.Set(key, cached, TimeSpan.FromMinutes(5));
            }
            branches = cached ?? [];
        }
        return View(new TopNavModel(items, branches));
    }
}
