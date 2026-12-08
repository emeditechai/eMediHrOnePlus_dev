using eMediHROne.Web.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.Mvc.ViewFeatures;

namespace eMediHROne.Web.Infrastructure;

/// <summary>
/// The page opens only with VIEW on its PageMaster code; the page's allowed controls go to the view (and to React)
/// so buttons the user may not use are not shown. The API enforces the same controls again on every call.
/// </summary>
[AttributeUsage(AttributeTargets.Method)]
public sealed class PageAccessAttribute(string pageCode) : Attribute, IAsyncActionFilter
{
    public string PageCode { get; } = pageCode;

    public async Task OnActionExecutionAsync(ActionExecutingContext context, ActionExecutionDelegate next)
    {
        var api = context.HttpContext.RequestServices.GetRequiredService<HrApi>();
        var perms = await api.PermissionsAsync(context.HttpContext.User);
        if (!perms.Allows(PageCode))
        {
            context.Result = new ViewResult
            {
                ViewName = "Denied",
                StatusCode = 403,
                ViewData = new ViewDataDictionary((context.Controller as Controller)!.ViewData)
            };
            return;
        }
        if (context.Controller is Controller c)
        {
            c.ViewData["PageCode"] = PageCode;
            c.ViewData["Controls"] = perms.Of(PageCode);
        }
        await next();
    }
}
