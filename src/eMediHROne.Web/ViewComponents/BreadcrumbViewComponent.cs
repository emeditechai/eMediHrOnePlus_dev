using System.Text.Json;
using eMediHROne.Web.Services;
using Microsoft.AspNetCore.Mvc;

namespace eMediHROne.Web.ViewComponents;

public sealed record Crumb(string Title, string? Url, string? Icon);

/// <summary>
/// Home › menu › page › record, from the same MenuMaster / PageMaster tree as the top menu. A page that is not in the
/// menu (an employee record) takes the trail of its controller's Index page, then its own title as the last crumb.
/// </summary>
public sealed class BreadcrumbViewComponent(HrApi api) : ViewComponent
{
    public async Task<IViewComponentResult> InvokeAsync()
    {
        var controller = ViewContext.RouteData.Values["controller"]?.ToString() ?? "";
        var action = ViewContext.RouteData.Values["action"]?.ToString() ?? "Index";
        var title = ViewData["Title"]?.ToString();

        var crumbs = new List<Crumb> { new("Home", Url.Action("Index", "Dashboard"), "bi-house-door-fill") };
        List<NavMenu> nav = [];
        if (await api.NavAsync(UserClaimsPrincipal) is JsonElement el && el.ValueKind == JsonValueKind.Array)
            nav = el.Deserialize<List<NavMenu>>(HrApi.Json) ?? [];

        var trail = Find(nav, controller, action, []) ?? Find(nav, controller, "Index", []);
        if (trail is not null)
        {
            var (menus, page) = trail.Value;
            foreach (var m in menus) crumbs.Add(new Crumb(m.Title, null, m.Icon));
            var exact = string.Equals(page.Action, action, StringComparison.OrdinalIgnoreCase);
            // the dashboard is Home itself
            if (!(page.Controller == "Dashboard" && page.Action == "Index"))
                crumbs.Add(new Crumb(page.Title, exact ? null : Url.Action(page.Action, page.Controller), null));
            if (!exact && !string.IsNullOrWhiteSpace(title)) crumbs.Add(new Crumb(title!, null, null));
        }
        else if (!string.IsNullOrWhiteSpace(title) && controller != "Dashboard")
        {
            crumbs.Add(new Crumb(title!, null, null));
        }
        return View(crumbs);
    }

    private static (List<NavMenu> Menus, NavPage Page)? Find(IEnumerable<NavMenu> menus, string controller, string action, List<NavMenu> path)
    {
        foreach (var m in menus)
        {
            var here = new List<NavMenu>(path) { m };
            var page = m.Pages.FirstOrDefault(p => string.Equals(p.Controller, controller, StringComparison.OrdinalIgnoreCase)
                                                  && string.Equals(p.Action, action, StringComparison.OrdinalIgnoreCase));
            if (page is not null) return (here, page);
            if (Find(m.Menus, controller, action, here) is { } deeper) return deeper;
        }
        return null;
    }
}
