using eMediHROne.Web.Services;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Mvc;

namespace eMediHROne.Web.Controllers;

/// <summary>
/// The React pages' only door to the API (backend-for-frontend): /bff/x/y -> eMediHROne.Api /api/x/y with an on-behalf
/// token of the signed-in user. The browser never holds an API token; changes need the antiforgery header.
/// </summary>
[Route("bff/{**path}")]
public sealed class BffController(HrApi api, IAntiforgery antiforgery) : Controller
{
    private static readonly HashSet<string> PassHeaders = new(StringComparer.OrdinalIgnoreCase)
        { "Content-Type", "Content-Disposition", "Cache-Control" };

    [AcceptVerbs("GET", "POST", "PUT", "DELETE")]
    [IgnoreAntiforgeryToken]   // checked below for every method but GET, on the header the bundle sends
    public async Task Proxy()   // no parameters: binding any would make MVC read (and use up) an upload body first
    {
        var path = RouteData.Values["path"]?.ToString() ?? "";
        if (!HttpMethods.IsGet(Request.Method))
        {
            // the antiforgery check reads a multipart body (uploads) for a form token: buffer it so it can be forwarded after
            Request.EnableBuffering();
            var valid = await antiforgery.IsRequestValidAsync(HttpContext);
            Request.Body.Position = 0;
            if (!valid)
            {
                Response.StatusCode = 400;
                await Response.WriteAsJsonAsync(new { success = false, message = "The page expired. Reload it and try again." });
                return;
            }
        }
        if (path.StartsWith("auth/login", StringComparison.OrdinalIgnoreCase) || path.Contains(".."))
        {
            Response.StatusCode = 404;
            return;
        }

        var req = api.Request(new HttpMethod(Request.Method), $"api/{path}{Request.QueryString}", User);
        if (!HttpMethods.IsGet(Request.Method) && Request.ContentLength is not 0)
        {
            req.Content = new StreamContent(Request.Body);
            if (Request.ContentType is { } ct) req.Content.Headers.TryAddWithoutValidation("Content-Type", ct);
            // set explicitly: a buffered stream reports the length read so far, which HttpClient would send as the body size
            if (Request.ContentLength is { } len) req.Content.Headers.ContentLength = len;
        }

        using var res = await api.Client.SendAsync(req, HttpCompletionOption.ResponseHeadersRead, HttpContext.RequestAborted);
        if ((int)res.StatusCode == 403 || (int)res.StatusCode == 401) api.ForgetUser(User);
        Response.StatusCode = (int)res.StatusCode;
        foreach (var h in res.Content.Headers.Concat(res.Headers))
            if (PassHeaders.Contains(h.Key)) Response.Headers[h.Key] = h.Value.ToArray();
        await res.Content.CopyToAsync(Response.Body, HttpContext.RequestAborted);
    }
}
