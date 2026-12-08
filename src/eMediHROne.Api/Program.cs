using System.Text.Json;
using eMediHROne.Services;
using eMediHROne.Services.Employees;
using eMediHROne.Shared;
using eMediHROne.Shared.Security;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.OpenApi.Models;

var builder = WebApplication.CreateBuilder(args);

// secrets (connection string, keys) live in appsettings.Local.json (git-ignored) or environment variables
builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: true).AddEnvironmentVariables();
// ENC: connection strings (same AES-256-GCM scheme and tool as ecare360plus)
builder.Configuration.DecryptConnectionStrings();

builder.Services.AddHrServices(builder.Configuration);
builder.Services.AddSingleton<IStorePathResolver>(new StorePathResolver(builder.Environment.ContentRootPath,
    builder.Configuration["Documents:StorePath"] ?? "App_Data/documents"));

// Every call carries a token signed with ApiAuth:SigningKey (shared with eMediHROne.Web, same scheme as ecare360plus).
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme).AddJwtBearer();
builder.Services.AddOptions<JwtBearerOptions>(JwtBearerDefaults.AuthenticationScheme)
    .Configure<IApiTokenService>((o, tokens) =>
    {
        o.TokenValidationParameters = tokens.ValidationParameters();
        o.MapInboundClaims = false;
        o.TokenValidationParameters.NameClaimType = HrClaims.Name;
    });
builder.Services.AddAuthorization(o => o.FallbackPolicy = new AuthorizationPolicyBuilder().RequireAuthenticatedUser().Build());

builder.Services.AddControllers()
    .AddJsonOptions(o =>
    {
        o.JsonSerializerOptions.PropertyNamingPolicy = JsonNamingPolicy.CamelCase;
        o.JsonSerializerOptions.DictionaryKeyPolicy = JsonNamingPolicy.CamelCase;   // Dapper rows are dictionaries
    })
    .ConfigureApiBehaviorOptions(o => o.InvalidModelStateResponseFactory = ctx =>
        new BadRequestObjectResult(ApiResponse<object>.Fail(string.Join(" ",
            ctx.ModelState.Values.SelectMany(v => v.Errors).Select(e => e.ErrorMessage)))));

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    c.SwaggerDoc("v1", new OpenApiInfo { Title = "eMediHROne+ API", Version = "v1" });
    c.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme { Type = SecuritySchemeType.Http, Scheme = "bearer", BearerFormat = "JWT" });
    c.AddSecurityRequirement(new OpenApiSecurityRequirement
    {
        { new OpenApiSecurityScheme { Reference = new OpenApiReference { Type = ReferenceType.SecurityScheme, Id = "Bearer" } }, [] }
    });
});

var app = builder.Build();

app.UseExceptionHandler(e => e.Run(async ctx =>
{
    ctx.Response.StatusCode = 500;
    await ctx.Response.WriteAsJsonAsync(ApiResponse<object>.Fail("Something went wrong on the server. The error has been logged."));
}));

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();
app.MapGet("/health", () => Results.Ok(new { status = "ok" })).AllowAnonymous();

app.Run();

internal sealed class StorePathResolver(string contentRoot, string storePath) : IStorePathResolver
{
    public string Root { get; } = Path.GetFullPath(Path.IsPathRooted(storePath) ? storePath : Path.Combine(contentRoot, storePath));
}
